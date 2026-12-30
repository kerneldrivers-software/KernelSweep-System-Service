@echo off
cd /d "%~dp0"
nasm -f win32 service32.asm -o service32.obj
if errorlevel 1 pause & exit /b 1
golink /entry _main service32.obj "%SystemRoot%\SysWOW64\kernel32.dll" "%SystemRoot%\SysWOW64\advapi32.dll" /fo KernelSweep32.exe
if errorlevel 1 pause & exit /b 1
del /f /q service32.obj >nul 2>&1
echo SUCESSO! KernelSweep32.exe gerado.
pause
