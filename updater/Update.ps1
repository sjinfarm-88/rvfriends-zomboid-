# RV Friends updater
# Old RVFriends-Undo.bat copies pass -NoLaunch (it does nothing). A script with [CmdletBinding()] refuses a switch it doesn't declare.
param([switch]$Undo, [switch]$NoLaunch)

$ErrorActionPreference = 'Stop'
$REPO   = 'sjinfarm-88/rvfriends-zomboid-'
$BRANCH = $(if ($env:RVF_BRANCH) { $env:RVF_BRANCH } else { 'main' })
$RAW    = "https://raw.githubusercontent.com/$REPO/$BRANCH"
$base   = $(if ($env:RVF_BASE) { $env:RVF_BASE } else { Join-Path $env:LOCALAPPDATA 'RVFriends' })
$appFile = Join-Path $base 'RVFriendsApp.ps1'
$icoFile = Join-Path $base 'rvfriends.ico'

function Say($m, $c = 'Gray') { Write-Host $m -ForegroundColor $c }
try { [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12 } catch {}
$ProgressPreference = 'SilentlyContinue'   # Invoke-WebRequest is very slow with the progress bar on Windows PowerShell 5.1
New-Item -ItemType Directory -Path $base -Force | Out-Null

Say ""
Say "  Opening RV Friends..." 'Cyan'

function Get-FromGitHub($path, $to, $keptAs) {
    $tries = $(if (Test-Path -LiteralPath $keptAs) { 1 } else { 3 })
    foreach ($try in 1..$tries) {
        try { Invoke-WebRequest -UseBasicParsing -TimeoutSec 30 -Uri ("$RAW/${path}?t=" + [DateTime]::UtcNow.Ticks) -OutFile $to; return }
        catch {
            $why = "$path, try ${try}: $($_.Exception.Message)"
            Say "  $why" 'Yellow'
            [IO.File]::AppendAllText((Join-Path $base 'download-problems.txt'), "$((Get-Date).ToString('s'))  $why`r`n")
            if ($try -eq $tries) { throw }
            Start-Sleep -Seconds (10 * $try - 5)
        }
    }
}

$new = $appFile + '.download'
try {
    Get-FromGitHub 'gui/RVFriendsApp.ps1' $new $appFile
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
try {
    $newIco = $icoFile + '.download'
    Get-FromGitHub 'gui/rvfriends.ico' $newIco $icoFile
    if ((Get-Item -LiteralPath $newIco).Length -gt 1000) { Move-Item -LiteralPath $newIco -Destination $icoFile -Force } else { Remove-Item -LiteralPath $newIco -Force }
} catch { Remove-Item -LiteralPath ($icoFile + '.download') -Force -ErrorAction SilentlyContinue }

$ps = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
$a = '-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "' + $appFile + '"'
$opened = $false
if (-not $Undo) {
    try {
        $lnk = Join-Path $base 'RV Friends Zomboid.lnk'
        $link = (New-Object -ComObject WScript.Shell).CreateShortcut($lnk)
        $link.TargetPath = $ps; $link.Arguments = $a; $link.WorkingDirectory = $base
        $link.WindowStyle = 7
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
