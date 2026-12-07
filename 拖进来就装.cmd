@echo off
chcp 936 >nul
setlocal enabledelayedexpansion
cd /d "%~dp0"

set "ADB="
if exist "%~dp0adb.exe" set "ADB=%~dp0adb.exe"
if not defined ADB (
  for /d %%D in ("%LOCALAPPDATA%\Android\Sdk\platform-tools") do if exist "%%D\adb.exe" set "ADB=%%D\adb.exe"
)
if not defined ADB if exist "D:\Android\Sdk\platform-tools\adb.exe" set "ADB=D:\Android\Sdk\platform-tools\adb.exe"
if not defined ADB (
  for /f "delims=" %%P in ('where adb 2^>nul') do if not defined ADB set "ADB=%%P"
)
if not defined ADB (
  echo 没找到 adb.exe。把 adb.exe 放到本文件夹，或装 Android SDK platform-tools。
  pause
  exit /b 1
)

set "TV="
if exist "%~dp0tvip.txt" set /p TV=<"%~dp0tvip.txt"
if "%TV%"=="" (
  echo 还没设置电视地址。
  echo 用记事本在本文件夹新建 tvip.txt，第一行写电视地址，例如：192.168.1.50:5555
  pause
  exit /b 1
)

echo ============================================
echo   TV 装机助手 - 拖进来就装
echo   电视地址：%TV%
echo ============================================
echo.

"%ADB%" connect %TV%

if "%~1"=="" (
  echo.
  echo 用法：把一个或多个 .apk 文件拖到这个图标上。
  echo.
  pause
  exit /b
)

for %%F in (%*) do (
  echo.
  echo ---- 正在安装：%%~nxF
  "%ADB%" -s %TV% install -r "%%~fF"
)

echo.
echo 全部处理完毕。回到电视桌面应该能看到新图标。
echo 若提示 unauthorized，请看电视屏幕弹出的“允许 USB 调试”，勾上“一律允许”后点确定。
echo.
pause