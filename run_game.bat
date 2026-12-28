@echo off
setlocal EnableExtensions

set "PROJECT_DIR=%~dp0"
set "GODOT_VER=4.7.2-stable"
set "LOCAL_TOOLS=%PROJECT_DIR%.tools\Godot_v4.7.2"
set "LOCAL_EXE=%LOCAL_TOOLS%\Godot_v%GODOT_VER%_win64.exe"
set "GODOT_EXE="

REM 1. Explicit environment override
if defined GODOT_BIN if exist "%GODOT_BIN%" set "GODOT_EXE=%GODOT_BIN%"

REM 2. Repo-local auto-installed portable Godot 4.7.2
if not defined GODOT_EXE if exist "%LOCAL_EXE%" set "GODOT_EXE=%LOCAL_EXE%"

REM 3. Common user/system install locations
if not defined GODOT_EXE if exist "%USERPROFILE%\Tools\Godot_v4.7.2\Godot_v%GODOT_VER%_win64.exe" set "GODOT_EXE=%USERPROFILE%\Tools\Godot_v4.7.2\Godot_v%GODOT_VER%_win64.exe"
if not defined GODOT_EXE if exist "%LOCALAPPDATA%\Godot\Godot_v%GODOT_VER%_win64.exe" set "GODOT_EXE=%LOCALAPPDATA%\Godot\Godot_v%GODOT_VER%_win64.exe"
if not defined GODOT_EXE if exist "C:\Program Files\Godot\Godot_v%GODOT_VER%_win64.exe" set "GODOT_EXE=C:\Program Files\Godot\Godot_v%GODOT_VER%_win64.exe"

REM 4. Any godot4 / godot executable on PATH
if not defined GODOT_EXE (
    for %%G in (Godot_v4.7.2-stable_win64.exe godot4.exe godot.exe) do (
        if not defined GODOT_EXE (
            for /f "delims=" %%P in ('where %%G 2^>nul') do (
                if not defined GODOT_EXE set "GODOT_EXE=%%P"
            )
        )
    )
)

REM 5. Auto-download official portable Godot 4.7.2 into .tools\Godot_v4.7.2\ if not installed
if not defined GODOT_EXE (
    echo ========================================================================
    echo  Godot 4.7.2 was not found on this PC.
    echo  Auto-downloading official portable Godot %GODOT_VER% ^(Win64^)...
    echo  Destination: "%LOCAL_TOOLS%"
    echo ========================================================================
    powershell -NoProfile -ExecutionPolicy Bypass -Command ^
        "$ErrorActionPreference='Stop'; $ProgressPreference='SilentlyContinue'; " ^
        "$dir = $env:LOCAL_TOOLS; $ver = $env:GODOT_VER; " ^
        "New-Item -ItemType Directory -Force -Path $dir | Out-Null; " ^
        "$zip = Join-Path $dir 'godot.zip'; " ^
        "$url = 'https://github.com/godotengine/godot/releases/download/' + $ver + '/Godot_v' + $ver + '_win64.exe.zip'; " ^
        "Write-Host ('Downloading ' + $url + ' (~82 MB)...'); " ^
        "Invoke-WebRequest -Uri $url -OutFile $zip -UseBasicParsing; " ^
        "Write-Host 'Extracting Godot 4.7.2...'; " ^
        "Expand-Archive -Path $zip -DestinationPath $dir -Force; " ^
        "Remove-Item $zip -Force"
    if errorlevel 1 (
        echo.
        echo Auto-download failed. Please download Godot %GODOT_VER% manually from:
        echo   https://github.com/godotengine/godot/releases/tag/%GODOT_VER%
        echo Or download a standalone release build from GitHub Releases ^(no Godot needed^).
        pause
        exit /b 1
    )
    if exist "%LOCAL_EXE%" set "GODOT_EXE=%LOCAL_EXE%"
)

if not defined GODOT_EXE (
    echo Could not locate Godot executable after download.
    pause
    exit /b 1
)

echo Launching Star Wars: Wild Space via "%GODOT_EXE%"...
start "" "%GODOT_EXE%" --path "%PROJECT_DIR%." %*
