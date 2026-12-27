$ErrorActionPreference = 'Stop'

$checker = Join-Path $PSScriptRoot 'few-comments.ps1'
$hostProgram = (Get-Process -Id $PID).Path
$sandbox = Join-Path ([IO.Path]::GetTempPath()) ('few-comments-test-' + [guid]::NewGuid().ToString('N'))
$markupCommentOpen = '<!' + '--'

$CommentSamples = @(
    @{
        Path     = 'clean/tool.ps1'
        Expected = @()
        Text     = @'
#Requires -Version 5.1
$colour = '#336699'
$label = "room #$number"
$note = @"
a line with # inside text
"@
Write-Output $colour#notacomment
'@
    }
    @{
        Path     = 'dirty/tool.ps1'
        Expected = @(1, 2, 5, 9, 12)
        Text     = @'
# heading
<# a block
   over two lines #>
$value = 1
$other = 2  # trailing
$window = @"
<Grid>
  <Button/>
  MARKUP a note for the next editor -->
</Grid>
"@
$count = 1 #requires a recount
'@.Replace('MARKUP', $markupCommentOpen)
    }
    @{
        Path     = 'updater/Update.ps1'
        Expected = @(2)
        Text     = @'
# RV Friends updater
# RV Friends updater
$ready = $true
'@
    }
    @{
        Path     = 'gui/RVFriendsApp.ps1'
        Expected = @()
        Text     = @'
# RV Friends app for Project Zomboid.
$ready = $true
'@
    }
    @{
        Path     = 'mod/media/lua/shared/Clean.lua'
        Expected = @()
        Text     = @'
local dashes = "--not a comment"
local quoted = 'it\'s -- fine'
local long = [[
-- still text
]]
local levelled = [==[ ]] -- text ]==]
local difference = 5 - -3
'@
    }
    @{
        Path     = 'mod/media/lua/shared/Dirty.lua'
        Expected = @(1, 2, 6, 7)
        Text     = @'
-- heading
--[[ block
over lines ]]
local value = 1
local text = "a" .. 'b'
local other = 2 -- trailing
--[==[ levelled ]] block ]==]
local last = 3
'@
    }
    @{
        Path     = 'src/Clean.java'
        Expected = @()
        Text     = @'
class Clean {
    String address = "https://example.org/a//b";
    String block = "/* text */";
    char slash = '/';
    char quote = '"';
    String escaped = "a\"//b";
    int half = 6 / 2;
}
'@
    }
    @{
        Path     = 'src/Dirty.java'
        Expected = @(1, 4, 5)
        Text     = @'
/** A doc block
 *  over lines. */
class Dirty {
    int value = 1; // trailing
    /* inline */ int other = 2;
}
'@
    }
    @{
        Path     = 'src/Clean.cs'
        Expected = @()
        Text     = @'
class Clean {
    string path = @"C:\folder\//share";
    string doubled = @"say ""hi"" // there";
    string plain = "a // b";
}
'@
    }
    @{
        Path     = 'src/Dirty.cs'
        Expected = @(1, 3)
        Text     = @'
// heading
class Dirty {
    int value = 1; /* inline */
}
'@
    }
    @{
        Path     = 'tools/clean.py'
        Expected = @()
        Text     = @'
import os
COLOUR = "#336699"
TEXT = """
# inside a text block
"""
NAMES = [
    "first",
    "second",
]
def area(width, height):
    return width * height
print(
    "only an argument"
)
'@
    }
    @{
        Path     = 'tools/dirty.py'
        Expected = @(1, 2, 5, 7, 8, 12, 14, 15, 16)
        Text     = @'
# heading
"""Module docstring."""
import os
def area(width, height):
    """Docstring
    over lines."""
    return width * height  # trailing
NAMES = [  # which names
    "first",
    "second"
]
r"""A raw docstring."""
LABEL = f"{NAMES[0]} # not a comment"
JOINED = os.path.join("a",  # first part
    "b")  # second part
"""A string statement after them."""
'@
    }
    @{
        Path     = '.github/workflows/clean.yml'
        Expected = @()
        Text     = @'
name: A player's first start
on: [push]
jobs:
  check:
    runs-on: ubuntu-latest
    steps:
      - name: "Step #1"
        run: |
          echo "colour #336699"
          echo https://example.org/page#part
'@
    }
    @{
        Path     = '.github/workflows/dirty.yml'
        Expected = @(1, 3, 6)
        Text     = @'
# heading
name: Dirty
on: [push] # trailing
jobs:
  check:
    # indented
    runs-on: ubuntu-latest
'@
    }
    @{
        Path     = 'start-clean.bat'
        Expected = @()
        Text     = @'
@echo off
set "NAME=remember"
echo removing nothing
:label
goto :eof
'@
    }
    @{
        Path     = 'start-dirty.bat'
        Expected = @(2, 3, 4, 6, 8, 9)
        Text     = @'
@echo off
rem heading
REM shouting
:: colons
if exist x (
  rem indented
)
@rem quiet
rem
echo done
'@
    }
    @{
        Path     = 'mod/media/scripts/clean.txt'
        Expected = @()
        Text     = @'
module Sample
{
    item Thing { Weight = 1 / 2, }
}
'@
    }
    @{
        Path     = 'mod/media/scripts/dirty.txt'
        Expected = @(1, 4)
        Text     = @'
/* heading
   over lines */
module Sample
{   /* inline */
}
'@
    }
    @{
        Path     = 'notes/readme.txt'
        Expected = @()
        Text     = @'
/* prose files are not checked */
# neither is this
'@
    }
    @{
        Path     = '.gitattributes'
        Expected = @(1)
        Text     = @'
# heading
*.bat -text
'@
    }
    @{
        Path     = 'mod/package.properties'
        Expected = @(2, 3)
        Text     = @'
id=sample
# heading
! a heading in the older style
colour=#336699
'@
    }
    @{
        Path     = 'mod/media/lua/shared/Caf' + [char]0xE9 + '.lua'
        Expected = @(1)
        Text     = "-- a file whose name git would write with escapes`nlocal value = 1"
    }
)

