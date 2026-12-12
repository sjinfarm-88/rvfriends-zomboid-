@echo off
rem RV Friends - Project Zomboid. Double-click this every time you want to play.
rem It fetches the newest updater from GitHub, which updates the mod setup and then starts the game.
rem Source: https://github.com/sjinfarm-88/rvfriends-zomboid-
title RV Friends - Project Zomboid
setlocal
set "RVF=%LOCALAPPDATA%\RVFriends"
if not exist "%RVF%" mkdir "%RVF%"
powershell -NoProfile -ExecutionPolicy Bypass -Command "$ProgressPreference='SilentlyContinue'; try { [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12 } catch {}; $d = Join-Path $env:LOCALAPPDATA 'RVFriends'; $n = Join-Path $d 'Update.ps1.new'; try { Invoke-WebRequest -UseBasicParsing -TimeoutSec 30 -Uri ('https://raw.githubusercontent.com/sjinfarm-88/rvfriends-zomboid-/main/updater/Update.ps1?t=' + [DateTime]::UtcNow.Ticks) -OutFile $n; if ((Get-Content -LiteralPath $n -TotalCount 1) -like '# RV Friends updater*') { Move-Item -LiteralPath $n -Destination (Join-Path $d 'Update.ps1') -Force } else { Remove-Item -LiteralPath $n } } catch { Write-Host '  Could not reach GitHub; using the updater downloaded earlier.' -ForegroundColor Yellow }"
if not exist "%RVF%\Update.ps1" (
  echo.
  echo   Couldn't download the updater from GitHub. Check your internet connection and try again.
  echo.
  pause
  exit /b 1
)
powershell -NoProfile -ExecutionPolicy Bypass -File "%RVF%\Update.ps1" %*
echo.
pause
