# RV Friends updater for Project Zomboid.
# RVFriends.bat downloads the newest copy of this file from GitHub and runs it. It then:
#   1. checks the GitHub repo's version.txt against the copy on this PC,
#   2. if there is a newer version, downloads the repo (mod list, fix mod, setup script, patches)
#      into %LOCALAPPDATA%\RVFriends\app,
#   3. runs the setup (installer\RVFriendsAllInOne.ps1), which subscribes to the server's mods, applies
#      our fixes and settings, and skips anything already done,
#   4. offers to start the game.
# Nothing is installed besides what the setup itself does. Undo: RVFriends.bat -Undo
param([switch]$Undo, [switch]$NoLaunch)

$ErrorActionPreference = 'Stop'
$REPO   = 'sjinfarm-88/rvfriends-zomboid-'
$BRANCH = 'main'
$RAW    = "https://raw.githubusercontent.com/$REPO/$BRANCH"
$ZIP    = "https://codeload.github.com/$REPO/zip/refs/heads/$BRANCH"
$base   = Join-Path $env:LOCALAPPDATA 'RVFriends'
$app    = Join-Path $base 'app'
$utf8NoBom = New-Object System.Text.UTF8Encoding $false

function Say($m, $c = 'Gray') { Write-Host $m -ForegroundColor $c }
function Ok($m)   { Say "  [OK] $m" 'Green' }
function Warn($m) { Say "  [!]  $m" 'Yellow' }

