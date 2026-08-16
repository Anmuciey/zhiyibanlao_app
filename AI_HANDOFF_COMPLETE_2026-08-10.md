# 智忆伴老完整 AI 交接文档

> 文档版本：2026-08-10  
> 项目版本：`1.0.0+1`  
> 当前平台：Flutter Android  
> 交接目的：让下一位 AI 或开发者不依赖历史聊天，也能理解现状、继续开发、构建和验收。  
> 最高原则：不要重构现有老人端核心结构，不要重新运行 `flutter create .` 覆盖 Android 工程。

## 1. 一页结论

“智忆伴老”已经不是空壳或原型图，而是可构建、可安装的 Android MVP。现有老人端已经形成“自然语言或语音输入 → 解析 → 用户确认 → 本地入库 → 系统排程 → 退出 App、锁屏后通知 → 自动朗读”的核心闭环；生活记忆、家属邀请码同步、家属受控新增、三种 AI 接入方式也已进入工程。

截至 2026-08-10：

- `flutter analyze --no-pub`：No issues found。
- `flutter test --no-pub`：41 tests passed。
- `standard`、`directTest`、`edgeTest` 三个 Debug APK 均构建成功。
- 已新增正式 `production` flavor，使用 Supabase Edge AI；production Debug 编译已通过。
- 正式 Release 强制要求独立 keystore，不会静默使用 Debug 签名。
- 正式 production Release 已构建成功：AAB 约 54.2 MB，APK 约 56.7 MB；APK 已通过 Android APK Signature Scheme v2 验证。
- 老人端提醒退出 App、锁屏后到点通知的闭环曾在 Android 真机验证通过。
- 通知触发时原生 TTS 会朗读“称呼 + 小智提醒您 + 提醒内容”。
- Huawei ASR fallback 在当前华为真机上已实现并曾验证可识别语音。
- Supabase 家属同步和家属代新增代码已经完成。
- Supabase Edge Function `zhiyi-intent` 已真实部署并返回 HTTP 200。
- Edge 服务端已验证不会为“明天记得告诉我睡觉”擅自猜时间。
- Edge APK 尚需在当前最新云端部署后做一次完整真机回归；2026-08-10 最后检查时 ADB 未检测到手机。
- 正式签名 APK/AAB 已生成；尚未完成最终多品牌真机回归、隐私材料和应用市场提交验收。

## 2. 权威信息与目录

### 2.1 信息优先级

后续 AI 判断事实时按以下优先级：

1. 当前真实源码。
2. 本文档。
3. `SUPABASE_EDGE_AI_README.md`。
4. `AI_HANDOFF_CURRENT_POST_CLEANUP_2026-08-05.md`。
5. 旧 `README.md`、`PROJECT_STATUS.md`、`CODEX_NEXT.md` 和旧交接文档。

旧文档记录了历史阶段，部分内容已经过期。例如旧 README 曾要求生成平台工程，但当前 Android 工程已经存在，绝对不要再次生成覆盖。

### 2.2 三个重要目录

| 用途 | 路径 |
| --- | --- |
| 用户实际开发、构建和安装工程 | `C:\Users\20437\Downloads\zhiyi_app` |
| Codex 工作副本 | `C:\Users\20437\Documents\Codex\2026-07-29\readme-md-project-status-md-codex\zhiyi_app` |
| Flutter、Android SDK、ADB、Pub 缓存 | `C:\Users\20437\Documents\Codex\2026-07-29\readme-md-project-status-md-codex\work` |

修改前必须先确认当前目录。工作副本和 Downloads 实际工程不是同一目录；如果在工作副本修改，需要明确同步到实际工程，并核对文件哈希或差异。

## 3. 产品定位与边界

### 3.1 面向谁

主要用户是轻度记忆能力下降、视力下降或不熟悉复杂智能手机操作的老人。产品不是通用聊天机器人，而是帮助老人完成：

1. 设置和接收生活提醒。
2. 记录、查询生活物品的位置。
3. 用语音、自然语言和朗读降低操作门槛。
4. 在老人授权下，让家属查看状态并代为新增提醒或记忆。

