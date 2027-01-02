@echo off
REM Opens the city sample on its own. Uses throwaway settings, so your saves and options stay untouched.
set "APPDATA=%TEMP%\wild_space_city_sample"
if not exist "%APPDATA%" mkdir "%APPDATA%"
call "%~dp0..\..\..\run_game.bat" "res://scenes/samples/city_corner/city_corner.tscn"
