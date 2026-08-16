# 智忆伴老：架构、功能现状与 AI 交接文档

更新时间：2026-08-05  
适用项目：`zhiyi_app` Flutter Android 项目  
文档用途：给项目负责人、后续开发者或其他 AI 作为当前状态的唯一优先参考之一。

> 先读这份文档，再查看代码。旧聊天记录、旧 `PROJECT_STATUS.md`、旧交接文档可能落后于当前代码，不能覆盖本文件和真实源码中的事实。

---

## 1. 先给非技术人员的结论

这个项目本质上是一个“装在老人手机里的本地生活助手”，核心目标不是聊天，而是三件事：

1. 老人可以用文字或语音说出“什么时候提醒我做什么”。
2. App 在本地保存提醒和生活记忆，并在手机系统层面发通知。
3. 家属可以凭邀请码查看数据，并代老人新增提醒或生活记忆。

它采用“本地优先”的设计：

- 手机自己的 SQLite 数据库是老人端日常使用的主数据来源。
- 手机通知由 Android 系统负责，到点后不需要电脑开着，也不需要 App 一直显示在前台。
- AI 只负责把自然语言翻译成结构化意图，例如“创建提醒、查询今天、保存物品位置”。AI 不直接写数据库、不直接注册通知。
- 网络不可用时，本地规则解析器仍然可以处理大量常见表达；AI 和云同步失败时，尽量保留本地功能。

目前是“一个 App、两种 Android 构建版本”：

- `standard`：正式方向，应该通过 HTTPS AI Proxy 调用模型；目前还需要完成正式服务和发布配置。
- `directTest`：临时测试方向，直接从手机调用 GLM，测试 APK 内含可提取的临时 API Key，只能测试，不能发布。

家属功能目前不是单独的家属 App，而是同一个 App“我的/设置”里的“家属查看”页面。后续如果比赛或产品需要，可以把它拆成独立家属端，但当前没有必要重构老人端。

---

## 2. 项目整体架构

可以把 App 想成下面几层：

```mermaid
flowchart TD
    U[老人或家属操作界面] --> A[Flutter 页面层]
    A --> B[业务编排层]
    B --> L[本地 SQLite]
    B --> N[Android 本地通知]
    B --> S[语音识别与朗读]
    B --> P[本地意图解析]
    P -->|本地无法理解时| R[正式版 HTTPS AI Proxy]
    P -->|directTest 临时版| G[GLM 直连]
    R --> M[GLM 模型]
    G --> M
    R --> D[结构化 JSON]
    G --> D
    D --> V[App 校验与用户确认]
    V --> B
    B --> C[Supabase 家属同步]
    C --> F[家属查看/代新增]
```

### 2.1 页面层：用户看到的部分

页面层只负责显示内容、接收点击/语音/文字，并把操作交给业务层。主要页面如下：

| 页面 | 代码位置 | 当前职责 |
|---|---|---|
| 首页 | `lib/features/home/home_page.dart` | 问候、待办数量、“和我说”入口、今日提醒 |
| 底部导航 | `lib/features/home/home_shell.dart` | 首页、提醒、记忆、我的四栏；负责页面刷新和恢复同步 |
| 和我说 | `lib/features/assistant/assistant_page.dart` | 文字/语音输入、等待动画、AI/本地理解、追问、确认、执行 |
| 提醒 | `lib/features/reminders/reminders_page.dart` | 今日及未来提醒、完成、延后、取消、已完成归档折叠 |
| 生活记忆 | `lib/features/memories/memories_page.dart` | 保存、查询、显示、删除物品位置记忆、朗读 |
| 我的/设置 | `lib/features/settings/settings_page.dart` | 称呼、通知权限、隐私/清除数据、家属查看入口 |
| 家属查看 | `lib/features/family/family_page.dart` | 邀请码、同步、家属查看、代新增提醒/记忆 |
| 用药记录 | `lib/features/medications/medications_page.dart` | 当前为基础记录页面，不提供医疗判断 |

### 2.2 业务层：真正决定“做不做成功”的部分

业务层位于页面和底层能力之间，负责顺序和安全边界：

- `ReminderService`：创建、完成、延后、取消提醒。
- `DatabaseService`：把提醒/记忆/用药记录写入 SQLite。
- `NotificationService`：把已经保存成功的提醒注册到 Android 系统。
- `SpeechService`：负责录音识别和文字朗读。
- `SupabaseFamilyService`：邀请码、云端同步、家属新增数据拉回老人手机。
- `ai_intent_decoder.dart`：检查 AI JSON 是否完整、字段是否合法。