### 3.2 明确不做什么

- 不让 AI 直接写数据库或直接注册通知。
- 不把模型一句“成功”当作真实业务成功。
- 不提供服药剂量、补服、停药、换药等医疗判断。
- 当前家属端不做复杂聊天、远程控制、远程删除或任意修改。
- 第一版不为了拆家属端而重构老人端。
- 不把 GLM secret、Supabase secret/service-role key 或服务器密码写进 APK。

## 4. 总体架构

```text
老人/家属
   ↓
Flutter 适老化页面
   ↓
本地规则解析 ──无法可靠理解──> 选定的 AI 通道
   ↓                            ↓
结构化意图 <─────────────────────
   ↓
Flutter 校验 + 用户确认
   ↓
SQLite 本地数据库
   ├─ ReminderService
   ├─ NotificationService
   ├─ Android AlarmManager / 本地通知
   └─ ReminderSpeechReceiver 原生 TTS

SQLite ←→ Supabase 家属同步/RPC ←→ 家属查看和受控新增
```

设计核心是“本地优先、AI 辅助、系统执行”：常见表达本地直接处理，AI 只解决语言理解；即使 AI 或云端暂时不可用，本地提醒和已排程通知仍应可用。

## 5. 源码地图

### 5.1 应用与页面

| 文件 | 职责 |
| --- | --- |
| `lib/main.dart` | 初始化 SQLite、通知，恢复未完成提醒，启动 App 后后台同步家属数据 |
| `lib/app.dart` | MaterialApp、主题和首页壳 |
| `lib/features/home/home_shell.dart` | 首页、提醒、记忆、我的四栏导航和页面刷新 |
| `lib/features/home/home_page.dart` | 问候、今日事项、“和我说”主要入口 |
| `lib/features/assistant/assistant_page.dart` | 语音/文字输入、等待状态、追问、确认、AI 源状态、执行意图 |
| `lib/features/reminders/reminders_page.dart` | 提醒列表、完成、延后、取消、完成归档折叠、手动新增 |
| `lib/features/reminders/reminder_service.dart` | 提醒落库、幂等、通知排程、完成/取消/延期业务 |
| `lib/features/memories/memories_page.dart` | 生活记忆查看、删除、自动/手动朗读 |
| `lib/features/family/family_page.dart` | 老人邀请码、授权开关、同步、家属查看和代新增 |
| `lib/features/settings/settings_page.dart` | 称呼、通知和朗读设置、数据清除、家属入口 |
| `lib/features/medications/medications_page.dart` | 基础用药记录页面；不进行医疗决策 |

### 5.2 核心服务

| 文件 | 职责 |
| --- | --- |
| `lib/core/database/database_service.dart` | SQLite 初始化和 CRUD |
| `lib/core/database/models.dart` | 提醒、生活记忆、用药模型 |
| `lib/core/database/data_reset.dart` | 清除本地数据和确认流程 |
| `lib/core/notification/notification_service.dart` | 通知渠道、时区、排程、取消、恢复 |
| `lib/core/speech/speech_service.dart` | `speech_to_text`、Huawei ASR fallback、`flutter_tts` |
| `lib/core/ai/intent_parser.dart` | 本地中文意图、时间和物品句式解析 |
| `lib/core/ai/ai_intent_decoder.dart` | 校验 AI JSON，阻止字段缺失和模型猜测 |
| `lib/core/ai/remote_intent_parser.dart` | standard 的 HTTPS Proxy 调用 |
| `lib/core/ai/direct_glm_intent_parser.dart` | directTest 的 GLM 直连调用 |
| `lib/core/ai/supabase_edge_intent_parser.dart` | edgeTest 的 Supabase Edge 调用和限流回退 |
| `lib/core/sync/supabase_family_service.dart` | 邀请码、上传、拉取、家属快照和代新增 |

### 5.3 Android 原生部分

