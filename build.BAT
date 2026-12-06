@echo off
setlocal
cd /d "%~dp0"
set NASMEXE=nasm
where nasm >nul 2>nul
if errorlevel 1 (
    if exist src\nasm.exe (
        set NASMEXE=src\nasm.exe
    ) else (
        echo ERROR: NASM was not found.
        echo Install NASM for Windows and add nasm.exe to your PATH.
        pause
        exit /b 1
    )
)
echo Building MARIO.COM from src\main.asm ...
%NASMEXE% -f bin -Isrc/ src/main.asm -o MARIO.COM
if errorlevel 1 (
    echo.
    echo BUILD FAILED. Read the NASM error above.
    pause
    exit /b 1
)
echo.
echo BUILD SUCCESSFUL: MARIO.COM
pause
