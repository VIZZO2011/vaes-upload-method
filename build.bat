@echo off
%WINDIR%\Microsoft.NET\Framework64\v4.0.30319\csc.exe /nologo /target:winexe /out:TikTokOptimizer.exe /r:System.Windows.Forms.dll /r:System.Drawing.dll App.cs
if errorlevel 1 pause

