@echo off
cd /d "%~dp0"

:: Garante namespaces completos do WiX v4/v7 no XML
powershell -NoProfile -ExecutionPolicy Bypass -Command ^
  "$p='.\KernelSweep.wxs'; $t=Get-Content $p -Raw; " ^
  "$n1='http://wixtoolset.org'+'/schemas/v4/wxs'; $n2='http://wixtoolset.org'+'/schemas/v4/wxs/ui'; " ^
  "$t=$t -replace 'xmlns=\"[^\"]+\"', \"xmlns=`\"$n1`\"\"; " ^
  "$t=$t -replace 'xmlns:ui=\"[^\"]+\"', \"xmlns:ui=`\"$n2`\"\"; " ^
  "Set-Content -Path $p -Value $t -Encoding UTF8"

echo [1/2] Gerando KernelSweep-x64.msi...
wix build -acceptEula wix7 -nologo -arch x64 -d Platform=x64 -sice:ICE09 -ext WixToolset.UI.wixext KernelSweep.wxs -o KernelSweep-x64.msi
if errorlevel 1 pause & exit /b 1

echo [2/2] Gerando KernelSweep-x86.msi...
wix build -acceptEula wix7 -nologo -arch x86 -d Platform=x86 -sice:ICE09 -ext WixToolset.UI.wixext KernelSweep.wxs -o KernelSweep-x86.msi
if errorlevel 1 pause & exit /b 1

del /f /q *.wixpdb >nul 2>&1
echo SUCESSO! Instaladores gerados: KernelSweep-x64.msi e KernelSweep-x86.msi
pause
