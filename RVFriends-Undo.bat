@echo off
rem Puts back every file the RV Friends setup changed (from its backups). Workshop subscriptions stay.
title RV Friends - Undo
set "RVF=%LOCALAPPDATA%\RVFriends"
if not exist "%RVF%\Update.ps1" (
  echo Nothing to undo: the RV Friends setup hasn't run on this PC.
  pause
  exit /b 0
)
powershell -NoProfile -ExecutionPolicy Bypass -File "%RVF%\Update.ps1" -Undo -NoLaunch
echo.
pause