function Get-NumberedLines([string]$template, [int]$count) {
    return (1..$count | ForEach-Object { $template -f $_ }) -join "`n"
}

$AllowanceSamples = @(
    @{
        Path    = 'within/two-apart.ps1'
        Problem = @()
        Text    = "# why this file exists`n" + (Get-NumberedLines '$value{0} = {0}' 10) + "`n# why the next line is odd`n" + '$last = 0'
    }
    @{
        Path    = 'within/pair.lua'
        Problem = @()
        Text    = "-- first line of a note`n-- second line of it`n" + (Get-NumberedLines 'local value{0} = {0}' 5)
    }
    @{
        Path    = 'within/five-in-a-hundred.py'
        Problem = @()
        Text    = (1..5 | ForEach-Object { "# note $_`n" + (Get-NumberedLines "value_${_}_{0} = {0}" 20) }) -join "`n"
    }
    @{
        Path    = 'within/gui/RVFriendsApp.ps1'
        Problem = @()
        Text    = "# RV Friends app for Project Zomboid.`n" + '$ready = $true'
    }
    @{
        Path    = 'within/updater/Update.ps1'
        Problem = @()
        Text    = "# RV Friends updater`n#Requires -Version 5.1`n# a note`n" + '$ready = $true' + "`n# another note`n" + '$done = $true'
    }
    @{
        Path    = 'over/three-in-a-small-file.lua'
        Problem = @('3 lines carry a comment, 2 are allowed for its 18 lines of code')
        Text    = "-- one`n" + (Get-NumberedLines 'local a{0} = {0}' 8) + "`n-- two`n" + (Get-NumberedLines 'local b{0} = {0}' 9) + "`nlocal c = 1 -- three"
    }
    @{
        Path    = 'over/six-in-a-hundred.py'
        Problem = @('6 lines carry a comment, 5 are allowed for its 100 lines of code')
        Text    = ((1..5 | ForEach-Object { "# note $_`n" + (Get-NumberedLines "value_${_}_{0} = {0}" 20) }) -join "`n").Replace('value_5_19 = 19', 'value_5_19 = 19  # one too many')
    }
    @{
        Path    = 'over/comments-do-not-earn-comments.ps1'
        Problem = @('3 lines carry a comment, 2 are allowed for its 57 lines of code')
        Text    = (1..3 | ForEach-Object { "# note $_`n" + (Get-NumberedLines "`$value_${_}_{0} = {0}" 19) }) -join "`n"
    }
    @{
        Path    = 'over/gui/RVFriendsApp.ps1'
        Problem = @("line 1 must begin with '# RV Friends app', because our programs on players' PCs tell a good download by these words")
        Text    = '$ready = $true'
    }
    @{
        Path    = 'over/Block.java'
        Problem = @('3 lines in a row carry a comment, at most 2 are allowed')
        Text    = "class Block {`n" + (Get-NumberedLines '    int a{0} = {0};' 50) + "`n    /* a note`n       that runs on`n       for three lines */`n" + (Get-NumberedLines '    int b{0} = {0};' 50) + "`n}"
    }
)