重要顺序：

```text
自然语言
  -> 本地或 AI 解析
  -> App 校验
  -> 页面展示待确认内容
  -> 用户确认
  -> ReminderService / DatabaseService 执行
  -> NotificationService 注册通知
```

模型只提出“这句话可能代表什么”，App 才决定是否落库和发通知。

### 2.3 本地数据层：SQLite

文件：

```text
lib/core/database/database_service.dart
lib/core/database/models.dart
```

目前数据库版本为 1，包含四组数据：

| 表 | 用途 |
|---|---|
| `reminders` | 提醒内容、时间、状态、通知状态、完成/取消时间 |
| `object_memories` | 物品名称、位置、创建/更新时间 |
| `medication_records` | 用药名称、日程文字、可选位置 |
| `medication_checkins` | 用药记录的日期确认状态 |

本地数据的好处是：没有网络时，老人仍然能看提醒、看记忆、完成提醒，已经安排的系统通知也可以继续工作。

正式产品仍应明确数据备份、恢复和迁移策略；当前 SQLite schema 没有做复杂版本迁移。

### 2.4 系统能力层

#### 通知

文件：`lib/core/notification/notification_service.dart`

- 使用 `flutter_local_notifications`。
- Android 13+ 请求通知权限。
- Android 支持精确闹钟时使用精确调度，否则降级到系统允许的非精确调度。
- App 启动时恢复未来的待处理提醒。
- 通知支持“已完成”和“10 分钟后提醒”两个动作。
- 通知动作会重新打开数据库，更新提醒状态，而不是只改变界面文字。

历史真机闭环已经验证过：设置“两分钟后提醒我喝水”后，退出 App、锁屏，到点仍能收到通知。

#### 语音输入和朗读

文件：

```text
lib/core/speech/speech_service.dart
android/app/src/main/kotlin/com/zhiyibanlao/zhiyi_app/MainActivity.kt
```

语音识别路径：

1. 优先尝试系统 `speech_to_text`。
2. 系统识别服务不可用或识别失败时，在华为设备通过 `MethodChannel('zhiyi/huawei_asr')` 调用 Huawei ML Kit ASR。
3. Android 原生桥接在 `MainActivity.kt` 中实现，并从对应 flavor 的 `agconnect-services.json` 读取华为 App ID/API Key。

朗读路径使用 `flutter_tts`：

- AI/本地回答可以自动朗读。
- 记忆、提醒页面保留手动“朗读”按钮。

非华为手机是否能使用语音，取决于手机是否提供可用的 Android `RecognitionService`。华为 fallback 不是所有手机都能使用；它不会让 App 只能运行在华为手机上，但非华为机必须依赖系统语音识别服务。

---

## 3. AI 是如何接入的

### 3.1 AI 的作用

AI 在本项目中的作用是“理解人话”，不是代替 App 执行操作。

例如用户说：

```text
我说明天记得告诉我取快递
```

AI 应该返回类似：

```json
{
  "intent": "create_reminder",
  "content": "取快递",
  "scheduled_at": null,
  "missing_field": "time"
}
```

因为没有具体几点，App 必须继续追问，而不能擅自使用明天的当前时刻。

用户补充“明天下午三点”后，页面把前后两轮组合起来，再让用户确认，最后才创建提醒。

### 3.2 当前支持的意图

```text
create_reminder  创建生活提醒
query_today      查询今天的提醒
save_object      保存物品位置
query_object     查询物品位置
medical_risk     医疗风险问题，拒绝给出医疗判断
unknown          无法可靠判断
```

### 3.3 本地优先解析

文件：`lib/core/ai/intent_parser.dart`

本地解析器优先处理：

- “两分钟后提醒我喝水”。
- “半小时后提醒我休息”。
- “明天下午四点提醒我取快递”。
- “记得水杯在衣服架上”。
- “公交卡我顺手搁蓝色外套兜里了”。
- “我的抽屉在水泥柜里”。
- 查询今天提醒或查询物品位置。

本地规则会清理“记得、顺手、刚才、帮我”等口语填充词，避免把“记得水杯”错误当成物品名。

### 3.4 正式版 AI Proxy

文件：

```text
lib/core/ai/remote_intent_parser.dart
ai_proxy/server.mjs
```

正式版链路：

```text
App -> RemoteIntentParser -> HTTPS AI Proxy -> GLM -> JSON -> App 校验
```

Proxy 的职责：

