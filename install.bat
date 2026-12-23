@echo off
setlocal EnableExtensions DisableDelayedExpansion
echo [Orca] install /orchestration /orca-cli /orca-computer-use
pushd "%~dp0" || exit /b 1
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoLogo -NoProfile -NonInteractive -ExecutionPolicy Bypass -File "%~dp0setup.ps1" -Mode install
set "RC=%errorlevel%"
popd
exit /b %RC%
