@echo off
setlocal
set "CSC=%WINDIR%\Microsoft.NET\Framework64\v4.0.30319\csc.exe"
if not exist "%CSC%" set "CSC=%WINDIR%\Microsoft.NET\Framework\v4.0.30319\csc.exe"
if not exist "%CSC%" (
  echo .NET Framework C# compiler not found.
  exit /b 1
)
"%CSC%" /nologo /langversion:5 /target:winexe /out:TikTokOptimizer.exe /r:System.Windows.Forms.dll /r:System.Drawing.dll App.cs
exit /b %errorlevel%