try { [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12 } catch {}
$ProgressPreference = 'SilentlyContinue'   # Invoke-WebRequest is very slow with the progress bar on Windows PowerShell 5.1
New-Item -ItemType Directory -Path $base -Force | Out-Null

Say "============================================================="  'Cyan'
Say "  RV Friends - Project Zomboid updater" 'Cyan'
Say "============================================================="  'Cyan'

# ---------------------------------------------------------------- 1. newest version?
$localVer = ''
$verFile = Join-Path $app 'version.txt'
if (Test-Path -LiteralPath $verFile) { $localVer = ([IO.File]::ReadAllText($verFile)).Trim() }
$remoteVer = ''
try {
    $r = Invoke-WebRequest -UseBasicParsing -Uri ("$RAW/version.txt?t=" + [DateTime]::UtcNow.Ticks) -Headers @{ 'Cache-Control' = 'no-cache' } -TimeoutSec 30
    $remoteVer = ([string]$r.Content).Trim()
} catch { Warn "Couldn't reach GitHub ($($_.Exception.Message))." }

if (-not $remoteVer) {
    if (-not $localVer) { Say "  No internet connection to GitHub, and nothing downloaded before. Check your internet and try again." 'Red'; exit 1 }
    Warn "Using the copy downloaded earlier (version $localVer)."
} elseif ($remoteVer -eq $localVer -and (Test-Path -LiteralPath (Join-Path $app 'installer\RVFriendsAllInOne.ps1'))) {
    Ok "Up to date (version $localVer)"
} else {
    if ($localVer) { Say "  New version on GitHub: $remoteVer (you had $localVer). Downloading..." 'White' }
    else { Say "  Downloading the RV Friends setup (version $remoteVer)..." 'White' }
    $tmpZip = Join-Path $base 'download.zip'
    $tmpDir = Join-Path $base 'download'
    if (Test-Path -LiteralPath $tmpDir) { Remove-Item -LiteralPath $tmpDir -Recurse -Force }
    try {
        Invoke-WebRequest -UseBasicParsing -Uri $ZIP -OutFile $tmpZip -TimeoutSec 300
        Expand-Archive -LiteralPath $tmpZip -DestinationPath $tmpDir -Force
    } catch {
        if ($localVer) { Warn "Download failed ($($_.Exception.Message)). Using the copy downloaded earlier (version $localVer)." }
        else { Say "  Download failed: $($_.Exception.Message)" 'Red'; Say "  Check your internet and try again." 'Red'; exit 1 }
    }
    $top = @(Get-ChildItem -LiteralPath $tmpDir -Directory -ErrorAction SilentlyContinue) | Select-Object -First 1
    if ($top -and (Test-Path -LiteralPath (Join-Path $top.FullName 'installer\RVFriendsAllInOne.ps1'))) {
        $old = Join-Path $base 'app.old'
        if (Test-Path -LiteralPath $old) { Remove-Item -LiteralPath $old -Recurse -Force }
        if (Test-Path -LiteralPath $app) { Rename-Item -LiteralPath $app -NewName 'app.old' }
        Move-Item -LiteralPath $top.FullName -Destination $app
        if (Test-Path -LiteralPath $old) { Remove-Item -LiteralPath $old -Recurse -Force }
        $localVer = ([IO.File]::ReadAllText($verFile)).Trim()
        Ok "Downloaded version $localVer"
        $notes = Join-Path $app 'CHANGES.txt'
        if (Test-Path -LiteralPath $notes) {
            Say "  What's new:" 'White'
            Get-Content -LiteralPath $notes -TotalCount 8 | ForEach-Object { Say "    $_" 'Gray' }
        }
    } elseif (-not $localVer) { Say "  The download didn't contain the setup. Tell Trevor." 'Red'; exit 1 }
    Remove-Item -LiteralPath $tmpZip, $tmpDir -Recurse -Force -ErrorAction SilentlyContinue
}

# Keep the launcher itself current and give the player a desktop shortcut.
$batNew = Join-Path $app 'RVFriends.bat'
$batHere = Join-Path $base 'RVFriends.bat'
if (Test-Path -LiteralPath $batNew) { Copy-Item -LiteralPath $batNew -Destination $batHere -Force }
try {
    $desktop = [Environment]::GetFolderPath('Desktop')
    $lnk = Join-Path $desktop 'RV Friends Zomboid.lnk'
    if ($desktop -and -not (Test-Path -LiteralPath $lnk) -and (Test-Path -LiteralPath $batHere)) {
        $ws = New-Object -ComObject WScript.Shell
        $s = $ws.CreateShortcut($lnk); $s.TargetPath = $batHere; $s.WorkingDirectory = $base
        $s.Description = 'Update the RV Friends mod setup, then start Project Zomboid'
        $gameIcon = $null
        foreach ($k in 'HKCU:\Software\Valve\Steam') { try { $sp = (Get-ItemProperty $k).SteamPath; if ($sp) { $gameIcon = (Join-Path ($sp -replace '/', '\') 'steam.exe') } } catch {} }
        if ($gameIcon -and (Test-Path -LiteralPath $gameIcon)) { $s.IconLocation = "$gameIcon,0" }
        $s.Save()
        Ok "Desktop shortcut 'RV Friends Zomboid' created: use it every time you want to play"
    }
} catch { Warn "Couldn't create the desktop shortcut ($($_.Exception.Message)); use RVFriends.bat instead." }

# ---------------------------------------------------------------- 2. run the setup
$installer = Join-Path $app 'installer\RVFriendsAllInOne.ps1'
$args2 = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', $installer, '-FromUpdater')
if ($Undo) { $args2 += '-Undo' }
else {
    $ans = Join-Path $base 'approve-java.txt'
    if (Test-Path -LiteralPath $ans) { $args2 += @('-ApproveJava', ([IO.File]::ReadAllText($ans)).Trim()) }
}
& powershell.exe @args2
$code = $LASTEXITCODE
if ($Undo) { exit $code }
if ($code -eq 1) { exit 1 }     # the setup already printed what went wrong
if ($code -eq 2) { exit 2 }     # partly done: Steam still downloading

# ---------------------------------------------------------------- 3. play
if ($NoLaunch) { exit 0 }
if (Get-Process -Name 'ProjectZomboid64' -ErrorAction SilentlyContinue) { exit 0 }
$a = Read-Host "  Start Project Zomboid now? [Y/n]"
if ($a -eq '' -or $a -match '^[Yy]') {
    Start-Process 'steam://rungameid/108600'
    Ok "Starting Project Zomboid through Steam (the first start takes a few minutes)"
}
exit 0
