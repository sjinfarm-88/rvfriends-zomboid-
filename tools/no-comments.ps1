param(
    [string]$Root = (Split-Path -Parent $PSScriptRoot)
)

$ErrorActionPreference = 'Stop'

$LanguageByExtension = @{
    '.ps1'           = 'PowerShell'
    '.psm1'          = 'PowerShell'
    '.bat'           = 'Batch'
    '.cmd'           = 'Batch'
    '.lua'           = 'Lua'
    '.java'          = 'Java'
    '.cs'            = 'CSharp'
    '.py'            = 'Python'
    '.yml'           = 'Yaml'
    '.yaml'          = 'Yaml'
    '.properties'    = 'HashLines'
    '.gitattributes' = 'HashLines'
}
$ZomboidScriptPath = '(^|/)media/scripts/.+\.txt$'

$SignatureLineReadByOurPrograms = @{
    'updater/Update.ps1'   = '# RV Friends updater'
    'gui/RVFriendsApp.ps1' = '# RV Friends app'
}

$DoubleQuoted = '"(?:\\[\s\S]|[^"\\\n])*"?'
$SingleQuoted = "'(?:\\[\s\S]|[^'\\\n])*'?"
$TokenPatternByLanguage = @{
    Lua           = '(?<comment>--\[(?<level>=*)\[[\s\S]*?(?:\]\k<level>\]|\z)|--[^\n]*)' +
                    '|(?<text>\[(?<textLevel>=*)\[[\s\S]*?(?:\]\k<textLevel>\]|\z)|' + $DoubleQuoted + '|' + $SingleQuoted + ')'
    Java          = '(?<comment>//[^\n]*|/\*[\s\S]*?(?:\*/|\z))' +
                    '|(?<text>"""[\s\S]*?(?:"""|\z)|' + $DoubleQuoted + '|' + $SingleQuoted + ')'
    CSharp        = '(?<comment>//[^\n]*|/\*[\s\S]*?(?:\*/|\z))' +
                    '|(?<text>\$?@\$?"(?:""|[^"])*"?|"""[\s\S]*?(?:"""|\z)|' + $DoubleQuoted + '|' + $SingleQuoted + ')'
    Python        = '(?<comment>#[^\n]*)' +
                    '|(?<text>(?<quotes>"""|'''''')[\s\S]*?(?:\k<quotes>|\z)|' + $DoubleQuoted + '|' + $SingleQuoted + ')'
    Yaml          = '(?m)(?<comment>(?<=^|[ \t])#[^\n]*)' +
                    '|(?<text>' + $DoubleQuoted + "|(?<!\w)'(?:''|[^'\n])*'?)"
    ZomboidScript = '(?<comment>/\*[\s\S]*?(?:\*/|\z))'
    Batch         = '(?im)^[ \t]*@?[ \t]*(?<comment>(?:rem(?=[ \t\r]|$)|::)[^\n]*)'
    HashLines     = '(?m)^[ \t]*(?<comment>#[^\n]*)'
}

function Get-LanguageOf([string]$relativePath) {
    if ($relativePath -match $ZomboidScriptPath) { return 'ZomboidScript' }
    $extension = [IO.Path]::GetExtension($relativePath).ToLowerInvariant()
    if (-not $extension) { $extension = [IO.Path]::GetFileName($relativePath).ToLowerInvariant() }
    return $LanguageByExtension[$extension]
}

function Get-LineStarts([string]$text) {
    $starts = New-Object System.Collections.Generic.List[int]
    $starts.Add(0)
    $at = $text.IndexOf("`n")
    while ($at -ge 0) { $starts.Add($at + 1); $at = $text.IndexOf("`n", $at + 1) }
    return , $starts
}

function Get-LineNumberAt($lineStarts, [int]$offset) {
    $found = $lineStarts.BinarySearch($offset)
    if ($found -ge 0) { return $found + 1 }
    return -bnot $found
}

function New-Finding([int]$line, [string]$kind, [string]$text) {
    $firstLine = ($text -split "`r?`n")[0].Trim()
    if ($firstLine.Length -gt 110) { $firstLine = $firstLine.Substring(0, 107) + '...' }
    $lineCount = ($text.TrimEnd() -split "`n").Count
    if ($lineCount -gt 1) { $firstLine += "  ($lineCount lines)" }
    return [pscustomobject]@{ Line = $line; Kind = $kind; Text = $firstLine }
}

function Test-StandsAloneAsStatement([string]$text, $match, [int]$bracketDepth) {
    if ($bracketDepth -ne 0) { return $false }
    $lineStart = $text.LastIndexOf("`n", [math]::Max(0, $match.Index - 1)) + 1
    if ($match.Index -eq 0) { $lineStart = 0 }
    if ($text.Substring($lineStart, $match.Index - $lineStart).Trim()) { return $false }
    $previousLineContinues = ($lineStart -ge 2 -and $text.Substring(0, $lineStart).TrimEnd("`r", "`n").EndsWith('\'))
    if ($previousLineContinues) { return $false }
    $afterEnd = $match.Index + $match.Length
    $lineEnd = $text.IndexOf("`n", $afterEnd)
    if ($lineEnd -lt 0) { $lineEnd = $text.Length }
    $restOfLine = $text.Substring($afterEnd, $lineEnd - $afterEnd).Trim()
    return (-not $restOfLine -or $restOfLine.StartsWith('#'))
}

function Find-CommentsByPattern([string]$text, [string]$language) {
    $lineStarts = Get-LineStarts $text
    $bracketDepth = 0
    $scannedUpTo = 0
    foreach ($match in [regex]::Matches($text, $TokenPatternByLanguage[$language])) {
        if ($match.Groups['comment'].Success) {
            $comment = $match.Groups['comment']
            New-Finding (Get-LineNumberAt $lineStarts $comment.Index) 'comment' $comment.Value
        }
        elseif ($language -eq 'Python') {
            $codeBefore = $text.Substring($scannedUpTo, $match.Index - $scannedUpTo)
            $bracketDepth += ($codeBefore -replace '[^(\[{]', '').Length - ($codeBefore -replace '[^)\]}]', '').Length
            if (Test-StandsAloneAsStatement $text $match $bracketDepth) {
                New-Finding (Get-LineNumberAt $lineStarts $match.Index) 'docstring (a comment written as a string)' $match.Value
            }
        }
        $scannedUpTo = $match.Index + $match.Length
    }
}

function Get-TokensWithNested($tokens) {
    foreach ($token in $tokens) {
        $token
        if ($token.PSObject.Properties['NestedTokens'] -and $token.NestedTokens) { Get-TokensWithNested $token.NestedTokens }
    }
}

function Find-PowerShellComments([string]$text) {
    $tokens = $null
    $parseErrors = $null
    [void][System.Management.Automation.Language.Parser]::ParseInput($text, [ref]$tokens, [ref]$parseErrors)
    foreach ($token in (Get-TokensWithNested $tokens)) {
        if ($token.Kind -eq 'Comment') {
            if ($token.Text -match '^#requires\s') { continue }
            New-Finding $token.Extent.StartLineNumber 'comment' $token.Text
        }
        elseif ($token.Kind -in 'HereStringLiteral', 'HereStringExpandable') {
            $lineStarts = Get-LineStarts $token.Text
            foreach ($markupComment in [regex]::Matches($token.Text, '<!--[\s\S]*?-->')) {
                $line = $token.Extent.StartLineNumber + (Get-LineNumberAt $lineStarts $markupComment.Index) - 1
                New-Finding $line 'XAML comment inside a here-string' $markupComment.Value
            }
        }
    }
}

function Find-Comments([string]$relativePath, [string]$text) {
    $language = Get-LanguageOf $relativePath
    if (-not $language) { return }
    $findings = if ($language -eq 'PowerShell') { Find-PowerShellComments $text } else { Find-CommentsByPattern $text $language }
    $signature = $SignatureLineReadByOurPrograms[$relativePath]
    foreach ($finding in $findings) {
        if ($signature -and $finding.Line -eq 1 -and $finding.Text -ceq $signature) { continue }
        $finding | Add-Member -NotePropertyName Path -NotePropertyValue $relativePath -PassThru
    }
}

function Get-FilesToCheck([string]$root) {
    $tracked = $null
    if (Test-Path -LiteralPath (Join-Path $root '.git')) {
        $tracked = & git -C $root ls-files 2>$null
        if ($LASTEXITCODE -ne 0) { $tracked = $null }
    }
    if ($tracked) { return $tracked }
    $rootWithSeparator = (Resolve-Path -LiteralPath $root).Path.TrimEnd('\', '/') + [IO.Path]::DirectorySeparatorChar
    Get-ChildItem -LiteralPath $root -Recurse -File -Force |
        Where-Object { $_.FullName -notmatch '[\\/]\.git[\\/]' } |
        ForEach-Object { $_.FullName.Substring($rootWithSeparator.Length).Replace('\', '/') }
}

$HowToFix = @'

How to fix each one (our code has to explain itself without comments):
  - It says WHAT the code does: delete it and rename the variable, function or step so the name says it.
    A block that needed a heading becomes a function with that heading as its name.
  - It says WHY (a fact about the game, Windows or a past bug): move the sentence to docs/MAINTAINING.md
    or to the commit message, then delete it.
  - It tells whoever edits the file what to do: delete it. Instructions belong in docs/MAINTAINING.md,
    where Trevor can sign them off.
  - It is code that was switched off: delete it. Git keeps the old version.
Check again with:  pwsh tools/no-comments.ps1
'@

$allFindings = @(
    foreach ($relativePath in (Get-FilesToCheck $Root)) {
        if (-not (Get-LanguageOf $relativePath)) { continue }
        $fullPath = Join-Path $Root $relativePath
        if (-not (Test-Path -LiteralPath $fullPath -PathType Leaf)) { continue }
        Find-Comments $relativePath ([IO.File]::ReadAllText($fullPath))
    }
)

if (-not $allFindings) {
    Write-Output 'No comments found.'
    exit 0
}

foreach ($finding in $allFindings) {
    Write-Output ('{0}:{1}: {2}: {3}' -f $finding.Path, $finding.Line, $finding.Kind, $finding.Text)
    if ($env:GITHUB_ACTIONS) {
        Write-Output ('::error file={0},line={1},title=Comment in our code::Delete this {2} and let the code say it. See the end of this log for how.' -f $finding.Path, $finding.Line, $finding.Kind)
    }
}
$fileCount = @($allFindings | Group-Object Path).Count
Write-Output ''
Write-Output ('{0} comments in {1} files.' -f $allFindings.Count, $fileCount)
Write-Output $HowToFix
exit 1
