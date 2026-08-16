# 智忆伴老正式版构建说明

## 正式版方案

正式版使用：

```text
Flutter production flavor
  -> Supabase Edge Function zhiyi-intent
  -> GLM-4-Flash-250414
```

GLM API Key 只保存在 Supabase Function Secrets，不写入 APK/AAB。原有 `standard` Proxy、`directTest` 直连测试和 `edgeTest` 均继续保留；正式版新增 `production` flavor，不重构老人端业务代码。

## 1. 创建永久发布签名

只需要执行一次：

```powershell
cd C:\Users\20437\Downloads\zhiyi_app
powershell -ExecutionPolicy Bypass -File .\setup_release_signing.ps1
```

脚本会在终端中安全询问密码，不会把密码写入源码或聊天。它会生成：

```text
android/app/zhiyi-release.keystore
android/key.properties
```

这两个文件已加入忽略规则。必须把 keystore 和密码离线备份到安全位置；如果丢失，应用上架后可能无法继续发布更新。

## 2. 检查代码

```powershell
$work = "C:\Users\20437\Documents\Codex\2026-07-29\readme-md-project-status-md-codex\work"
$env:PATH = "$work\flutter\bin;$work\android-sdk\platform-tools;$env:PATH"
$env:ANDROID_HOME = "$work\android-sdk"
$env:ANDROID_SDK_ROOT = "$work\android-sdk"
$env:PUB_CACHE = "$work\pub-cache"
$env:PUB_HOSTED_URL = "https://pub.flutter-io.cn"

cd C:\Users\20437\Downloads\zhiyi_app
flutter pub get
flutter analyze
flutter test
```

## 3. 构建正式 APK 和 AAB

```powershell
cmd /c build_production_release.cmd
```

产物：

```text
build/app/outputs/flutter-apk/zhiyi-production-release.apk
build/app/outputs/bundle/productionRelease/zhiyi-production-release.aab
```

- APK：用于真机安装和赛前演示。
- AAB：用于华为 AppGallery 等应用市场提交。

构建脚本会强制检查正式签名，不会静默使用 Debug key。

## 4. 安装正式 APK

```powershell
$adb = "$work\android-sdk\platform-tools\adb.exe"
& $adb devices
& $adb install -r "C:\Users\20437\Downloads\zhiyi_app\build\app\outputs\flutter-apk\zhiyi-production-release.apk"
```

`production`、`standard` 和 `edgeTest` 使用同一个 applicationId，会互相覆盖并保留同包名数据；`directTest` 是独立应用。

2026-08-10 已成功生成并签名：

- `zhiyi-production-release.apk`：约 56.7 MB，已通过 APK v2 签名验证。
- `zhiyi-production-release.aab`：约 54.2 MB，可用于应用市场提交。

## 5. 发布前仍需人工完成

1. 完成正式版真机闭环测试；如果手机已有 Debug/测试签名同包名版本，首次安装需先卸载旧版。
2. 在华为和至少一台非华为 Android 手机上测试。
3. 准备隐私政策、用户协议、权限用途和数据删除说明。
4. 准备应用图标、截图、介绍、备案/主体资料等平台要求材料。
5. 保存每次发布使用的版本号、AAB 哈希和签名证书信息。