function Write-Samples($samples, [string]$lineEnd = "`n") {
    foreach ($sample in $samples) {
        $file = Join-Path $sandbox $sample.Path
        New-Item -ItemType Directory -Path (Split-Path -Parent $file) -Force | Out-Null
        [IO.File]::WriteAllText($file, $sample.Text.Replace("`r`n", "`n").Replace("`n", $lineEnd))
    }
}

function Test-CommentSamples([string]$described) {
    $output = @(& $hostProgram -NoLogo -NoProfile -File $checker -Root $sandbox -ListEveryComment)
    $reported = Get-ReportedLinesByPath $output
    foreach ($sample in $CommentSamples) {
        $expected = @($sample.Expected | Sort-Object)
        $actual = @($reported[$sample.Path] | Where-Object { $_ } | Sort-Object)
        if (($expected -join ',') -ne ($actual -join ',')) {
            '{0} ({1}): expected comments on lines [{2}], the checker saw [{3}]' -f $sample.Path, $described, ($expected -join ', '), ($actual -join ', ')
        }
    }
    $unexpected = @($reported.Keys | Where-Object { $_ -notin $CommentSamples.Path })
    if ($unexpected) { "files that are no sample were checked ($described): $($unexpected -join ', ')" }
}

function Get-ReportedLinesByPath([string[]]$output) {
    $reported = @{}
    foreach ($line in $output) {
        if ($line -notmatch '^(TOO MANY|MISSING) ' -and $line -match '^(?<path>[^:]+):(?<line>\d+): ') {
            if (-not $reported.ContainsKey($Matches.path)) { $reported[$Matches.path] = @() }
            $reported[$Matches.path] += [int]$Matches.line
        }
    }
    return $reported
}