- 把模型 API Key 留在服务器，不放进正式 APK。
- 校验请求大小、字段和模型返回值。
- 限制允许的 intent。
- 将模型错误、超时、非 JSON 结果转换为安全错误。
- App 收到失败后回退到本地解析。

Proxy 接口：

```text
GET  /health
POST /v1/intent
```

配置文件：`ai_proxy/.env`，只允许保存以下服务器配置：

```text
LLM_CHAT_COMPLETIONS_URL
LLM_MODEL
LLM_API_KEY
AI_PROXY_CLIENT_TOKEN
USE_JSON_RESPONSE_FORMAT
```

不要把 `.env`、模型 Key、Proxy Token、服务器密码写进交接文档或提交到仓库。

正式版 App 读取：

```text
AI_PROXY_URL
AI_PROXY_CLIENT_TOKEN
AI_PROXY_ALLOW_INSECURE_HTTP（仅本地 Debug）
```

生产环境必须使用 HTTPS。

### 3.5 直连测试版

文件：`lib/core/ai/direct_glm_intent_parser.dart`

直连版只在 `directTest` flavor 中启用：

```text
GLM_DIRECT_TEST_MODE=true
GLM_DIRECT_TEST_API_KEY=<临时 Key>
GLM_DIRECT_TEST_MODEL=GLM-4-Flash-250414
```

它的优点是手机不依赖电脑和 Proxy，适合快速验证模型理解；缺点是 API Key 会进入 APK，别人可以提取。因此：

- 不能上传华为应用市场。
- 只能使用低额度、短期、可随时撤销的测试 Key。
- 测试结束后必须在模型服务商控制台撤销 Key。
- 正式版必须切换到 HTTPS Proxy。

---

## 4. 当前已经实现的功能

### 4.1 老人端

- 大字号、适老化主题、底部四栏导航。
- 首页问候和今日待办数量。
- 首页“和我说”入口已放在今日提醒上方。
- 文字输入提醒和生活记忆。
- 系统语音识别、华为 ASR fallback、文字朗读。
- 创建提醒前的时间追问和用户确认。
- 相对时间、中文时间、上午/下午/晚上表达的基础解析。
- 创建、完成、延后 10 分钟、取消提醒。
- 完成提醒在提醒页归档折叠，避免页面无限变长。
- 防止快速连续点击完成/延后导致重复请求或 Flutter 红屏。
- 物品位置生活记忆的保存、查询、显示、删除。
- 自动朗读和手动朗读按钮。
- 用药记录基础页面和医疗风险安全拒答。
- 通知权限、精确闹钟权限、清除本地数据入口。

### 4.2 家属第一版

家属功能暂时在同一个 App 内，不是独立安装包。

老人端：

- 生成邀请码。
- 选择是否同步生活记忆。
- 将本地提醒和明确授权的生活记忆上传 Supabase。

家属端：

- 输入邀请码。
- 查看老人今日及未来提醒。
- 查看提醒是否完成。
- 查看老人明确授权的生活记忆。
- 代老人新增提醒。
- 代老人新增生活记忆。
- 不能远程修改已有数据。
- 不能远程删除已有数据。
- 不能远程控制老人手机。

老人手机同步：

- App 启动时尝试上传并拉取。
- App 从后台恢复时自动拉取。
- 回到首页时尝试拉取。
- 拉回家属新增提醒后写入 SQLite，并安排本地通知。
- 拉回家属新增记忆后写入本地记忆表。
- 网络失败不会阻塞本地使用。

### 4.3 Supabase 数据结构

SQL 文件：

```text
SUPABASE_FAMILY_READONLY_SETUP.sql
SUPABASE_FAMILY_WRITE_MIGRATION.sql
```

表：

- `elder_accounts`：老人账户、显示名、邀请码、有效期、撤销状态。
- `shared_reminders`：同步到云端的提醒。
- `shared_memories`：同步到云端的生活记忆和是否共享。

所有表都启用 RLS，匿名客户端不能直接读写表，只能调用受控 RPC：

```text
create_elder_account
sync_reminder
sync_memory
family_snapshot
family_add_reminder
family_add_memory
```

如果 Supabase 报 `404 function`，通常表示基础 SQL 或新增迁移没有执行完整。已执行只读初始化后，还需要执行 `SUPABASE_FAMILY_WRITE_MIGRATION.sql` 才能使用家属代新增。

---

## 5. Android 构建版本

Android 配置：`android/app/build.gradle.kts`

