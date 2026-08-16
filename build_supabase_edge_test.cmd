@echo off
setlocal EnableExtensions

set "WORK=C:\Users\20437\Documents\Codex\2026-07-29\readme-md-project-status-md-codex\work"
set "PATH=%WORK%\flutter\bin;%WORK%\android-sdk\platform-tools;%PATH%"
set "ANDROID_HOME=%WORK%\android-sdk"
set "ANDROID_SDK_ROOT=%WORK%\android-sdk"
set "PUB_CACHE=%WORK%\pub-cache"
set "PUB_HOSTED_URL=https://pub.flutter-io.cn"

echo.
echo Building the Supabase Edge AI test edition.
echo The GLM API key is NOT embedded in this APK.
echo Run flutter pub get once after a clean before using this script.
echo.

call flutter build apk --debug --flavor edgeTest --no-pub ^
  --dart-define=SUPABASE_EDGE_AI_MODE=true ^
  --dart-define=SUPABASE_EDGE_AI_FUNCTION=zhiyi-intent
if errorlevel 1 exit /b 1

copy /Y "build\app\outputs\flutter-apk\app-edgetest-debug.apk" "build\app\outputs\flutter-apk\zhiyi-supabase-edge-test.apk" >nul
if errorlevel 1 (
  echo Failed to copy the Edge AI APK alias.
  exit /b 1
)
fc /b "build\app\outputs\flutter-apk\app-edgetest-debug.apk" "build\app\outputs\flutter-apk\zhiyi-supabase-edge-test.apk" >nul
if errorlevel 1 (
  echo Edge AI APK alias verification failed.
  exit /b 1
)

echo.
echo Supabase Edge AI APK created:
echo %CD%\build\app\outputs\flutter-apk\zhiyi-supabase-edge-test.apk
