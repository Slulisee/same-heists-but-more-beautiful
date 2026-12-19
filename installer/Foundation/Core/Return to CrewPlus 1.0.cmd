@echo off
setlocal
cd /d "%~dp0"
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoLogo -NoProfile -ExecutionPolicy RemoteSigned -File "%~dp0CrewPlus.ps1" -Action UndoEnhancements
if errorlevel 1 (
  echo.
  echo The action did not finish. Check the message above.
  pause
  exit /b 1
)
pause
