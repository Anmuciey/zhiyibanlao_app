# 智忆伴老项目：当前唯一有效的 AI 交接文档

更新时间：2026-07-30  
适用项目：Flutter Android「智忆伴老」  
交接原则：接手者必须先完整阅读本文，再检查真实文件；不要根据旧聊天或旧状态文档重新实现已经稳定的功能。

---

## 1. 当前结论

项目已经不是“只有源码、尚未生成 Android 工程”的阶段。当前已经完成 Android 工程、真机通知、华为 ASR、TTS、物品记忆、本地意图解析、AI Proxy、GLM-4.7-Flash，以及一个不依赖电脑/Proxy 的 GLM 直连临时测试版本。

当前有两个 Android 构建版本，但它们共用同一套 Flutter 业务源码，通过 Android product flavor 分离。不要复制两份业务源码继续开发。

| 项目 | 正式/代理版 | GLM 直连测试版 |
|---|---|---|
| flavor | `standard` | `directTest` |
| Android 应用名 | 智忆伴老 | 智忆伴老-直连测试 |
| applicationId | `com.zhiyibanlao.zhiyi_app` | `com.zhiyibanlao.zhiyi_app.directtest` |
| AI 路径 | App → HTTPS AI Proxy → GLM | App → GLM |
| GLM Key | 只允许在 Proxy 服务端 | 临时 Key 被编译进测试 APK |
| 华为 AGC 配置 | `android/app/agconnect-services.json` | `android/app/src/directTest/agconnect-services.json` |
| 能否正式分发 | 配置正式签名、线上 HTTPS Proxy 后可以 | 不可以 |
| 是否可同时安装 | 是 | 是 |

测试版与正式版包名、桌面应用名、数据沙箱、华为应用配置和构建命令均不同。源码放在同一个项目里属于正常 flavor 架构，不表示两个安装包混用。

---

## 2. 以哪个目录为准

### 2.1 用户日常开发目录

```text
C:\Users\20437\Downloads\zhiyi_app
```

这是用户运行 Flutter、构建 APK 和继续开发时使用的主项目目录。

### 2.2 Codex 工作副本

```text
C:\Users\20437\Documents\Codex\2026-07-29\readme-md-project-status-md-codex\zhiyi_app
```

这是受当前 Codex 文件权限约束而创建的工作副本。2026-07-30 的 Dart 修改先在这里完成，再通过 `SYNC_TO_DOWNLOADS.cmd` 同步到 Downloads 项目。

接手者必须先比较两个目录的关键文件时间和内容。不要默认 Codex 工作副本一定比 Downloads 新，也不要整目录盲目覆盖。当前 Downloads 项目已经拥有 flavor、直连解析器和两份华为配置。

### 2.3 工具目录，不是 App 源码

```text
C:\Users\20437\Documents\Codex\2026-07-29\readme-md-project-status-md-codex\work
```

其中主要包括：

- `flutter/`：Flutter 3.44.8 stable SDK
- `android-sdk/`：Android SDK、platform-tools、adb
- `pub-cache/`：Dart/Flutter 包缓存
- `gradle-home/`、`gradle-user-home/`：Gradle 缓存
- 若干 SDK/NDK/Gradle ZIP 和解压临时目录

不要在 `work/` 中开发 App 功能。

---

## 3. 真实构建产物

2026-07-30 21:53 已成功生成直连测试 APK，并由用户安装到手机：

```text
C:\Users\20437\Downloads\zhiyi_app\build\app\outputs\flutter-apk\app-directtest-debug.apk
```

文件信息：

```text
大小：153,482,187 bytes（约 146.4 MiB）
SHA-256：E22771BD90168371906FFCC2089AA46E028BE3B0FB8CB7AACF5A750CB2E73E5F
```

该 APK 是 Debug 构建，因此包含 Flutter Debug 引擎、调试符号和多 ABI 原生库，体积较大属于正常现象。发布版或按 ABI 拆分后会明显减小。

同目录还有：

```text
app-debug.apk
```

其信息为：

```text
大小：168,653,042 bytes
SHA-256：98271816E95063EEC27E177C0182D6B72E65B709399C621B58705A1F9822F5D7
```