| 项目 | 正式方向 | 直连测试方向 |
|---|---|---|
| flavor | `standard` | `directTest` |
| applicationId | `com.zhiyibanlao.zhiyi_app` | `com.zhiyibanlao.zhiyi_app.directtest` |
| AI 路径 | HTTPS AI Proxy | App 直接调用 GLM |
| Key | 只在 Proxy 服务器 | 临时 Key 编译进测试 APK |
| Huawei 配置 | `android/app/agconnect-services.json` | `android/app/src/directTest/agconnect-services.json` |
| 是否可发布 | 完成签名和 HTTPS 后再考虑 | 禁止发布 |

两个 flavor 可以同时安装，但它们的 applicationId 不同，SQLite 数据也不共享。

Huawei ASR 原生桥接使用：

```text
com.huawei.hms:ml-computer-voice-asr-plugin:3.9.0.300
com.huawei.hms:ml-computer-voice-asr:3.9.0.300
```

当前构建使用 Java/Kotlin 17、Android Gradle Plugin 9.0.1。`flutter_tts` 和 `speech_to_text` 仍会给出未来 Built-in Kotlin 迁移警告，但当前不是构建错误。

---

## 6. 当前验证结果与真实文件

### 6.1 最新自动验证

工作副本最近一次验证：

```text
dart analyze --fatal-infos : No issues found
flutter test --no-pub     : 35 tests passed
```

测试覆盖本地解析、相对时间、口语清理、物品记忆、医疗风险、AI JSON 校验、GLM 异常回退和“不能凭空补时间”等关键规则。

最新直连测试 APK：

```text
C:\Users\20437\Downloads\zhiyi_app\build\app\outputs\flutter-apk\zhiyi-direct-ai-test.apk
```

2026-08-05 已重新构建并安装到已授权真机 `3JV0224522003760`。本轮也检查了启动日志，未发现 Flutter 致命异常。

### 6.2 两个项目目录

真实开发/构建目录：

```text
C:\Users\20437\Downloads\zhiyi_app
```

Codex 工作副本：

```text
C:\Users\20437\Documents\Codex\2026-07-29\readme-md-project-status-md-codex\zhiyi_app
```

工具环境：

```text
C:\Users\20437\Documents\Codex\2026-07-29\readme-md-project-status-md-codex\work
```

`work` 不是 App 源码，它主要存放 Flutter SDK、Android SDK、ADB 和 Pub 缓存。

同步脚本：

```text
C:\Users\20437\Documents\Codex\2026-07-29\readme-md-project-status-md-codex\APPLY_ELDER_UI_REDESIGN.ps1
```

脚本会将工作副本中选定的源码同步到 Downloads 项目，并先创建 `.ui-backup-*` 备份。不要随便将两个项目目录整目录覆盖。

---

## 7. 后续工作清单

### P0：先保证当前版本可交付

1. 在 Supabase SQL Editor 确认 `SUPABASE_FAMILY_WRITE_MIGRATION.sql` 已执行。
2. 真机测试家属代新增提醒：添加、关闭、重新打开、拉回老人端、到点通知。
3. 真机测试家属代新增记忆：添加后老人端生活记忆页出现。
4. 重新验证 directTest：两分钟提醒、退出 App、锁屏、通知动作、语音输入、物品记忆。
5. 核查 AI Proxy/VPS 的真实在线状态。用户曾说明服务器将在 2026-08-06 到期；本项目文档不能把旧服务器日志当成当前事实。
6. 如果继续使用直连 APK 测试，测试结束后撤销临时 GLM Key。

### P1：把正式版链路闭合

1. 续费或迁移 Proxy 服务器。
2. 配置 GLM 的正式模型 Key 到服务器 `.env`，绝不写入 Flutter 或 APK。
3. 配置域名、Nginx、HTTPS、健康检查和 `/v1/intent`。
4. 用 `standard` flavor 通过 `--dart-define` 指向 HTTPS Proxy。
5. 关掉电脑和 Proxy 本地窗口，确认正式版仍能独立运行；本地通知本来就不依赖电脑，AI 解析则依赖 Proxy 网络。
6. 测试断网、HTTP 429、超时、服务返回非法 JSON 时的本地回退。

### P2：正式发布准备

1. 创建正式 Android keystore，不能继续使用 debug 签名。
2. 完成 `release` 构建并生成 AAB/APK。
3. 检查正式包名、版本号、隐私政策、通知/麦克风权限说明。
4. 在华为和至少一台非华为 Android 真机测试。
5. 更新 Flutter 插件以处理 Built-in Kotlin 迁移警告。

