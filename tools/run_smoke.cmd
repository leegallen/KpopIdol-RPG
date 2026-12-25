@echo off
setlocal
set KPOP_VERIFY=1
"D:\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe" --headless --path "%~dp0.." -- --kpop-verify
set CODE=%ERRORLEVEL%
echo EXIT_CODE=%CODE%
exit /b %CODE%