这是此前旧脚本生成的普通 Debug APK，不应当作当前标准版发布物，也不要误认为直连测试版。

`build_direct_ai_test.cmd` 设计上会把 flavor APK另存为：

```text
zhiyi-direct-ai-test.apk
```

当前现场已确认存在的是 `app-directtest-debug.apk`。不要因为缺少重命名副本就认为构建失败。

---

## 4. 当前验证状态

### 4.1 自动化验证

2026-07-30 在 Codex 工作副本中完成：

```text
flutter analyze --no-pub
结果：No issues found
```

```text
flutter test --no-pub
结果：25 tests passed
```

覆盖：

- 本地时间和相对时间提醒解析
- “n 分钟后提醒我 xx”
- 物品记录和查询
- “顺手、顺便、刚才”等口语填充清理
- 医疗风险拒绝
- AI Proxy 结构化返回
- AI Proxy 异常回退
- GLM 直连请求头、模型和 JSON 结果
- GLM 直连异常回退

### 4.2 用户真机确认过的能力

历史对话中用户已经确认：

- “两分钟后提醒我喝水”可以正确解析。
- App 退出、后台关闭、锁屏后，到点仍能收到通知。
- 华为 ASR 后续已经恢复正常。
- 物品不再只能记录“眼镜”，可记录其他物品。
- 生活记忆保存和显示已修复。
- 自动朗读已经加入，并保留手动“朗读”按钮。
- AI Proxy 阶段测试未发现明显问题。
- 直连测试版 APK 已成功安装到手机。

### 4.3 尚需对直连测试版重新验收

安装成功不等于全部能力已验收。接手者应让用户在直连测试版中测试：

- [ ] 桌面名称明确显示“智忆伴老-直连测试”
- [ ] 页面显示“直连测试版”标识
- [ ] 文字输入复杂表达能调用 GLM
- [ ] “明天下午可别让我忘了取快递”会继续追问准确时间
- [ ] 回答时间后能组合上一轮内容，不重复死循环
- [ ] “公交卡我顺手搁蓝色外套兜里了”提取为公交卡/蓝色外套兜里
- [ ] 华为 ASR 能识别文字
- [ ] 创建两分钟提醒，退出、锁屏后能通知
- [ ] 网络断开或 GLM 异常时 App 不崩溃并回退本地解析

---

## 5. Flutter 源码结构

```text
lib/main.dart
```

初始化数据库和通知服务，再启动 App。

```text
lib/app.dart
```

MaterialApp 和主题入口。

```text
lib/core/database/
```

- `database_service.dart`：SQLite 初始化和 CRUD
- `models.dart`：Reminder、ObjectMemory、MedicationRecord 等模型

数据库为每个 Android applicationId 各自保存。正式版和直连测试版数据互不共享。

```text
lib/core/notification/notification_service.dart
```

负责本地通知：

- 初始化时区和通知插件
- Android 通知权限
- exact alarm 能用时精确调度，不能用时降级
- App 启动时恢复未来提醒
- 通知动作“已完成”和“10 分钟后提醒”

```text
lib/features/reminders/reminder_service.dart
```

提醒业务层。创建提醒时先保存数据库，再注册系统通知；通知失败不能回复“已经设置成功”。

```text
lib/core/speech/speech_service.dart
```

语音层：

- 优先尝试系统 `speech_to_text`
- 华为设备使用 `MethodChannel('zhiyi/huawei_asr')` 回退
- TTS 使用 `flutter_tts`
- 自动朗读和手动朗读按钮均保留

```text
android/app/src/main/kotlin/com/zhiyibanlao/zhiyi_app/MainActivity.kt
```

华为 ML Kit ASR 原生桥接，使用 BuildConfig 中按 flavor 生成的 Huawei App ID/API Key。

```text
lib/core/ai/intent_parser.dart
```

`DemoIntentParser`，本地优先，不依赖网络。支持常见提醒、物品记忆、查询和医疗风险分类。

```text
lib/core/ai/remote_intent_parser.dart
```

