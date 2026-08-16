@echo off
setlocal EnableExtensions

set "WORK=C:\Users\20437\Documents\Codex\2026-07-29\readme-md-project-status-md-codex\work"
set "PATH=%WORK%\flutter\bin;%WORK%\android-sdk\platform-tools;%PATH%"
set "ANDROID_HOME=%WORK%\android-sdk"
set "ANDROID_SDK_ROOT=%WORK%\android-sdk"
set "PUB_CACHE=%WORK%\pub-cache"
set "PUB_HOSTED_URL=https://pub.flutter-io.cn"

echo.
echo Building the standard/proxy edition.
echo This build does not read .glm_direct_test.env.
echo.

call flutter build apk --debug --flavor standard
if errorlevel 1 exit /b 1

copy /Y "build\app\outputs\flutter-apk\app-standard-debug.apk" "build\app\outputs\flutter-apk\zhiyi-standard-debug.apk" >nul
echo.
echo Standard APK created:
echo %CD%\build\app\outputs\flutter-apk\zhiyi-standard-debug.apk
