@echo off
chcp 65001 >nul
title DeepSeek Harness 插件一键安装程序
cd /d "%~dp0"
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0install.ps1" %*
if errorlevel 1 (
    echo.
    echo [!] 安装过程未完成，请查看上方红色错误提示。
    pause
    exit /b 1
)