| 文件 | 职责 |
| --- | --- |
| `android/app/src/main/kotlin/com/zhiyibanlao/zhiyi_app/MainActivity.kt` | Flutter MethodChannel、Huawei ASR 和原生提醒朗读桥接 |
| `android/app/src/main/kotlin/com/zhiyibanlao/zhiyi_app/ReminderSpeechReceiver.kt` | AlarmManager 广播接收、锁屏/后台通知触发和原生 TTS |
| `android/app/src/main/AndroidManifest.xml` | 麦克风、通知、精确闹钟、Receiver 等声明 |
| `android/app/build.gradle.kts` | 三个 flavor、Huawei 依赖、Java/Kotlin 17 和打包配置 |

## 6. 当前业务功能

### 6.1 提醒闭环

标准流程：

1. 用户说或输入“两分钟后提醒我喝水”。
2. 本地解析器优先解析；不确定时才请求所选 AI 通道。
3. 页面显示识别结果并请求用户确认。
4. 确认后先写入 SQLite。
5. 写入成功后注册 Flutter 本地通知和 Android AlarmManager 朗读任务。
6. 到点显示通知，并由原生接收器朗读提醒内容。
7. 完成后进入折叠归档区，避免页面无限增长。

支持常见相对时间和中文绝对时间，例如“两分钟后”“半小时后”“明早八点”“明天下午四点半”“晚上十二点”。如果只有“明天”而没有几点，必须追问，不能使用明天当前时刻。

### 6.2 通知自动朗读

有用户称呼时：

```text
王爷爷，小智提醒您：现在您应该喝水了。
```

没有有效称呼时：

```text
小智提醒您：现在您应该喝水了。
```

通知显示与 TTS 是两条能力。若有通知但不朗读，先检查媒体音量、静音/勿扰、系统 TTS 引擎和厂商电池策略，不要先改解析逻辑。

### 6.3 生活记忆

已经覆盖多种自然说法：

- “水杯在衣服架上。”
- “记得水杯在衣服架上。”
- “我的抽屉在水泥柜里。”
- “公交卡我顺手搁蓝色外套兜里了。”
- “钥匙我放到玄关抽屉了。”

解析器会剥离“记得、告诉我、我把、顺手、搁、放到”等叙述壳，只保存真正的物品名和位置。查询支持“我的水杯在哪里”等表达。

### 6.4 语音和朗读

- 通用入口使用 `speech_to_text`。
- 华为设备在系统识别不可用或失败时可走 Huawei ML Kit ASR fallback。
- 语音识别文字和手动输入文字进入同一意图解析流程。
- 页面提示、确认结果、记忆内容可自动朗读，并保留手动朗读按钮。
- 开始录音前停止 TTS，避免 App 自己的声音被麦克风再次识别。

非华为设备是否能识别语音，取决于系统是否提供可用的 Android `RecognitionService`；Huawei fallback 不保证跨品牌。

### 6.5 家属功能第一版

家属功能暂时位于同一个 App 中：

- 老人生成邀请码。
- 老人选择是否同步生活记忆。
- 家属输入邀请码查看今日/未来提醒及完成状态。
- 家属只能查看老人明确授权的生活记忆。
- 家属可以新增提醒或生活记忆。
- 家属不能修改或删除已有记录，不能远程控制老人手机。
- 老人端启动、恢复或回到相关页面时进行尽力而为的自动同步。
- 家属新增提醒拉回本地后写入 SQLite 并安排系统通知。
- 网络失败不会阻塞老人本地使用。

Supabase 相关 SQL：

- 工作区根目录 `SUPABASE_FAMILY_READONLY_SETUP.sql`
- 工作区根目录 `SUPABASE_FAMILY_WRITE_MIGRATION.sql`

主要 RPC：`create_elder_account`、`sync_reminder`、`sync_memory`、`family_snapshot`、`family_add_reminder`、`family_add_memory`。

## 7. 三条 AI 通道

### 7.1 standard：HTTPS AI Proxy

```text
App → ai_proxy/server.mjs → GLM-4-Flash-250414
```

- App 只持有 Proxy URL 和客户端令牌。
- GLM key 位于 Proxy `.env`。
- 适合传统独立服务器部署。
- 旧信息显示原服务器可能在 2026-08-06 到期，当前在线状态必须重新确认。
- 未配置 Proxy 时 App 使用本地规则，页面会显示“正式版未配置 AI Proxy”。

