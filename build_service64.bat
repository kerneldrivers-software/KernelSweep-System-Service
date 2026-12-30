@echo off
cd /d "%~dp0"
nasm -f win64 service64.asm -o service64.obj
if errorlevel 1 pause & exit /b 1
golink /entry main service64.obj "%SystemRoot%\System32\kernel32.dll" "%SystemRoot%\System32\advapi32.dll" /fo KernelSweep64.exe
if errorlevel 1 pause & exit /b 1
del /f /q service64.obj >nul 2>&1
echo SUCESSO! KernelSweep64.exe gerado.
pause
