$ErrorActionPreference = 'Stop'

$checker = Join-Path $PSScriptRoot 'no-comments.ps1'
$hostProgram = (Get-Process -Id $PID).Path
$sandbox = Join-Path ([IO.Path]::GetTempPath()) ('no-comments-test-' + [guid]::NewGuid().ToString('N'))
$markupCommentOpen = '<!' + '--'

$Samples = @(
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
        Expected = @(1, 2, 5, 9)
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
        Expected = @(1)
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
        Expected = @(1, 2, 5, 7)
        Text     = @'
# heading
"""Module docstring."""
import os
def area(width, height):
    """Docstring
    over lines."""
    return width * height  # trailing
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
        Expected = @(2, 3, 4, 6, 8)
        Text     = @'
@echo off
rem heading
REM shouting
:: colons
if exist x (
  rem indented
)
@rem quiet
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
        Expected = @(2)
        Text     = @'
id=sample
# heading
colour=#336699
'@
    }
)

function Write-Samples {
    foreach ($sample in $Samples) {
        $file = Join-Path $sandbox $sample.Path
        New-Item -ItemType Directory -Path (Split-Path -Parent $file) -Force | Out-Null
        [IO.File]::WriteAllText($file, $sample.Text)
    }
}

function Get-ReportedLinesByPath([string[]]$output) {
    $reported = @{}
    foreach ($line in $output) {
        if ($line -match '^(?<path>[^:]+):(?<line>\d+): ') {
            if (-not $reported.ContainsKey($Matches.path)) { $reported[$Matches.path] = @() }
            $reported[$Matches.path] += [int]$Matches.line
        }
    }
    return $reported
}

$failures = @()
try {
    Write-Samples
    $output = @(& $hostProgram -NoLogo -NoProfile -File $checker -Root $sandbox)
    $checkerExitCode = $LASTEXITCODE
    $reported = Get-ReportedLinesByPath $output

    foreach ($sample in $Samples) {
        $expected = @($sample.Expected | Sort-Object)
        $actual = @($reported[$sample.Path] | Where-Object { $_ } | Sort-Object)
        if (($expected -join ',') -ne ($actual -join ',')) {
            $failures += ('{0}: expected comments on lines [{1}], the checker reported [{2}]' -f $sample.Path, ($expected -join ', '), ($actual -join ', '))
        }
    }
    if ($checkerExitCode -ne 1) { $failures += "the checker ended with code $checkerExitCode on files with comments, expected 1" }
    if (-not ($output -match 'How to fix each one')) { $failures += 'the checker did not print how to fix a comment' }

    $cleanOnly = Join-Path $sandbox 'clean'
    $cleanOutput = @(& $hostProgram -NoLogo -NoProfile -File $checker -Root $cleanOnly)
    if ($LASTEXITCODE -ne 0) { $failures += "the checker ended with code $LASTEXITCODE on a folder without comments, expected 0: $($cleanOutput -join ' | ')" }
}
finally {
    Remove-Item -LiteralPath $sandbox -Recurse -Force -ErrorAction SilentlyContinue
}

if ($failures) {
    $failures | ForEach-Object { Write-Output "FAILED  $_" }
    exit 1
}
Write-Output ('All {0} sample files were judged correctly.' -f $Samples.Count)
exit 0