正式版 AI Proxy 客户端。本地规则无法理解时才请求 `AI_PROXY_URL`；网络、超时、非 2xx 或非法 JSON 时回退本地解析器。

```text
lib/core/ai/direct_glm_intent_parser.dart
```

仅直连测试版使用。直接请求：

```text
https://open.bigmodel.cn/api/paas/v4/chat/completions
```

默认模型：

```text
GLM-4-Flash-250414
```

该解析器仍然本地优先，只有本地返回 `unknown` 才调用 GLM。

```text
lib/core/ai/ai_intent_decoder.dart
```

正式 Proxy 和直连 GLM 共用的结构化结果验证器。AI 只能返回意图，不允许直接写数据库、注册通知或宣称业务成功。

```text
lib/features/assistant/assistant_page.dart
```

统一处理：

- 语音/文字输入
- AI 等待动画
- 提醒缺时间时追问
- 用户确认后才执行提醒/记忆
- 自动朗读反馈
- 直连测试版标识

---

## 6. Android flavor 与华为 ASR 配置

配置文件：

```text
android/app/build.gradle.kts
```

正式版：

```text
flavor：standard
applicationId：com.zhiyibanlao.zhiyi_app
appLabel：智忆伴老
```

测试版：

```text
flavor：directTest
applicationIdSuffix：.directtest
最终 applicationId：com.zhiyibanlao.zhiyi_app.directtest
appLabel：智忆伴老-直连测试
versionNameSuffix：-direct-test
```

正式版华为配置：

```text
android/app/agconnect-services.json
package_name：com.zhiyibanlao.zhiyi_app
app_id：118472283
```

直连测试版华为配置：

```text
android/app/src/directTest/agconnect-services.json
package_name：com.zhiyibanlao.zhiyi_app.directtest
app_id：118481251
```

两份文件都已存在于 Downloads 主项目。不要互相覆盖。

用户此前表示华为后台的 SHA-256 和 ASR 已启用。直连测试版后来新建了单独华为应用和配置文件。仍建议真机再检查直连 flavor 的 ASR。

---

## 7. AI 的两条路径

### 7.1 正式版：必须走 Proxy

```text
App
  → RemoteIntentParser
  → HTTPS AI Proxy /v1/intent
  → GLM-4.7-Flash
  → 结构化 JSON
  → App 校验
  → 用户确认
  → Database/NotificationService 执行
```

正式版工厂函数：

```text
createIntentParser()
```

正式版只读取：

```text
AI_PROXY_URL
AI_PROXY_CLIENT_TOKEN
AI_PROXY_ALLOW_INSECURE_HTTP（仅本地 Debug）
```

正式版不读取 `GLM_DIRECT_TEST_API_KEY`。

### 7.2 直连测试版：只用于临时跨手机测试

```text
App
  → DirectGlmIntentParser
  → GLM-4.7-Flash
  → 结构化 JSON
  → App 校验
  → 用户确认
  → Database/NotificationService 执行
```

测试版通过编译参数读取：

```text
GLM_DIRECT_TEST_MODE=true
GLM_DIRECT_TEST_API_KEY
GLM_DIRECT_TEST_MODEL=GLM-4-Flash-250414
```

测试版 Key 来自：

```text
.glm_direct_test.env
```

该 Key 可以从 APK 中提取。只允许使用独立、低余额、短期有效、可随时作废的 Key。测试完成后必须撤销，绝不能上传应用市场。

---

## 8. AI Proxy 与服务器状态

本地 Proxy 目录：

```text
C:\Users\20437\Downloads\zhiyi_app\ai_proxy
```

入口：

```text
ai_proxy/server.mjs
```

接口：

```text
GET /health
POST /v1/intent
```

支持 intents：

```text
create_reminder
query_today
save_object
query_object
medical_risk
unknown
```

历史交接记录显示 Proxy 曾部署到 Ubuntu VPS：

```text
公网 IP：192.140.181.112
服务目录：/root/ai_proxy
PM2 进程名：zhiyi-ai
计划域名：api.lain-jw.online
```

这些服务器信息在本轮没有重新登录验证。用户最新明确说明服务器到期日是：

```text
2026-08-06
```