### 7.2 directTest：App 直连 GLM

```text
App → GLM-4-Flash-250414
```

- 独立包名 `com.zhiyibanlao.zhiyi_app.directtest`。
- Key 编译进测试 APK，可被提取。
- 只用于临时验证，禁止作为正式发行包。
- 与 standard/edgeTest 可以同时安装，但三者 SQLite 数据不共享。

### 7.3 edgeTest：Supabase Edge Function

```text
App → Supabase Edge Function zhiyi-intent → GLM-4-Flash-250414
```

这是当前已经部署、且不把 GLM secret 放进 APK 的云端方案：

- Supabase project ref：`slxljespmjjnyttnrzli`。
- Edge Function：`supabase/functions/zhiyi-intent/index.ts`。
- 限流迁移：`supabase/migrations/20260810_edge_ai_rate_limits.sql`。
- `GLM_API_KEY` 已保存在 Function Secrets，不在代码和 APK 中。
- 默认每设备每分钟 5 次、每天 50 次，输入最多 300 个 Unicode 字符。
- 设备随机 ID 经 SHA-256 后用于限流，不保存用户原句。
- 2026-08-10 已部署并真实验证 HTTP 200。
- 服务端对缺少具体时间的提醒进行确定性二次校验，不能信任模型猜测。

`edgeTest` 与 `standard` 使用相同 applicationId，以沿用当前 Huawei ASR 配置，因此会互相覆盖；`directTest` 可与它们并存。

### 7.4 AI 意图协议和安全边界

允许的主要意图：

- `create_reminder`
- `query_today`
- `save_object`
- `query_object`
- `medical_risk`
- `clear_all_data`
- `unknown`

AI 只返回结构化 JSON。Flutter 必须检查意图、时间、内容和缺失字段；涉及创建或保存时先向用户确认。只有 SQLite 写入和通知排程真实完成后，才能反馈“已设置”。

## 8. 数据与云端

### 8.1 本地 SQLite

数据库版本当前为 1，核心表：

- `reminders`
- `object_memories`
- `medication_records`
- `medication_checkins`

本地数据是老人日常使用的主数据源。云同步不是提醒触发的前提。

### 8.2 Supabase 家属同步

云端表通过 RLS 和受控 RPC 访问。App 可以携带 publishable key，但绝不能携带 `service_role` 或 secret key。

“清除全部数据”主要清理本地 SQLite、配对和本地设置，不自动删除云端历史行。若重新配对并同步，云端数据可能再次出现，这是当前设计，不是清除按钮无效。

### 8.3 不得泄露的内容

- `.glm_direct_test.env`
- Proxy `.env`
- GLM API key
- Supabase secret/service-role key
- 服务器密码和私钥
- Huawei `agconnect-services.json`
- 用户语音原文和个人生活记录

Supabase publishable key本来用于客户端，不属于服务器秘密，但安全仍依赖 RLS、RPC 和限流。

## 9. Android 构建版本

| flavor | App 名称 | applicationId | AI 路径 | 当前用途 |
| --- | --- | --- | --- | --- |
| `standard` | 智忆伴老 | `com.zhiyibanlao.zhiyi_app` | HTTPS Proxy | 保留的 Proxy 方案 |
| `edgeTest` | 智忆伴老-Edge测试 | `com.zhiyibanlao.zhiyi_app` | Supabase Edge | Edge 调试验证 |
| `production` | 智忆伴老 | `com.zhiyibanlao.zhiyi_app` | Supabase Edge | 正式发行方案 |
| `directTest` | 智忆伴老-直连测试 | `com.zhiyibanlao.zhiyi_app.directtest` | 直连 GLM | 临时调试 |

`production` Release 构建已加入强制签名保护。永久 keystore 已在实际工程中创建并备份到桌面的“智忆伴老正式签名备份”文件夹；没有签名文件时 `build_production_release.cmd` 会停止，不能生成冒充正式版的 Debug 签名产物。

## 10. 构建和安装

### 10.1 环境初始化