### P3：家属端产品化

当前家属端已经满足第一版“查看 + 代新增”，但仍在老人端同一 App 内。后续可选择：

- 继续保持同一 App，增加明显的“老人/家属模式”入口；或
- 新建独立家属 App，只复用 Supabase 数据模型和 API；
- 不建议为了拆分家属端而重构现有老人端核心数据/通知结构。

第一版家属端不应扩展为复杂聊天、远程控制、远程删除或任意修改。

---

## 8. 后续 AI 的操作规约

### 8.1 必须遵守

1. 不要重构老人端现有页面和本地通知主流程。
2. 不要重新运行 `flutter create .` 覆盖现有 Android 工程。
3. 不要复制两套业务源码；`standard` 和 `directTest` 使用同一套 Dart 源码。
4. 不要将 GLM API Key、Proxy Token、服务器密码、`.env` 内容写进公开文档。
5. AI 只能输出结构化意图，不能直接写 SQLite、注册通知或宣称业务成功。
6. 任何提醒必须先落库，再尝试注册通知；通知失败不能伪装成成功。
7. 修改后至少运行 `dart analyze --fatal-infos` 和 `flutter test --no-pub`。
8. 涉及真实 Downloads 项目或真机安装时，先确认目标路径和 APK flavor。

### 8.2 修改后的最小验证顺序

在 PowerShell 中：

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

直连测试 APK：

```powershell
cmd /c build_direct_ai_test.cmd
```

正式方向 Debug APK：

```powershell
cmd /c build_standard_debug.cmd
```

安装直连测试 APK：

```powershell
$adb = "$work\android-sdk\platform-tools\adb.exe"
& $adb devices
& $adb install -r "C:\Users\20437\Downloads\zhiyi_app\build\app\outputs\flutter-apk\zhiyi-direct-ai-test.apk"
```

### 8.3 代码定位速查

| 要改什么 | 优先查看 |
|---|---|
| 提醒解析 | `lib/core/ai/intent_parser.dart`、`ai_intent_decoder.dart` |
| 正式 AI | `lib/core/ai/remote_intent_parser.dart`、`ai_proxy/server.mjs` |
| 直连 AI | `lib/core/ai/direct_glm_intent_parser.dart` |
| 提醒写入/完成/延后 | `lib/features/reminders/reminder_service.dart` |
| SQLite | `lib/core/database/database_service.dart`、`models.dart` |
| 系统通知 | `lib/core/notification/notification_service.dart` |
| 语音/朗读 | `lib/core/speech/speech_service.dart`、`MainActivity.kt` |
| 家属同步 | `lib/core/sync/supabase_family_service.dart`、两个 Supabase SQL 文件 |
| 页面导航 | `lib/features/home/home_shell.dart` |
| 家属新增弹窗 | `lib/features/family/family_page.dart` |
| 构建 flavor | `android/app/build.gradle.kts` |

---

## 9. 常见误区

### “电脑关机后提醒还会不会响？”

会。已经安排成功的提醒由手机系统保存和触发，不依赖电脑。电脑只在使用本地 Proxy 或通过 USB 调试时参与 AI 请求/开发流程。

### “电脑关机后 AI 还能不能用？”

取决于版本：

- `directTest`：只要手机有网络并且临时 Key 仍有效，可以直接请求 GLM。
- `standard`：必须有可访问的 HTTPS AI Proxy；如果 Proxy 在电脑本地且电脑关机，AI 请求会失败，但本地规则仍可工作。

### “家属能不能修改老人数据？”

当前第一版不能修改或删除已有数据。家属只能读取，并新增提醒/记忆；新增记录由老人端下一次同步拉回。

### “Supabase publishable key 是不是服务器密码？”

不是。客户端可以使用 publishable/anon key，但数据安全要靠 RLS 和受控 RPC。`service_role`/secret key 绝不能放进 App。

### “直连测试 APK 能不能上传华为开发者平台？”

不能。它含有可提取的临时 GLM Key，只用于验证功能。正式发布必须是 `standard` + HTTPS Proxy + 正式签名。

---

## 10. 当前项目一句话状态

老人端的本地提醒、系统通知、语音/朗读、生活记忆和 AI 意图理解已经形成可运行 MVP；家属端第一版的“邀请码查看 + 代新增”代码已经接入，新增弹窗红屏问题已修复；当前距离可正式交付的主要差距是 Supabase 家属写入迁移确认、Proxy 服务器续期/HTTPS 验收、正式签名和跨设备发布测试，而不是重新设计老人端架构。