$NewCommentCases = @(
    @{ Path = 'untouched.lua'; Before = "-- old`nlocal a = 1"; After = "-- old`nlocal a = 1"; New = @() }
    @{ Path = 'edited.lua'; Before = "-- old`nlocal a = 1"; After = "local b = 2`n-- old`nlocal a = 3"; New = @() }
    @{ Path = 'added-line.lua'; Before = "-- old`nlocal a = 1"; After = "-- old`nlocal a = 1`n-- fresh"; New = @(3) }
    @{ Path = 'reworded.lua'; Before = "-- first words`nlocal a = 1"; After = "-- other words`nlocal a = 1"; New = @(1) }
    @{ Path = 'twice.lua'; Before = "-- same`nlocal a = 1"; After = "-- same`nlocal a = 1`n-- same"; New = @(3) }
    @{ Path = 'moved-from.lua'; Before = "-- travels`nlocal a = 1"; After = $null; New = @() }
    @{ Path = 'folder/moved-to.lua'; Before = $null; After = "-- travels`nlocal a = 1"; New = @() }
    @{ Path = 'text.lua'; Before = $null; After = 'local a = "-- no comment"'; New = @() }
    @{ Path = 'forced.lua'; Before = $null; After = "-- Forced by the game: next is nil in its Lua`nlocal a = 1"; New = @() }
    @{ Path = 'forced-by-nothing.lua'; Before = $null; After = "-- Forced by the game:`nlocal a = 1"; New = @(1) }
    @{ Path = 'forced-by-us.lua'; Before = $null; After = "-- Forced by me: easier to read`nlocal a = 1"; New = @(1) }
    @{ Path = 'forced-essay.lua'; Before = $null; After = "--[[ Forced by the game: next is nil`nand then`na long story ]]`nlocal a = 1"; New = @(1) }
    @{ Path = 'licence-word.lua'; Before = $null; After = "-- the driver's license is checked here`n-- copyright of the map is unclear`nlocal a = 1"; New = @(1, 2) }
    @{ Path = 'licence-joke.lua'; Before = $null; After = "-- licensed under duress, the loop counts wheels`n-- Forced by RVFBody: it reads this`n-- Forced by the code below: order`nlocal a = 1"; New = @(1, 2, 3) }
    @{ Path = 'gpl.py'; Before = $null; After = "# This program is under the GNU General Public License`na = 1"; New = @() }
    @{ Path = 'spdx.py'; Before = $null; After = "# SPDX-License-Identifier: MIT`n# Licensed under the MIT License`na = 1"; New = @() }
    @{ Path = 'window.xaml'; Before = $null; After = "<Grid>`n  $markupCommentOpen a note -->`n</Grid>"; New = @(2) }
    @{ Path = 'behind.sh'; Before = $null; After = "echo hi &&# note`necho `${a#b} `$# 'it # is' `"a # b`"`ncat <<EOF`n# Heading, isn't it`nEOF`necho x#y`n  # more"; New = @(1, 7) }
    @{ Path = 'link.py'; Before = $null; After = "# https://pzwiki.net/wiki/Mod_structure`na = 1"; New = @() }
    @{ Path = 'licence.lua'; Before = $null; After = "-- Copyright (c) 2026 Someone`nlocal a = 1"; New = @() }
    @{ Path = 'Shown.java'; Before = $null; After = "class Shown {`n    /** Opens the door. */`n    @Deprecated`n    public void open() {}`n    /** Hidden. */`n    private void shut() {}`n}"; New = @(5) }
    @{ Path = 'Shown.cs'; Before = $null; After = "/// <summary>Opens</summary>`npublic class Shown {}`n/// hidden`nclass Hidden {}"; New = @(3) }
    @{ Path = 'public.lua'; Before = $null; After = "--- Opens the door.`nfunction Door.open(door) end`n--- hidden`nlocal function shut() end"; New = @(3) }
    @{ Path = 'docstring.py'; Before = $null; After = "def a():`n    '''does it'''`n    return 1"; New = @(2) }
    @{ Path = 'run.sh'; Before = $null; After = "#!/bin/sh`n# builds it`necho '# no'"; New = @(2) }
    @{ Path = 'tool.py'; Before = $null; After = "#!/usr/bin/env python3`nimport sys`n#!/usr/bin/env python3"; New = @(3) }
    @{ Path = 'notes.md'; Before = $null; After = '# A heading'; New = @() }
)

function Test-NewComments {
    & git -C $sandbox init --quiet
    & git -C $sandbox config user.name Tester
    & git -C $sandbox config user.email tester@example.invalid
    foreach ($stage in 'Before', 'After') {
        foreach ($case in $NewCommentCases) {
            $file = Join-Path $sandbox $case.Path
            if ($null -eq $case[$stage]) { Remove-Item -LiteralPath $file -ErrorAction SilentlyContinue; continue }
            [void](New-Item -ItemType Directory -Force -Path (Split-Path -Parent $file))
            [IO.File]::WriteAllText($file, $case[$stage])
        }
        & git -C $sandbox add --all
        & git -C $sandbox commit --quiet --message $stage
    }
    $output = @(& $hostProgram -NoLogo -NoProfile -File $checker -Root $sandbox -NewSince HEAD~1)
    if ($LASTEXITCODE -ne 1) { "new comments: the checker ended with code $LASTEXITCODE, expected 1" }
    foreach ($case in $NewCommentCases) {
        $found = @(foreach ($line in $output) { if ($line -match ('^NEW\s+' + [regex]::Escape($case.Path) + ':(?<line>\d+): ')) { $Matches.line } })
        if (($found -join ',') -ne ($case.New -join ',')) { "$($case.Path): expected new comments on lines [$($case.New -join ',')], the checker said [$($found -join ',')]" }
    }
    $quiet = @(& $hostProgram -NoLogo -NoProfile -File $checker -Root $sandbox -NewSince HEAD)
    if ($LASTEXITCODE -ne 0) { "a branch without changes: the checker ended with code $LASTEXITCODE, expected 0: $($quiet -join ' | ')" }
}

function Get-ProblemsByPath([string[]]$output) {
    $problems = @{}
    foreach ($line in $output) {
        if ($line -match '^(?:TOO MANY|MISSING)\s+(?<path>[^:]+):\d+: (?<problem>.+)$') {
            if (-not $problems.ContainsKey($Matches.path)) { $problems[$Matches.path] = @() }
            $problems[$Matches.path] += $Matches.problem
        }
    }
    return $problems
}

$failures = @()
try {
    Write-Samples $CommentSamples
    $failures += @(Test-CommentSamples 'lines end as on Linux')

    Write-Samples $CommentSamples "`r`n"
    $failures += @(Test-CommentSamples 'lines end as on Windows')

    & git -C $sandbox init --quiet
    & git -C $sandbox add --all
    [IO.File]::WriteAllText((Join-Path $sandbox 'not-in-git.lua'), '-- git does not track this file')
    $failures += @(Test-CommentSamples 'files listed by git')
    Remove-Item -LiteralPath $sandbox -Recurse -Force

    Write-Samples $AllowanceSamples
    $withinOutput = @(& $hostProgram -NoLogo -NoProfile -File $checker -Root (Join-Path $sandbox 'within'))
    if ($LASTEXITCODE -ne 0) { $failures += "files within the allowance: the checker ended with code $LASTEXITCODE, expected 0: $($withinOutput -join ' | ')" }

    $overOutput = @(& $hostProgram -NoLogo -NoProfile -File $checker -Root (Join-Path $sandbox 'over'))
    if ($LASTEXITCODE -ne 1) { $failures += "files over the allowance: the checker ended with code $LASTEXITCODE, expected 1" }
    if (-not ($overOutput -match 'without renaming anything')) { $failures += 'the checker did not print how to get a file back under the allowance' }
    $problems = Get-ProblemsByPath $overOutput
    foreach ($sample in ($AllowanceSamples | Where-Object { $_.Problem.Count })) {
        $path = $sample.Path.Substring('over/'.Length)
        if ((@($sample.Problem) -join ' | ') -ne (@($problems[$path]) -join ' | ')) {
            $failures += ('{0}: expected [{1}], the checker said [{2}]' -f $sample.Path, ($sample.Problem -join ' | '), (@($problems[$path]) -join ' | '))
        }
    }
    Remove-Item -LiteralPath $sandbox -Recurse -Force

    [void](New-Item -ItemType Directory -Path $sandbox)
    $failures += @(Test-NewComments)
}
finally {
    Remove-Item -LiteralPath $sandbox -Recurse -Force -ErrorAction SilentlyContinue
}

if ($failures) {
    $failures | ForEach-Object { Write-Output "FAILED  $_" }
    exit 1
}
Write-Output ('All {0} sample files were judged correctly.' -f ($CommentSamples.Count + $AllowanceSamples.Count + $NewCommentCases.Count))
exit 0
