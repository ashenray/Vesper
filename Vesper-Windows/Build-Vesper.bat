@echo off
setlocal
cd /d "%~dp0"

set "CSC=%WINDIR%\Microsoft.NET\Framework64\v4.0.30319\csc.exe"
if not exist "%CSC%" set "CSC=%WINDIR%\Microsoft.NET\Framework\v4.0.30319\csc.exe"
if not exist "%CSC%" (
    echo [ERROR] Built-in .NET Framework 4.x compiler ^(csc.exe^) not found.
    pause
    exit /b 1
)

set "WPF=%WINDIR%\Microsoft.NET\Framework64\v4.0.30319\WPF"
if not exist "%WPF%\PresentationFramework.dll" set "WPF=%WINDIR%\Microsoft.NET\Framework\v4.0.30319\WPF"

echo Building Vesper.exe for Windows 10/11...
"%CSC%" /nologo /target:winexe /optimize+ /codepage:65001 /utf8output ^
    /win32icon:Vesper.ico ^
    /out:Vesper.exe ^
    /r:"%WPF%\PresentationFramework.dll" ^
    /r:"%WPF%\PresentationCore.dll" ^
    /r:"%WPF%\WindowsBase.dll" ^
    /r:System.Xaml.dll ^
    /r:System.Windows.Forms.dll ^
    /r:System.Drawing.dll ^
    /r:System.Management.dll ^
    Vesper.cs

if errorlevel 1 (
    echo.
    echo [FAILED] Compilation failed. Please copy the error output above.
    pause
    exit /b 1
)

echo.
echo [OK] Built Vesper.exe successfully! Launching Vesper...
start "" "%~dp0Vesper.exe"
endlocal
