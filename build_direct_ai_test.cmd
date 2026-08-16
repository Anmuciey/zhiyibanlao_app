@echo off
setlocal EnableExtensions

set "WORK=C:\Users\20437\Documents\Codex\2026-07-29\readme-md-project-status-md-codex\work"
set "PATH=%WORK%\flutter\bin;%WORK%\android-sdk\platform-tools;%PATH%"
set "ANDROID_HOME=%WORK%\android-sdk"
set "ANDROID_SDK_ROOT=%WORK%\android-sdk"
set "PUB_CACHE=%WORK%\pub-cache"
set "PUB_HOSTED_URL=https://pub.flutter-io.cn"

set "GLM_DIRECT_TEST_API_KEY="
set "GLM_DIRECT_TEST_MODEL=GLM-4-Flash-250414"
for /f "usebackq tokens=1,* delims==" %%A in (".glm_direct_test.env") do (
  if "%%A"=="GLM_DIRECT_TEST_API_KEY" set "GLM_DIRECT_TEST_API_KEY=%%B"
  if "%%A"=="GLM_DIRECT_TEST_MODEL" set "GLM_DIRECT_TEST_MODEL=%%B"
)

if "%GLM_DIRECT_TEST_API_KEY%"=="" (
  echo.
  echo Please fill GLM_DIRECT_TEST_API_KEY in .glm_direct_test.env first.
  exit /b 1
)

echo.
echo WARNING: This APK contains an extractable temporary GLM API key.
echo Never publish it. Revoke the key after testing.
echo.

call flutter build apk --debug --flavor directTest --no-pub ^
  --dart-define=GLM_DIRECT_TEST_MODE=true ^
  --dart-define=GLM_DIRECT_TEST_API_KEY=%GLM_DIRECT_TEST_API_KEY% ^
  --dart-define=GLM_DIRECT_TEST_MODEL=%GLM_DIRECT_TEST_MODEL%
if errorlevel 1 exit /b 1

copy /Y "build\app\outputs\flutter-apk\app-directtest-debug.apk" "build\app\outputs\flutter-apk\zhiyi-direct-ai-test.apk" >nul
if errorlevel 1 (
  echo Failed to copy the direct AI APK alias.
  exit /b 1
)
fc /b "build\app\outputs\flutter-apk\app-directtest-debug.apk" "build\app\outputs\flutter-apk\zhiyi-direct-ai-test.apk" >nul
if errorlevel 1 (
  echo Direct AI APK alias verification failed.
  exit /b 1
)
echo.
echo Test APK created:
echo %CD%\build\app\outputs\flutter-apk\zhiyi-direct-ai-test.apk
