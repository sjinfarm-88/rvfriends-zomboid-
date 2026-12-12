@echo off
rem RV Friends - Project Zomboid. Double-click this once: it opens the RV Friends app, which sets everything up
rem and leaves a "RV Friends Zomboid" shortcut on your desktop and in the Start menu for next time.
rem It downloads two plain-text files from GitHub (updater\Update.ps1 and gui\RVFriendsApp.ps1) and runs them.
rem Source: https://github.com/sjinfarm-88/rvfriends-zomboid-
title RV Friends
setlocal
set "RVF=%LOCALAPPDATA%\RVFriends"
if not exist "%RVF%" mkdir "%RVF%"
echo.
echo   Getting RV Friends ready...
powershell -NoProfile -ExecutionPolicy Bypass -Command "$ProgressPreference='SilentlyContinue'; try { [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12 } catch {}; $d = Join-Path $env:LOCALAPPDATA 'RVFriends'; $n = Join-Path $d 'Update.ps1.new'; try { Invoke-WebRequest -UseBasicParsing -TimeoutSec 30 -Uri ('https://raw.githubusercontent.com/sjinfarm-88/rvfriends-zomboid-/main/updater/Update.ps1?t=' + [DateTime]::UtcNow.Ticks) -OutFile $n; if ((Get-Content -LiteralPath $n -TotalCount 1) -like '# RV Friends updater*') { Move-Item -LiteralPath $n -Destination (Join-Path $d 'Update.ps1') -Force } else { Remove-Item -LiteralPath $n } } catch { Write-Host '  Could not reach GitHub; using the copy downloaded earlier.' -ForegroundColor Yellow }"
if not exist "%RVF%\Update.ps1" (
  echo.
  echo   Couldn't download RV Friends from GitHub. Check your internet connection and try again.
  echo.
  pause
  exit /b 1
)
powershell -NoProfile -ExecutionPolicy Bypass -File "%RVF%\Update.ps1" %*
if errorlevel 1 (
  echo.
  pause
)
