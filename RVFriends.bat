@echo off
rem Downloads updater\Update.ps1 (plain text) from github.com/sjinfarm-88/rvfriends-zomboid- and runs it.
title RV Friends
setlocal
set "RVF=%LOCALAPPDATA%\RVFriends"
rem Test runs only: RVF_BASE moves the folder, RVF_BRANCH reads another branch or commit than main.
if defined RVF_BASE set "RVF=%RVF_BASE%"
if not defined RVF_BRANCH set "RVF_BRANCH=main"
if not exist "%RVF%" mkdir "%RVF%"
echo.
echo   Getting RV Friends ready...
powershell -NoProfile -ExecutionPolicy Bypass -Command "$ProgressPreference='SilentlyContinue'; try { [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12 } catch {}; $d = $env:RVF; $n = Join-Path $d 'Update.ps1.new'; $u = Join-Path $d 'Update.ps1'; $tries = $(if (Test-Path -LiteralPath $u) { 1 } else { 3 }); foreach ($try in 1..$tries) { try { Invoke-WebRequest -UseBasicParsing -TimeoutSec 30 -Uri ('https://raw.githubusercontent.com/sjinfarm-88/rvfriends-zomboid-/' + $env:RVF_BRANCH + '/updater/Update.ps1?t=' + [DateTime]::UtcNow.Ticks) -OutFile $n; if ((Get-Content -LiteralPath $n -TotalCount 1) -notlike '# RV Friends updater*') { throw 'something else than the updater came back' }; Move-Item -LiteralPath $n -Destination $u -Force; exit } catch { $why = 'updater/Update.ps1, try ' + $try + ': ' + $_.Exception.Message; Write-Host ('  ' + $why) -ForegroundColor Yellow; [IO.File]::AppendAllText((Join-Path $d 'download-problems.txt'), (Get-Date).ToString('s') + '  ' + $why + [Environment]::NewLine); if ($try -lt $tries) { Start-Sleep -Seconds (10 * $try - 5) } } }; Remove-Item -LiteralPath $n -ErrorAction SilentlyContinue; if (Test-Path -LiteralPath $u) { Write-Host '  Could not reach GitHub; using the copy downloaded earlier.' -ForegroundColor Yellow }"
if not exist "%RVF%\Update.ps1" (
  echo.
  echo   Couldn't download RV Friends from GitHub. Check your internet connection and try again.
  echo   What went wrong is also in "%RVF%\download-problems.txt".
  echo.
  pause
  exit /b 1
)
powershell -NoProfile -ExecutionPolicy Bypass -File "%RVF%\Update.ps1" %*
if errorlevel 1 (
  echo.
  pause
)