```powershell
$work = "C:\Users\20437\Documents\Codex\2026-07-29\readme-md-project-status-md-codex\work"
$env:PATH = "$work\flutter\bin;$work\android-sdk\platform-tools;$env:PATH"
$env:ANDROID_HOME = "$work\android-sdk"
$env:ANDROID_SDK_ROOT = "$work\android-sdk"
$env:ANDROID_USER_HOME = "$env:USERPROFILE\.android"
$env:PUB_CACHE = "$work\pub-cache"
$env:PUB_HOSTED_URL = "https://pub.flutter-io.cn"

cd C:\Users\20437\Downloads\zhiyi_app
flutter pub get
flutter analyze
flutter test
```

TLS 失败时优先确认 `PUB_HOSTED_URL`、代理/网络和已有 Pub cache，不要删除整个工程。

### 10.2 构建

```powershell
cmd /c build_standard_debug.cmd
cmd /c build_direct_ai_test.cmd
cmd /c build_supabase_edge_test.cmd
cmd /c build_production_release.cmd
```

输出别名：

```text
build\app\outputs\flutter-apk\zhiyi-standard-debug.apk
build\app\outputs\flutter-apk\zhiyi-direct-ai-test.apk
build\app\outputs\flutter-apk\zhiyi-supabase-edge-test.apk
build\app\outputs\flutter-apk\zhiyi-production-release.apk
build\app\outputs\bundle\productionRelease\zhiyi-production-release.aab
```

### 10.3 安装 Edge 测试版

```powershell
$adb = "$work\android-sdk\platform-tools\adb.exe"
& $adb devices
& $adb install -r "C:\Users\20437\Downloads\zhiyi_app\build\app\outputs\flutter-apk\zhiyi-supabase-edge-test.apk"
```

`install -r` 保留同包名应用的数据。不要为了安装而先卸载，否则可能清除老人本地数据。若设备不出现，检查 USB 数据线、USB 调试、手机解锁和授权弹窗。

## 11. 测试与证据

当前四个测试文件共 41 项：

- `test/demo_intent_parser_test.dart`
- `test/remote_intent_parser_test.dart`
- `test/direct_glm_intent_parser_test.dart`
- `test/supabase_edge_intent_parser_test.dart`

覆盖内容包括：

- 相对时间、中文数字时间、点半、晚上十二点。
- 时间在句首或句尾的提醒表达。
- 缺失时间时不允许 AI 猜测。
- 多种生活物品和位置口语清洗。
- 查询提醒和查询物品。
- 医疗风险拒答。
- Proxy/直连/Edge 正常结果和异常回退。
- Edge 请求鉴权、设备标识、300 字限制和 HTTP 429。

自动化测试不能替代真机系统行为。涉及通知、TTS、后台、锁屏、ASR 和家属同步时必须记录手机型号、Android 版本、APK flavor、安装命令、测试语句和结果。

## 12. 下一步按优先级执行

### P0：完成 Edge 版真机验收

1. 连接当前 Android 真机并安装 `zhiyi-production-release.apk`。如果手机已有 Debug/测试签名的同包名版本，首次安装需先卸载旧版；这会清除本地数据，重要数据应先同步云端。
2. 输入“公交卡我顺手搁蓝色外套兜里了”，确认记忆页面只保存“公交卡”和“蓝色外套兜里”。
3. 输入“明天记得告诉我睡觉”，确认 App 追问几点。
4. 补充“明天晚上八点”，确认提醒落库并显示在提醒页面。
5. 创建“两分钟后提醒我喝水”，退出 App、锁屏，确认通知和自动朗读。
6. 验证完成、延后、取消、完成归档折叠。
7. 验证断网和短时间连续请求达到限流时仍安全回退。

### P1：家属同步回归

1. 老人生成邀请码并开启/关闭记忆授权。
2. 家属输入邀请码查看提醒和完成状态。
3. 家属新增提醒，老人端自动拉回并安排通知。
4. 家属新增记忆，老人端记忆页出现。
5. 验证家属不能修改或删除既有记录。

### P2：正式发布准备

