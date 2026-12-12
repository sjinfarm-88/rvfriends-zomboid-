# RV Friends updater for Project Zomboid.
# RVFriends.bat downloads the newest copy of this file from GitHub and runs it.
# Since 2026.12.12.2 the work is done by the RV Friends app (gui\RVFriendsApp.ps1), a normal window that
# checks for updates, shows what changed, runs the setup and starts the game. All this file does is put
# the newest app file in %LOCALAPPDATA%\RVFriends and open it. Nothing else is installed.
# Undo: Settings > Undo the setup, inside the app (or RVFriends-Undo.bat).
param([switch]$Undo, [switch]$NoLaunch)

$ErrorActionPreference = 'Stop'
$REPO   = 'sjinfarm-88/rvfriends-zomboid-'
$BRANCH = $(if ($env:RVF_BRANCH) { $env:RVF_BRANCH } else { 'main' })                                # RVF_BRANCH and RVF_BASE:
$RAW    = "https://raw.githubusercontent.com/$REPO/$BRANCH"
$base   = $(if ($env:RVF_BASE) { $env:RVF_BASE } else { Join-Path $env:LOCALAPPDATA 'RVFriends' })   # test runs only
$appFile = Join-Path $base 'RVFriendsApp.ps1'
$icoFile = Join-Path $base 'rvfriends.ico'

function Say($m, $c = 'Gray') { Write-Host $m -ForegroundColor $c }
try { [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12 } catch {}
$ProgressPreference = 'SilentlyContinue'   # Invoke-WebRequest is very slow with the progress bar on Windows PowerShell 5.1
New-Item -ItemType Directory -Path $base -Force | Out-Null

Say ""
Say "  Opening RV Friends..." 'Cyan'

# The app file: take the newest from GitHub; if GitHub can't be reached, use the copy already here.
$new = $appFile + '.download'
try {
    Invoke-WebRequest -UseBasicParsing -TimeoutSec 30 -Uri ("$RAW/gui/RVFriendsApp.ps1?t=" + [DateTime]::UtcNow.Ticks) -OutFile $new
    $errs = $null; $toks = $null
    [void][System.Management.Automation.Language.Parser]::ParseFile($new, [ref]$toks, [ref]$errs)
    if ((Get-Content -LiteralPath $new -TotalCount 1) -like '# RV Friends app*' -and -not $errs) { Move-Item -LiteralPath $new -Destination $appFile -Force }
    else { Remove-Item -LiteralPath $new -Force }
} catch {
    Remove-Item -LiteralPath $new -Force -ErrorAction SilentlyContinue
    if (Test-Path -LiteralPath $appFile) { Say "  Couldn't reach GitHub; opening the copy downloaded earlier." 'Yellow' }
}
if (-not (Test-Path -LiteralPath $appFile)) {
    Say ""
    Say "  Couldn't download RV Friends from GitHub. Check your internet connection and try again." 'Red'
    exit 1
}
# Its icon (only for looks; fine if this fails).
try {
    $newIco = $icoFile + '.download'
    Invoke-WebRequest -UseBasicParsing -TimeoutSec 30 -Uri "$RAW/gui/rvfriends.ico" -OutFile $newIco
    if ((Get-Item -LiteralPath $newIco).Length -gt 1000) { Move-Item -LiteralPath $newIco -Destination $icoFile -Force } else { Remove-Item -LiteralPath $newIco -Force }
} catch { Remove-Item -LiteralPath ($icoFile + '.download') -Force -ErrorAction SilentlyContinue }

# Open the app in its own window, without a console. It is started through a shortcut kept in the RVFriends
# folder (the same kind the app puts on the desktop), because Windows then shows the app's own icon and
# name in the taskbar; started directly, the taskbar would show PowerShell's.
$ps = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
$a = '-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "' + $appFile + '"'
$opened = $false
if (-not $Undo) {
    try {
        $lnk = Join-Path $base 'RV Friends Zomboid.lnk'
        $link = (New-Object -ComObject WScript.Shell).CreateShortcut($lnk)
        $link.TargetPath = $ps; $link.Arguments = $a; $link.WorkingDirectory = $base
        $link.WindowStyle = 7       # minimised: PowerShell's console never shows, and -WindowStyle Hidden then takes it off the taskbar
        $link.Description = 'Update the RV Friends mod setup, then start Project Zomboid'
        if (Test-Path -LiteralPath $icoFile) { $link.IconLocation = "$icoFile,0" }
        $link.Save()
        Start-Process -FilePath $lnk
        $opened = $true
    } catch {}
}
if (-not $opened) {
    if ($Undo) { $a += ' -Undo' }
    Start-Process -FilePath $ps -ArgumentList $a -WindowStyle Hidden -WorkingDirectory $base
}
Say "  RV Friends is opening in its own window. You can close this one." 'Green'
Say "  From now on, use the 'RV Friends Zomboid' shortcut on your desktop or in the Start menu." 'Gray'
Start-Sleep -Seconds 3
exit 0
