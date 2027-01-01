@echo off
setlocal
python "%~dp0inject_lua.py" %*
exit /b %ERRORLEVEL%