1. 正式 AI 路径已确定为 Supabase Edge；继续保留另外三种构建用于排错和验证。
2. 妥善离线备份已经创建的永久 keystore 和密码，再生成后续版本的 release APK/AAB。
3. 完成隐私政策、用户协议、权限用途说明、数据删除说明。
4. 在至少一台华为和一台非华为 Android 手机上验证。
5. 检查 App 图标、版本号、包名、截图、应用市场材料。
6. 升级或评估 `speech_to_text`、`flutter_tts` 的 Built-in Kotlin 兼容警告。

### P3：可选增强

- 独立家属端 App，但复用现有 Supabase RPC，不重构老人端。
- 重复提醒、错过提醒重试、数据冲突提示。
- 更完善的无障碍语义、字体缩放和高对比度测试。
- 监控 Edge Function 的错误率、429 和配额，但日志不得记录原始生活语句。

## 13. 排错顺序

### 语音没有文字

1. 麦克风权限。
2. 手机是否有 `RecognitionService`。
3. Huawei appId、SHA-256、`agconnect-services.json`。
4. logcat 中 `ZhiyiHuaweiAsr`、`MLASR_`。
5. 最后才检查 Dart 意图解析器。

### 提醒页面没有记录

1. 确认用户是否完成确认步骤。
2. 查看 SQLite 是否写入。
3. 再看通知是否排程。
4. 不要只看 AI 返回文本。

### 到点有通知但没有声音

1. 媒体音量和系统 TTS。
2. 静音/勿扰。
3. 电池优化和后台限制。
4. AlarmManager 精确闹钟权限。
5. `ReminderSpeechReceiver` 日志。

### Edge AI 连接失败

1. 确认安装的是 `edgeTest`，不是 standard。
2. 检查页面状态是否为“Supabase Edge AI 已配置”。
3. 查看 Function Logs 和 HTTP 状态。
4. 401/403：publishable key 或函数鉴权配置。
5. 429：设备分钟/每日限额。
6. 5xx：GLM secret、模型名、模型额度或上游网络。

### 清除后数据重新出现

检查是否重新绑定邀请码并自动从 Supabase 拉回。当前清除本地数据不等于删除云端数据。

## 14. 后续 AI 必须遵守的操作规约

1. 不重构现有老人端页面、数据库和通知主流程。
2. 不运行 `flutter create .`。
3. 不删除 `android/gradle/`、Gradle wrapper、Manifest、Huawei 配置和 `lib/core`。
4. 不把 directTest key、Proxy `.env`、Supabase secret 或 Huawei 配置输出到聊天/仓库。
5. 不用整目录覆盖实际工程；只同步明确修改的文件并核对。
6. 修改前阅读相关页面、服务、测试和本交接文档。
7. 每次改动至少运行 `flutter analyze --no-pub` 和 `flutter test --no-pub`。
8. 没有真机验证时必须写“尚未真机验证”，不能声称系统闭环通过。
9. AI 返回不是业务成功证据；需要检查 SQLite 和系统通知。
10. 保留本地规则、AI 回退、用户确认和医疗安全边界。

## 15. 建议给下一位 AI 的首条指令

```text
先完整阅读 AI_HANDOFF_COMPLETE_2026-08-10.md 和当前源码。
真实工程位于 C:\Users\20437\Downloads\zhiyi_app，Codex 工作副本位于
C:\Users\20437\Documents\Codex\2026-07-29\readme-md-project-status-md-codex\zhiyi_app。
不要重构老人端，不要运行 flutter create .，不要删除现有三条 AI 通道。
Supabase Edge Function 已部署；当前第一任务是安装 edgeTest 并完成提醒、生活记忆、
家属同步、退出 App、锁屏通知和自动朗读的真机回归。
所有修改后运行 flutter analyze 和 flutter test，并区分自动化测试与真机验证。
```

## 16. 最终交接结论

项目当前处于“核心 MVP 已完成，云端 Edge AI 已部署，正式签名 APK/AAB 已生成，等待最终真机验收和应用市场材料”的阶段。下一步不是重新设计产品，而是安装正式 APK 完成全流程回归，并准备隐私、截图和 AppGallery 发布材料。
