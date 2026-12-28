@echo off
setlocal
set "PROJECT=%~dp0"
if not exist "%PROJECT%project.godot" set "PROJECT=C:\workspace\SnowRemover"
if not exist "%PROJECT%\project.godot" (
    echo SnowRemover project not found at "%PROJECT%".
    pause
    exit /b 1
)
set "GODOT=%SNOWREMOVER_GODOT%"
if not defined GODOT set "GODOT=%USERPROFILE%\Downloads\Godot_v4.8-stable_win64.exe\Godot_v4.8-stable_win64.exe"
if not exist "%GODOT%" (
    echo Godot executable not found at "%GODOT%".
    echo Set SNOWREMOVER_GODOT to the full path of your Godot executable.
    pause
    exit /b 1
)
start "" "%GODOT%" --path "%PROJECT%\."
exit /b 0
