@echo off
setlocal
set "GODOT_EXE=C:\Users\Tom\Tools\Godot_v4.7.2\Godot_v4.7.2-stable_win64.exe"
if not exist "%GODOT_EXE%" (
    echo Godot 4.7.2 not found at "%GODOT_EXE%".
    pause
    exit /b 1
)
start "" "%GODOT_EXE%" --path "%~dp0."
