@echo off
setlocal EnableExtensions

set "WORK=C:\Users\20437\Documents\Codex\2026-07-29\readme-md-project-status-md-codex\work"
set "PATH=%WORK%\flutter\bin;%WORK%\android-sdk\platform-tools;%PATH%"
set "ANDROID_HOME=%WORK%\android-sdk"
set "ANDROID_SDK_ROOT=%WORK%\android-sdk"
set "PUB_CACHE=%WORK%\pub-cache"
set "PUB_HOSTED_URL=https://pub.flutter-io.cn"

if not exist "android\key.properties" (
  echo.
  echo Formal signing is not configured.
  echo Run this command first:
  echo powershell -ExecutionPolicy Bypass -File .\setup_release_signing.ps1
  exit /b 1
)

if not exist ".dart_tool\package_config.json" (
  echo.
  echo Flutter dependency index is missing. Running flutter pub get in:
  echo %CD%
  call flutter pub get
  if errorlevel 1 (
    echo flutter pub get failed. Check network, PUB_HOSTED_URL, or Pub cache.
    exit /b 1
  )
)

set "ZHIYI_REQUIRE_RELEASE_SIGNING=true"

echo.
echo Building the formal Supabase Edge AI release.
echo GLM_API_KEY remains in Supabase Function Secrets and is not embedded.
echo.

call flutter build appbundle --release --flavor production --no-pub ^
  --dart-define=SUPABASE_EDGE_AI_MODE=true ^
  --dart-define=SUPABASE_EDGE_AI_FUNCTION=zhiyi-intent
if errorlevel 1 exit /b 1

call flutter build apk --release --flavor production --no-pub ^
  --dart-define=SUPABASE_EDGE_AI_MODE=true ^
  --dart-define=SUPABASE_EDGE_AI_FUNCTION=zhiyi-intent
if errorlevel 1 exit /b 1

copy /Y "build\app\outputs\bundle\productionRelease\app-production-release.aab" "build\app\outputs\bundle\productionRelease\zhiyi-production-release.aab" >nul
if errorlevel 1 exit /b 1
copy /Y "build\app\outputs\flutter-apk\app-production-release.apk" "build\app\outputs\flutter-apk\zhiyi-production-release.apk" >nul
if errorlevel 1 exit /b 1

echo.
echo Formal artifacts created:
echo %CD%\build\app\outputs\bundle\productionRelease\zhiyi-production-release.aab
echo %CD%\build\app\outputs\flutter-apk\zhiyi-production-release.apk
