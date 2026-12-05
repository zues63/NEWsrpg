@echo off
start "" /b /wait /affinity FFFFFF3F "C:\GodotNET\Godot_v4.7.2-stable_mono_win64\Godot_v4.7.2-stable_mono_win64_console.exe" %*
exit /b %errorlevel%
