@echo off
rem harness\init.cmd - Windows way to run harness/init.sh (works in cmd and PowerShell).
call "%~dp0hx.cmd" init %*
exit /b %ERRORLEVEL%
