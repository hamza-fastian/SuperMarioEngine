@echo off
setlocal
cd /d "%~dp0"
where dosbox >nul 2>nul
if errorlevel 1 (
    echo DOSBox was not found in PATH.
    echo Open DOSBox manually and follow the Run in DOSBox steps in README.md.
    pause
    exit /b 1
)
dosbox -c "mount c ." -c "c:" -c "MARIO.COM"
