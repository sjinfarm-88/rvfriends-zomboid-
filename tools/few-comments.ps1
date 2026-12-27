param(
    [string]$Root = (Split-Path -Parent $PSScriptRoot),
    [switch]$ListEveryComment,
    [string]$NewSince
)

$ErrorActionPreference = 'Stop'
$Root = (Resolve-Path -LiteralPath $Root).Path

$LinesOfCodePerCommentLine = 20
$CommentLinesAnyFileMayHave = 2
$MostCommentLinesInARow = 2

$LanguageByExtension = @{
    '.ps1'           = 'PowerShell'
    '.psm1'          = 'PowerShell'
    '.bat'           = 'Batch'
    '.cmd'           = 'Batch'
    '.lua'           = 'Lua'
    '.java'          = 'Java'
    '.cs'            = 'CSharp'
    '.py'            = 'Python'
    '.sh'            = 'Shell'
    '.yml'           = 'Yaml'
    '.yaml'          = 'Yaml'
    '.properties'    = 'Properties'
    '.gitattributes' = 'HashLines'
    '.xml'           = 'Markup'
    '.xaml'          = 'Markup'
    '.csproj'        = 'Markup'
    '.targets'       = 'Markup'
}
$ZomboidScriptPath = '(^|/)media/scripts/.+\.txt$'

$SignatureLineReadByOurPrograms = @{
    'updater/Update.ps1'    = '# RV Friends updater'
    'gui/RVFriendsApp.ps1'  = '# RV Friends app'
    'gui/RVFriendsHost.ps1' = '# RV Friends host desk'
}

