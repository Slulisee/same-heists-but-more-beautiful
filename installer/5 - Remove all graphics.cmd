@echo off
setlocal DisableDelayedExpansion
set "SHMB_HOME=%~dp0"
set "SHMB_GAME=%~f1"
set "PS=%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe"
rem Use Windows PowerShell's own built-in modules when started by another shell.
set "PSModulePath=%SystemRoot%\System32\WindowsPowerShell\v1.0\Modules"
pushd "%SHMB_HOME%" || exit /b 1
if not exist ".\Foundation\release.sha256" (
  echo Extract the entire 1.4 ZIP to a new folder before running this launcher.
  set "rc=2"
  goto failed
)
"%PS%" -NoLogo -NoProfile -ExecutionPolicy RemoteSigned -Command " $ErrorActionPreference='Stop'; try { $where=$env:SHMB_HOME; $manifest=Join-Path $where 'Foundation\release.sha256'; function Verify([string]$path,[string]$expected) { if (![IO.File]::Exists($path)) { throw ('Missing file. Extract the whole ZIP first. '+$path) }; if ((Get-Item -LiteralPath $path -Force).Attributes -band [IO.FileAttributes]::ReparsePoint) { throw ('Linked file. Extract to a new local folder. '+$path) }; if ((Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash -ne $expected) { throw ('Changed file. Re-extract the original ZIP to a new folder. '+$path) } }; Verify $manifest 'a926f1898278c68ebd72c1da86bde9b6903dd9083a3f74e2da1218c1cd5a1cbc'; $all=@(); foreach ($r in [IO.File]::ReadAllLines($manifest)) { $file=Join-Path $where ($r.Substring(66).Replace('/','\')); Verify $file $r.Substring(0,64); if ($file.EndsWith('.ps1')) { $all+=@([pscustomobject]@{File=$file;Hash=$r.Substring(0,64)}) } }; if ($all.Count -ne 5) { throw 'Unexpected script list.' }; $policy=Get-ExecutionPolicy; if ($policy -in 'AllSigned','Restricted') { throw ('This computer requires an approved installer. Contact the administrator. Policy: '+$policy) }; $marked=@(foreach($a in $all) { if (Get-Item -LiteralPath $a.File -Stream Zone.Identifier -ErrorAction SilentlyContinue) { if ([string](Get-Content -LiteralPath $a.File -Stream Zone.Identifier -Raw) -match '(?im)^\s*ZoneId\s*=\s*[34]\s*$') { $a } } }); if ($marked.Count -gt 0) { Write-Host 'Windows marked these unsigned PowerShell files as downloaded.'; foreach ($a in $marked){ Write-Host ('  '+$a.File) }; Write-Host 'All 41 package files match the included SHA-256 list. This does not certify the publisher.'; Write-Host 'Only approve a copy from a trusted source. Windows policies stay unchanged.'; $answer=Read-Host 'Unblock only the listed files and continue? Type Y for yes, or N to cancel'; if ($answer -ne 'Y') { Write-Host 'Cancelled before installation. No files unblocked.'; exit 3 }; foreach($a in $marked) { Verify $a.File $a.Hash; Unblock-File -LiteralPath $a.File -ErrorAction Stop }; Write-Host ('Approved '+$marked.Count+' listed scripts.') }; exit 0 } catch { Write-Host ('Setup stopped. '+$_.Exception.Message); exit 2 } "
set "rc=%errorlevel%"
if not "%rc%"=="0" goto failed
if not defined SHMB_GAME (
  "%PS%" -NoLogo -NoProfile -ExecutionPolicy RemoteSigned -File ".\SHMB.ps1" -Action RemoveGraphics
) else (
  "%PS%" -NoLogo -NoProfile -ExecutionPolicy RemoteSigned -File ".\SHMB.ps1" -Action RemoveGraphics -GameDir "%SHMB_GAME%"
)
set "rc=%errorlevel%"
if not "%rc%"=="0" goto failed
popd
pause
exit /b 0
:failed
echo.
echo Stopped. If you need help, share the error above, without personal paths.
popd
pause
exit /b %rc%
