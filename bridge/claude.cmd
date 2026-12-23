@echo off
setlocal EnableExtensions DisableDelayedExpansion
set "BRIDGE_MODE="
set "BRIDGE_EXE="
set "BRIDGE_HINT="
if /i "%~1"=="--version" set "BRIDGE_HINT=probe"
if /i "%~1"=="-v" set "BRIDGE_HINT=probe"
if /i "%~1"=="--help" set "BRIDGE_HINT=probe"
if /i "%~1"=="-h" set "BRIDGE_HINT=probe"
for /f "tokens=1,* delims=|" %%A in ('%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe -NoLogo -NoProfile -NonInteractive -ExecutionPolicy Bypass -File "%~dp0bridge.ps1" plan') do (
    set "BRIDGE_MODE=%%A"
    set "BRIDGE_EXE=%%B"
)
if not defined BRIDGE_EXE exit /b 1
if "%BRIDGE_MODE%"=="probe" goto :probe
if not "%BRIDGE_MODE%"=="run" exit /b 1
"%BRIDGE_EXE%" claude %*
exit /b %errorlevel%

:probe
pushd "D:\Cage\safe-probe" >nul 2>&1 || exit /b 1
"%BRIDGE_EXE%" claude %*
set "RC=%errorlevel%"
popd >nul
exit /b %RC%
