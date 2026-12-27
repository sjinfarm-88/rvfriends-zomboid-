param([Parameter(Mandatory = $true)][string]$From, [string]$To = 'HEAD', [string]$Folder = (Join-Path ([IO.Path]::GetTempPath()) 'John Smith [try]'))

$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
Add-Type -AssemblyName System.IO.Compression.FileSystem

function Expand-Commit($commit, $to) {
    $zip = "$to.zip"
    & git -C $root -c core.autocrlf=false archive --format=zip -o $zip $commit
    if ($LASTEXITCODE) { throw "git could not pack $commit" }
    [IO.Compression.ZipFile]::ExtractToDirectory($zip, $to)
}
function Read-Tree($folder) {
    $start = $folder.TrimEnd('\', '/').Length + 1
    [IO.Directory]::GetFiles($folder, '*', 'AllDirectories') | Sort-Object | ForEach-Object { "$((Get-FileHash -LiteralPath $_ -Algorithm SHA256).Hash) $($_.Substring($start))" }
}

if (Test-Path -LiteralPath $Folder) { Remove-Item -LiteralPath $Folder -Recurse -Force }
[void][IO.Directory]::CreateDirectory($Folder)
Expand-Commit $From (Join-Path $Folder 'app')
Expand-Commit $To (Join-Path $Folder 'wanted')
$version = [IO.File]::ReadAllText((Join-Path $Folder 'wanted\version.txt')).Trim()

$clock = [Diagnostics.Stopwatch]::StartNew()
$shell = (Get-Process -Id $PID).Path
& $shell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $root 'installer\GetChanges.ps1') -Base $Folder -Version $version
$code = $LASTEXITCODE
Write-Host "$From to $version in $([math]::Round($clock.Elapsed.TotalSeconds, 1)) s, exit code ${code}: $([IO.File]::ReadAllText((Join-Path $Folder 'get-changes.txt')).Trim())"
if ($code) { exit $code }
$different = @(Compare-Object @(Read-Tree (Join-Path $Folder 'wanted')) @(Read-Tree (Join-Path $Folder 'download\new')))
$different | Select-Object -First 20 | ForEach-Object { Write-Host "$($_.SideIndicator) $($_.InputObject)" }
if ($different.Count) { throw "$($different.Count) files are not what the whole download has" }
Write-Host 'Every file is the same as in the whole download.'