旧交接文档中写的 `2026-07-31` 已过期，不再作为当前事实。

历史状态：

- VPS 内部 `GET /health` 曾返回 configured=true。
- Proxy → GLM-4.7-Flash 曾调用成功。
- DNS、Nginx、HTTPS、公网 Flutter 切换在旧交接时尚未完全验收。

接手者下一步必须重新验证服务器真实状态，不能直接相信旧日志：

```text
服务器是否仍在线
PM2 zhiyi-ai 是否 online
域名解析是否生效
HTTPS /health 是否可访问
公网 POST /v1/intent 是否成功
服务器是否已经续费超过 2026-08-06
```

---

## 9. 构建与运行命令

先进入：

```powershell
cd C:\Users\20437\Downloads\zhiyi_app
```

工具环境：

```powershell
$work = "C:\Users\20437\Documents\Codex\2026-07-29\readme-md-project-status-md-codex\work"
$env:PATH = "$work\flutter\bin;$work\android-sdk\platform-tools;$env:PATH"
$env:ANDROID_HOME = "$work\android-sdk"
$env:ANDROID_SDK_ROOT = "$work\android-sdk"
$env:ANDROID_USER_HOME = "$env:USERPROFILE\.android"
$env:PUB_CACHE = "$work\pub-cache"
$env:PUB_HOSTED_URL = "https://pub.flutter-io.cn"
```

验证：

```powershell
flutter pub get
flutter analyze
flutter test
```

构建正式 Debug flavor：

```powershell
.\build_standard_debug.cmd
```

或：

```powershell
flutter build apk --debug --flavor standard
```

构建直连测试 flavor：

```powershell
.\build_direct_ai_test.cmd
```

正确日志必须出现：

```text
assembleDirectTestDebug
```

正确原始产物：

```text
build\app\outputs\flutter-apk\app-directtest-debug.apk
```

本地 Proxy 真机联调：

```powershell
cd ai_proxy
node server.mjs
```

另一个终端：

```powershell
cd C:\Users\20437\Downloads\zhiyi_app
.\run_android_with_local_ai.cmd
```

该脚本使用 `adb reverse tcp:8787 tcp:8787`，因此只适合手机 USB 连接电脑的本地联调。

---

## 10. 安全文件：不得上传或泄露

以下文件可能包含凭证：

```text
.glm_direct_test.env
ai_proxy/.env
android/app/agconnect-services.json
android/app/src/directTest/agconnect-services.json
```

原则：

- 不要在交接文档、聊天、截图、Git 中写入真实 Key/Token/密码。
- `.glm_direct_test.env` 中的 Key 已编译进当前直连 APK，测试结束后应撤销。
- 旧交接记录称 GLM Key、Proxy Token、VPS 凭证曾在历史聊天/日志中出现过；若尚未轮换，应立即轮换。
- 正式发布版禁止内置 GLM Key。

---

## 11. 当前已知问题与风险

1. `README.md`、`PROJECT_STATUS.md`、`CODEX_NEXT.md` 中仍有“没有 Flutter 环境、APK 未构建”等过期描述。本文是当前唯一有效状态来源。
2. 直连测试 APK 是 Debug 构建，体积约 146.4 MiB，不代表 Release 体积。
3. `flutter_tts` 和 `speech_to_text` 会产生 Built-in Kotlin 迁移警告；当前构建成功，但未来 Flutter 版本可能要求插件升级。
4. Android Release 仍使用 Debug 签名配置，不能直接上架。
5. 直连 APK 包含可提取的 GLM Key，只能临时测试。
6. 服务器将于 2026-08-06 到期，是近期最高优先级外部风险。
7. 公网 HTTPS Proxy 的最终状态没有在本轮重新验证。
8. 家属端和跨设备云同步尚未开始。
9. 用药页面仍主要是安全边界下的记录骨架，不提供医疗判断。
10. UI 曾被用户评价“有点丑”，适老化视觉仍需系统性改进，但不得破坏现有稳定业务结构。

---

## 12. 后续产品路线

### P0：立即处理

