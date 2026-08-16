# 智忆伴老：两个版本的明确边界

项目现在包含两个互相独立的 Android 构建版本。不要混用构建命令，也不要把直连测试版上传应用市场。

| 项目 | 正式/代理版 | GLM 直连测试版 |
|---|---|---|
| Android 应用名 | 智忆伴老 | 智忆伴老-直连测试 |
| Android 包名 | `com.zhiyibanlao.zhiyi_app` | `com.zhiyibanlao.zhiyi_app.directtest` |
| Android flavor | `standard` | `directTest` |
| AI 请求路径 | App → HTTPS AI Proxy → GLM | App → GLM |
| 是否读取 `.glm_direct_test.env` | 否 | 是 |
| 是否可分发/上架 | 后续配置正式签名和线上 Proxy 后可以 | 绝对不可以 |
| 用途 | 正式开发主线 | 临时给少量测试人员验证 |

两个包名不同，因此可以同时安装在同一台手机上，数据也分别保存在各自的应用沙箱中。

## 构建正式/代理版

双击或在命令行运行：

```powershell
.\build_standard_debug.cmd
```

生成：

```text
build\app\outputs\flutter-apk\zhiyi-standard-debug.apk
```

该脚本不会读取 `.glm_direct_test.env`，也不会把 GLM Key 编译进 APK。需要连接本地 AI Proxy 真机调试时，使用：

```powershell
.\run_android_with_local_ai.cmd
```

## 构建 GLM 直连测试版

1. 在 `.glm_direct_test.env` 中填写专门创建的临时、低余额、可随时作废的 Key：

```env
GLM_DIRECT_TEST_API_KEY=在这里填写临时Key
GLM_DIRECT_TEST_MODEL=GLM-4-Flash-250414
```

2. 运行：

```powershell
.\build_direct_ai_test.cmd
```

3. 将以下文件发给测试人员：

```text
build\app\outputs\flutter-apk\zhiyi-direct-ai-test.apk
```

4. 测试结束后立刻在智谱控制台删除或禁用该 Key。

## 安全边界

APK 中的 Key 可以被提取。额度限制、短期有效、测试后作废只能降低损失，不能让客户端内置 Key 变安全。正式版必须继续通过 HTTPS Proxy 调用大模型。

直连测试版的界面会持续显示“直连测试版”，Android 桌面名称也不同，避免把它误认为正式版。

## 华为语音识别注意事项

直连测试版使用新的 Android 包名。华为 ML Kit 云端 ASR 若校验包名，需要在 AppGallery Connect 中另外注册：

```text
com.zhiyibanlao.zhiyi_app.directtest
```

并配置对应 SHA-256 和 `agconnect-services.json`。没有完成这一步时，文字输入仍可完整测试直连 GLM；部分非华为手机也可能使用系统语音识别回退。正式/代理版现有华为 ASR 配置不会被修改。
