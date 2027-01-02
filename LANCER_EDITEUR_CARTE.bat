@echo off
setlocal
title SABLE II - Editeur de carte (Godot 4.8)
set "GODOT=D:\Godot_v4.8-stable_win64.exe"
if not exist "%GODOT%" (
    echo Godot 4.8 introuvable : %GODOT%
    echo Modifiez la variable GODOT en tete de ce fichier.
    pause
    exit /b 1
)
if not exist "%~dp0godot\.godot\imported" (
    echo Premier lancement : import des ressources Godot, patientez...
    "%GODOT%" --headless --path "%~dp0godot" --import
    if errorlevel 1 (
        echo Echec de l'import des ressources.
        pause
        exit /b 1
    )
)
"%GODOT%" --path "%~dp0godot" res://scenes/map_editor.tscn
if errorlevel 1 pause
endlocal
