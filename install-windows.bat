@echo off
REM ============================================================================
REM  Claude Code Cache Toolkit - Windows entry point  (v1.2.0)
REM  One-click: enable 1h prompt caching + protect the cache from being
REM  invalidated mid-session (A-class prefix-invalidation hardening).
REM  Just double-click this file. It launches the real installer (PowerShell).
REM  (Bilingual menu and docs are inside the PowerShell UI and README.md)
REM ============================================================================
setlocal
set "SCRIPT=%~dp0install-windows.ps1"

if not exist "%SCRIPT%" (
  echo [ERROR] install-windows.ps1 was not found next to this .bat file.
  echo         Make sure you extracted ALL files from the zip into one folder.
  echo.
  pause
  exit /b 1
)

powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%SCRIPT%"

echo.
pause
