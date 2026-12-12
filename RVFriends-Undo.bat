@echo off
rem Opens the RV Friends app on its Undo question. Undo puts back every file the setup changed (from its
rem backups). Workshop subscriptions stay. The same thing is in the app under Settings > Undo the setup.
title RV Friends - Undo
set "RVF=%LOCALAPPDATA%\RVFriends"
if defined RVF_BASE set "RVF=%RVF_BASE%"
if not exist "%RVF%\Update.ps1" (
  echo Nothing to undo: the RV Friends setup hasn't run on this PC.
  pause
  exit /b 0
)
powershell -NoProfile -ExecutionPolicy Bypass -File "%RVF%\Update.ps1" -Undo
if errorlevel 1 pause