1. 验证直连测试版的 GLM、华为 ASR、通知完整闭环。
2. 测试结束后撤销直连 APK 内嵌 Key。
3. 在 2026-08-06 前续费服务器或迁移服务。
4. 重新验证公网域名、Nginx、HTTPS 和 `/v1/intent`。
5. 构建并验证真正的 `standard` flavor，不要使用旧 `app-debug.apk` 当正式包。

### P1：正式版脱离电脑

1. 正式版只连接公网 HTTPS AI Proxy。
2. 拔 USB、关闭电脑，用手机独立网络测试复杂表达。
3. 关闭 Proxy/断网/模拟 429，确认回退和错误提示。
4. 创建 Release keystore，移除 Release Debug 签名。
5. 构建 Release APK/AAB，第二台手机验收。

### P2：老人端完善

1. 统一适老化 UI、字号、对比度、按钮尺寸和空状态。
2. 完整验收通知完成/延期/取消动作。
3. 增加更多设备兼容测试，特别是非华为 Android。
4. 增加数据导出、备份和明确的隐私说明。

### P3：家属端

老人端稳定后再实现：

```text
家属登录
绑定老人
查看今日提醒
查看完成状态
查看老人明确授权的生活记忆
```

第一版先不要做复杂聊天、远程任意操作或复杂双向同步。

---

## 13. 不允许接手者做的事情

- 不要重构已经稳定的老人端目录结构。
- 不要删除本地解析器；AI 必须保留本地 fallback。
- 不要让 AI 直接写 SQLite 或注册通知。
- 不要取消用户确认步骤。
- 不要把 GLM Key 写入正式 flavor。
- 不要用测试版 APK 上架或大范围分发。
- 不要覆盖两份 `agconnect-services.json`。
- 不要根据旧文档重复生成 Android 工程。
- 不要把旧 `app-debug.apk` 当成正式 `standard` flavor。

---

## 14. 接手 AI 的第一轮检查清单

1. 完整阅读本文。
2. 检查 `C:\Users\20437\Downloads\zhiyi_app` 的真实文件。
3. 确认两个 AGC JSON 的 package_name 分别正确。
4. 确认 `build.gradle.kts` 中有 `standard` 和 `directTest`。
5. 运行 `flutter analyze` 和 `flutter test`。
6. 不读取或输出任何 `.env` 的真实值。
7. 询问用户直连测试版以下结果：
   - 桌面名称
   - 页面测试标识
   - ASR
   - GLM 复杂语句
   - 两分钟通知闭环
8. 再决定是修直连测试问题，还是回到公网正式 Proxy。

---

## 15. 可清理文件建议

用户表示直连测试版已安装，无需要文件可以删除。但没有获得删除具体目标的明确授权前，不应自动删除。

必须保留：

```text
C:\Users\20437\Downloads\zhiyi_app
两个 agconnect-services.json
lib/
android/
test/
ai_proxy/
pubspec.yaml
pubspec.lock
app-directtest-debug.apk（至少保留到测试完成）
本文
```

测试完成并撤销 Key 后，可以清空或删除：

```text
.glm_direct_test.env
```

若未来还要构建测试 APK，可保留一个不含 Key 的空模板。

可再生成的缓存：

```text
zhiyi_app/build/
zhiyi_app/.dart_tool/
zhiyi_app/android/.gradle/
```

删除这些缓存不会删除源码，但会让下一次构建重新下载/编译，当前网络不稳定时不建议急着删除。

`work/` 中的下载 ZIP、`*-extract`、`*-incomplete` 和额外 Gradle 缓存可能占用数 GB。只有在确认 Flutter、Android SDK、Gradle 构建仍可正常运行并核对精确路径后才能清理，禁止整目录删除 `work/`。

---

## 16. 状态来源优先级

发生冲突时按以下顺序判断：

1. 用户最新真机反馈
2. 当前真实源码、配置和 APK
3. 本文
4. 2026-07-30 之前的旧交接文档
5. 聊天中的早期推测

本文确认的最后现场状态：

```text
直连测试 flavor 已构建
直连测试 APK 已安装到用户手机
正式版和测试版包名已分离
正式版和测试版华为 AGC 配置已分离
直连测试版完整功能验收结果仍待用户反馈
```
