@echo off
setlocal EnableExtensions

set "WORK=C:\Users\20437\Documents\Codex\2026-07-29\readme-md-project-status-md-codex\work"
set "PATH=%WORK%\flutter\bin;%WORK%\android-sdk\platform-tools;%PATH%"
set "ANDROID_HOME=%WORK%\android-sdk"
set "ANDROID_SDK_ROOT=%WORK%\android-sdk"
set "PUB_CACHE=%WORK%\pub-cache"
set "PUB_HOSTED_URL=https://pub.flutter-io.cn"

set "AI_PROXY_CLIENT_TOKEN="
for /f "usebackq tokens=1,* delims==" %%A in ("ai_proxy\.env") do (
  if "%%A"=="AI_PROXY_CLIENT_TOKEN" set "AI_PROXY_CLIENT_TOKEN=%%B"
)

adb reverse tcp:8787 tcp:8787
if errorlevel 1 (
  echo.
  echo ADB reverse failed. Check that the phone is connected and authorized.
  exit /b 1
)

flutter run -d 3JV0224522003760 --flavor standard ^
  --dart-define=AI_PROXY_URL=http://127.0.0.1:8787/v1/intent ^
  --dart-define=AI_PROXY_CLIENT_TOKEN=%AI_PROXY_CLIENT_TOKEN% ^
  --dart-define=AI_PROXY_ALLOW_INSECURE_HTTP=true
