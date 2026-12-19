@echo off
rem hm.cmd - runs a main-harness command with the bash that ships with Git for Windows.
rem Needed because "bash" on a Windows PATH is often the WSL launcher, not Git's bash.
rem   hm.cmd status
rem   hm.cmd install C:\path\to\project --dry-run
rem   hm.cmd sync
setlocal
set "HX_BASH="
for /f "delims=" %%G in ('where git 2^>nul') do (
  if not defined HX_BASH if exist "%%~dpG..\bin\bash.exe" set "HX_BASH=%%~dpG..\bin\bash.exe"
  if not defined HX_BASH if exist "%%~dpG..\..\bin\bash.exe" set "HX_BASH=%%~dpG..\..\bin\bash.exe"
)
if not defined HX_BASH if exist "%ProgramFiles%\Git\bin\bash.exe" set "HX_BASH=%ProgramFiles%\Git\bin\bash.exe"
if not defined HX_BASH (
  echo harness: Git for Windows bash was not found. Install Git for Windows. 1>&2
  exit /b 1
)
"%HX_BASH%" "%~dp0bin/hm.sh" %*
exit /b %ERRORLEVEL%
