@echo off
cd /d "%~dp0"
where node >nul 2>nul
if errorlevel 1 (
  echo Please install Node.js, then open this launcher again.
  pause
  exit /b 1
)
node start-demo.mjs
pause