$ForcedByPattern = '^\W*Forced by (?!(?:I|me|my|us|our|we|this|these|it|Claude|Trevor|(?:RVF|TRV)\w*|the code)\b)[^:\n]+: \S'
$LicencePattern = '(?i)\bcopyright\s+(?:\(c\)\s*|\u00A9\s*)?\d{4}\b|\blicen[cs]ed under [^\n,]*\b(?:licen[cs]e|terms|MIT|BSD|MPL|A?L?GPL|Apache|CC)\b|\bGNU (?:Lesser |Affero )?General Public Licen[cs]e\b|SPDX-License-Identifier:'
$MostLinesOfANewReason = 2
$LinkPattern = 'https?://\S+'
$PublicDescriptionByLanguage = @{
    Java   = @{ Comment = '^/\*\*'; Next = '^\s*(?:@\w+(?:\([^)]*\))?\s*)*public\b' }
    CSharp = @{ Comment = '^///'; Next = '^\s*(?:(?:///[^\n]*|\[[^\]\n]*\])\s*)*public\b' }
    Lua    = @{ Comment = '^---(?!-)'; Next = '^\s*(?:---[^\n]*\s*)*function\b' }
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
                    '|(?<text>(?:(?<![A-Za-z0-9_])(?i:[rbuf]{1,2}))?(?:(?<quotes>"""|'''''')[\s\S]*?(?:\k<quotes>|\z)|' + $DoubleQuoted + '|' + $SingleQuoted + '))'
    Yaml          = '(?m)(?<comment>(?<=^|[ \t])#[^\n]*)' +
                    '|(?<text>' + $DoubleQuoted + "|(?<!\w)'(?:''|[^'\n])*'?)"
    ZomboidScript = '(?<comment>/\*[\s\S]*?(?:\*/|\z))'
    Batch         = '(?im)^[ \t]*@?[ \t]*(?<comment>(?:rem(?=[ \t\r]|$)|::)[^\n]*)'
    Shell         = '(?m)(?<comment>(?<=^|[ \t;&|])#[^\n]*)' +
                    '|(?<text><<-?[ \t]*["'']?(?<tag>\w+)["'']?[^\n]*\n(?:[\s\S]*?\n)??[ \t]*\k<tag>[ \t\r]*$|\\.|"(?:\\[\s\S]|[^"\\])*"?|''[^'']*''?)'
    Markup        = '(?<comment><!--[\s\S]*?(?:-->|\z))'
    HashLines     = '(?m)^[ \t]*(?<comment>#[^\n]*)'
    Properties    = '(?m)^[ \t]*(?<comment>[#!][^\n]*)'
}

function Get-LanguageOf([string]$relativePath) {
    if ($relativePath -match $ZomboidScriptPath) { return 'ZomboidScript' }
    $extension = [IO.Path]::GetExtension($relativePath).ToLowerInvariant()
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

function New-Finding([int]$line, [int]$start, [string]$kind, [string]$text) {
    $firstLine = ($text -split "`r?`n")[0].Trim()
    if ($firstLine.Length -gt 110) { $firstLine = $firstLine.Substring(0, 107) + '...' }
    $lineCount = ($text.TrimEnd() -split "`n").Count
    if ($lineCount -gt 1) { $firstLine += "  ($lineCount lines)" }
    return [pscustomobject]@{ Line = $line; LineCount = $lineCount; Start = $start; Length = $text.Length; Kind = $kind; Text = $firstLine }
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
        if ($language -eq 'Python') {
            $codeBefore = $text.Substring($scannedUpTo, $match.Index - $scannedUpTo)
            $bracketDepth += ($codeBefore -replace '[^(\[{]', '').Length - ($codeBefore -replace '[^)\]}]', '').Length
            $scannedUpTo = $match.Index + $match.Length
        }
        if ($match.Groups['comment'].Success) {
            $comment = $match.Groups['comment']
            New-Finding (Get-LineNumberAt $lineStarts $comment.Index) $comment.Index 'comment' $comment.Value
        }
        elseif ($language -eq 'Python' -and (Test-StandsAloneAsStatement $text $match $bracketDepth)) {
            New-Finding (Get-LineNumberAt $lineStarts $match.Index) $match.Index 'docstring (a comment written as a string)' $match.Value
        }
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
            $firstOnItsLine = -not $token.Extent.StartScriptPosition.Line.Substring(0, $token.Extent.StartColumnNumber - 1).Trim()
            if ($firstOnItsLine -and $token.Text -match '^#requires\s') { continue }
            New-Finding $token.Extent.StartLineNumber $token.Extent.StartOffset 'comment' $token.Text
        }
        elseif ($token.Kind -in 'HereStringLiteral', 'HereStringExpandable') {
            $lineStarts = Get-LineStarts $token.Text
            foreach ($markupComment in [regex]::Matches($token.Text, '<!--[\s\S]*?-->')) {
                $line = $token.Extent.StartLineNumber + (Get-LineNumberAt $lineStarts $markupComment.Index) - 1
                New-Finding $line ($token.Extent.StartOffset + $markupComment.Index) 'XAML comment inside a here-string' $markupComment.Value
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
        if ($finding.Start -eq 0 -and $finding.Text.StartsWith('#!/')) { continue }
        if ($signature -and $finding.Start -eq 0 -and $finding.Text.StartsWith($signature, [StringComparison]::Ordinal)) { continue }
        $finding | Add-Member -NotePropertyName Path -NotePropertyValue $relativePath -PassThru
    }
}

function Get-FilesToCheck([string]$root) {
    $tracked = $null
    if ((Test-Path -LiteralPath (Join-Path $root '.git')) -and (Get-Command git -ErrorAction SilentlyContinue)) {
        $ErrorActionPreference = 'Continue'
        $tracked = & git -C $root -c core.quotepath=off ls-files 2>$null
        if ($LASTEXITCODE -ne 0) { $tracked = $null }
        $ErrorActionPreference = 'Stop'
    }
    if ($tracked) { return $tracked }
    $rootWithSeparator = $root.TrimEnd('\', '/') + [IO.Path]::DirectorySeparatorChar
    Get-ChildItem -LiteralPath $root -Recurse -File -Force |
        Where-Object { $_.FullName -notmatch '[\\/]\.git[\\/]' } |
        ForEach-Object { $_.FullName.Substring($rootWithSeparator.Length).Replace('\', '/') }
}

function Get-LinesThatCarryAComment($findings) {
    $lines = New-Object System.Collections.Generic.SortedSet[int]
    foreach ($finding in $findings) {
        for ($line = $finding.Line; $line -lt $finding.Line + $finding.LineCount; $line++) { [void]$lines.Add($line) }
    }
    return , $lines
}

function Get-RunsOfNeighbouringLines($sortedLines) {
    $firstLine = $null
    $previous = $null
    foreach ($line in $sortedLines) {
        if ($null -ne $previous -and $line -eq $previous + 1) { $previous = $line; continue }
        if ($null -ne $firstLine) { [pscustomobject]@{ FirstLine = $firstLine; Length = $previous - $firstLine + 1 } }
        $firstLine = $line
        $previous = $line
    }
    if ($null -ne $firstLine) { [pscustomobject]@{ FirstLine = $firstLine; Length = $previous - $firstLine + 1 } }
}

function Get-LinesOfCodeCount([string]$text, $findings) {
    $code = New-Object System.Text.StringBuilder $text
    foreach ($finding in $findings) {
        for ($at = $finding.Start; $at -lt $finding.Start + $finding.Length; $at++) {
            if ($code[$at] -ne "`n") { $code[$at] = ' ' }
        }
    }
    return @($code.ToString() -split "`n" | Where-Object { $_.Trim() }).Count
}

function Find-TooManyComments([string]$relativePath, [string]$text, $findings, $commentLines) {
    $linesOfCode = Get-LinesOfCodeCount $text $findings
    $allowed = [math]::Max($CommentLinesAnyFileMayHave, [int][math]::Floor($linesOfCode / $LinesOfCodePerCommentLine))
    if ($commentLines.Count -gt $allowed) {
        [pscustomobject]@{ Kind = 'TOO MANY'; Path = $relativePath; Line = 1
                           Problem = "$($commentLines.Count) lines carry a comment, $allowed are allowed for its $linesOfCode lines of code" }
    }
    foreach ($run in (Get-RunsOfNeighbouringLines $commentLines)) {
        if ($run.Length -gt $MostCommentLinesInARow) {
            [pscustomobject]@{ Kind = 'TOO MANY'; Path = $relativePath; Line = $run.FirstLine
                               Problem = "$($run.Length) lines in a row carry a comment, at most $MostCommentLinesInARow are allowed" }
        }
    }
}

function Invoke-Git([string]$root, [string[]]$words) {
    $output = & git -C $root -c core.quotepath=off $words
    if ($LASTEXITCODE -ne 0) { throw "git $words ended with code $LASTEXITCODE" }
    return $output
}

function Get-TextAt([string]$root, [string]$commit, [string]$path) {
    return (Invoke-Git $root 'show', "${commit}:$path") -join "`n"
}

function Test-MayBeAdded([string]$comment, [string]$language, [string]$textBehind) {
    if ($comment -match $LicencePattern) { return $true }
    $isShort = @($comment.TrimEnd() -split "`n").Count -le $MostLinesOfANewReason
    if ($isShort -and ($comment -match $ForcedByPattern -or $comment -match $LinkPattern)) { return $true }
    $public = $PublicDescriptionByLanguage[$language]
    return [bool]($public -and $comment -match $public.Comment -and $textBehind -match $public.Next)
}

function Get-WordsOf([string]$comment) {
    return ($comment -replace '\s+', ' ').Trim()
}

function Find-NewComments([string]$root, [string]$since) {
    $start = Invoke-Git $root 'merge-base', $since, 'HEAD'
    $changes = foreach ($line in (Invoke-Git $root 'diff', '--no-renames', '--name-status', $start, 'HEAD')) {
        $status, $path = $line -split "`t", 2
        if (Get-LanguageOf $path) { [pscustomobject]@{ Status = $status; Path = $path } }
    }
    $before = @{}
    foreach ($change in ($changes | Where-Object { $_.Status -ne 'A' })) {
        $text = Get-TextAt $root $start $change.Path
        foreach ($finding in (Find-Comments $change.Path $text)) {
            $before[(Get-WordsOf $text.Substring($finding.Start, $finding.Length))]++
        }
    }
    foreach ($change in ($changes | Where-Object { $_.Status -ne 'D' })) {
        $text = Get-TextAt $root 'HEAD' $change.Path
        foreach ($finding in (Find-Comments $change.Path $text)) {
            $comment = $text.Substring($finding.Start, $finding.Length)
            $words = Get-WordsOf $comment
            if ($before[$words] -gt 0) { $before[$words]--; continue }
            if (Test-MayBeAdded $comment (Get-LanguageOf $change.Path) $text.Substring($finding.Start + $finding.Length)) { continue }
            [pscustomobject]@{ Kind = 'NEW'; Path = $change.Path; Line = $finding.Line; Problem = "a new comment: $($finding.Text)" }
        }
    }
}

function Find-MissingSignatureLine([string]$relativePath, [string]$text) {
    $signature = $SignatureLineReadByOurPrograms[$relativePath]
    if ($signature -and -not $text.StartsWith($signature, [StringComparison]::Ordinal)) {
        [pscustomobject]@{ Kind = 'MISSING'; Path = $relativePath; Line = 1
                           Problem = "line 1 must begin with '$signature', because our programs on players' PCs tell a good download by these words" }
    }
}

$HowToFix = @"

The comments that are already there are kept to a minimum until they are cleared:
  - a file may carry a comment on 1 line for every $LinesOfCodePerCommentLine lines of its code (any file may have $CommentLinesAnyFileMayHave),
  - and on at most $MostCommentLinesInARow lines in a row.
How to get a file back under that, without renaming anything in the code:
  - Delete a comment that repeats what the code next to it already shows.
  - Keep one short line where a reader could not work out WHY from the code (a fact about the game,
    Windows or a past bug). Move the long version of it to docs/MAINTAINING.md.
  - Delete a comment that tells whoever edits the file what to do. Instructions belong in
    docs/MAINTAINING.md, where Trevor can sign them off.
  - Delete code that was switched off. Git keeps the old version.
Check again with:    pwsh tools/few-comments.ps1
See every comment:   pwsh tools/few-comments.ps1 -ListEveryComment
"@

$HowToDoWithoutNewComments = @"

New comments are refused. Make the code say it: a clearer name, a smaller function, a named constant.
Four kinds may still be added:
  - a licence or copyright notice ("Copyright 2026 ...", "Licensed under ...", "SPDX-License-Identifier: ..."),
  - the description of something public that others call (/** */ or /// above public, --- above a Lua function that is not local),
  - a comment of at most $MostLinesOfANewReason lines with a link that explains a limit from outside,
  - a fact forced by something we cannot change, written as "Forced by <the game, Viewpoint, Windows, a mod>: <the fact>",
    at most $MostLinesOfANewReason lines.
Check your branch with:    pwsh tools/few-comments.ps1 -NewSince origin/main
"@

$commentLineTotal = 0
$filesWithComments = 0
$problems = if ($NewSince) { @(Find-NewComments $Root $NewSince) } else { @(
    foreach ($relativePath in (Get-FilesToCheck $Root)) {
        if (-not (Get-LanguageOf $relativePath)) { continue }
        $fullPath = Join-Path $Root $relativePath
        if (-not (Test-Path -LiteralPath $fullPath -PathType Leaf)) { continue }
        $text = [IO.File]::ReadAllText($fullPath)
        Find-MissingSignatureLine $relativePath $text
        $findings = @(Find-Comments $relativePath $text)
        if (-not $findings.Count) { continue }
        $commentLines = Get-LinesThatCarryAComment $findings
        $filesWithComments++
        $commentLineTotal += $commentLines.Count
        if ($ListEveryComment) {
            foreach ($finding in $findings) { Write-Host ('{0}:{1}: {2}: {3}' -f $finding.Path, $finding.Line, $finding.Kind, $finding.Text) }
        }
        Find-TooManyComments $relativePath $text $findings $commentLines
    }
) }
$problems = @($problems)

if (-not $NewSince) { Write-Output ('{0} lines carry a comment, in {1} files.' -f $commentLineTotal, $filesWithComments) }
if (-not $problems.Count) {
    Write-Output $(if ($NewSince) { 'No comment is new.' } else { 'Every file keeps its comments to a minimum.' })
    exit 0
}

$TitleByKind = @{ 'TOO MANY' = 'Too many comments'; 'MISSING' = 'A line our programs read is missing'; 'NEW' = 'New comment' }
foreach ($problem in $problems) {
    Write-Output ('{0,-8}  {1}:{2}: {3}' -f $problem.Kind, $problem.Path, $problem.Line, $problem.Problem)
    if ($env:GITHUB_ACTIONS) {
        Write-Output ('::error file={0},line={1},title={2}::{3}. See the end of this log.' -f $problem.Path, $problem.Line, $TitleByKind[$problem.Kind], $problem.Problem)
    }
}
$tooMany = @($problems | Where-Object { $_.Kind -eq 'TOO MANY' })
$missing = @($problems | Where-Object { $_.Kind -eq 'MISSING' })
Write-Output ''
if ($missing.Count) { Write-Output ('{0} files have lost the first line that our programs read. Put it back as it was.' -f $missing.Count) }
if ($tooMany.Count) {
    Write-Output ('{0} places in {1} files have more comments than the minimum.' -f $tooMany.Count, @($tooMany | Group-Object Path).Count)
    Write-Output $HowToFix
}
$new = @($problems | Where-Object { $_.Kind -eq 'NEW' })
if ($new.Count) {
    Write-Output ('{0} comments are new.' -f $new.Count)
    Write-Output $HowToDoWithoutNewComments
}
exit 1
