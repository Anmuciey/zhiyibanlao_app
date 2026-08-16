# 智忆伴老：清理后当前状态与 AI 交接文档

> 初版日期：2026-08-05；最近更新：2026-08-10  
> 更新提示：2026-08-10 已生成 `AI_HANDOFF_COMPLETE_2026-08-10.md`，后续以新文档和当前源码为准；本文保留作为清理阶段记录。

## 1. 项目定位

“智忆伴老”是一个 Flutter Android 老人端 MVP，核心目标是让老人用自然语言、语音和大字体界面完成三类事情：

1. 设置并接收提醒。
2. 记录和查询生活物品位置（生活记忆）。
3. 通过“和我说”入口使用本地规则或 GLM AI 理解中文表达。

当前家属能力仍放在同一个 App 内，属于第一版只读同步加受控写入：家属通过邀请码查看今日提醒、完成状态和老人明确授权的生活记忆，并可代老人新增提醒或记忆；家属不能远程修改、删除、控制老人手机，也没有复杂聊天功能。

## 2. 清理结果与目录边界

### 2.1 真实工程位置

- 实际开发/安装工程：`C:\Users\20437\Downloads\zhiyi_app`
- 本次交接用工作副本：`C:\Users\20437\Documents\Codex\2026-07-29\readme-md-project-status-md-codex\zhiyi_app`
- Flutter、Android SDK、Pub 缓存工具链：`C:\Users\20437\Documents\Codex\2026-07-29\readme-md-project-status-md-codex\work`

实际工程和工作副本不是同一个目录。修改代码前先确认当前 `pwd`，不要把工作副本误当成安装目标。

### 2.2 已清理内容

清理只针对可再生构建物、缓存、调试备份和临时验证文件；没有删除 Dart、Kotlin、Gradle 配置、测试、AI Proxy、Supabase SQL 或密钥配置。

实际工程中已送入 Windows 回收站的内容：

- `build/`
- `.dart_tool/`
- `android/build/`
- `android/.gradle/`
- `android/.kotlin/`
- `.flutter-plugins-dependencies`
- 全部 `.ui-backup-*` 调试备份目录（共 26 个）

工作副本中的同类生成物也已送入回收站；工作区根目录下的 `.apkcheck/`、`.localappdata/`、`.tool-cache/` 临时目录同样已送入回收站。回收站操作可恢复，确认长期不需要后再由用户手动清空。

### 2.3 保留内容

- `lib/`、`test/`：业务源码和测试。
- `android/`：Android 工程、Manifest、原生 ASR/TTS/AlarmManager 代码、Gradle wrapper。
- `ai_proxy/`：标准版 AI 代理源码和启动脚本；没有 `node_modules`，需要时再 `npm install`。
- `pubspec.yaml`、`pubspec.lock`、`analysis_options.yaml`。
- `.glm_direct_test.env`：直连测试配置，严禁提交或公开。
- Huawei `agconnect-services.json`（若存在于 Android 工程中）：ASR 配置，严禁公开。
- 构建脚本：`build_direct_ai_test.cmd`、`build_standard_debug.cmd`、`run_android_with_local_ai.cmd`。
- 当前文档和历史文档：历史文档不删除，避免丢失决策背景，但不再作为当前事实来源。

## 3. 当前架构（不要重构老人端核心结构）

```text
Flutter 页面
  -> services / core
  -> SQLite 本地数据
  -> 本地规则解析 或 HTTPS AI Proxy / 直连 GLM
  -> 结构化意图 JSON
  -> 写入提醒/记忆数据库
  -> flutter_local_notifications + Android AlarmManager
  -> 锁屏/退出 App 后通知与原生 TTS
```

### 3.1 重要源码地图

- `lib/main.dart`：Flutter 入口、初始化。
- `lib/app.dart`：主题和路由。
- `lib/features/home/home_shell.dart`：老人端底部导航。
- `lib/features/home/assistant_page.dart`：和我说、语音/文字输入、AI 调用和等待动画。
- `lib/features/reminders/reminders_page.dart`：提醒列表、完成/归档折叠、手动新增。
- `lib/features/reminders/reminder_service.dart`：解析意图后保存提醒并安排通知。
- `lib/features/memories/memories_page.dart`：生活记忆展示和朗读。
- `lib/features/settings/settings_page.dart`：称呼、朗读、数据清除和 AI 状态。
- `lib/features/family/family_page.dart`：邀请码、同步、家属只读查看与受控新增。
- `lib/features/medications/medications_page.dart`：用药相关页面。
- `lib/core/database/database_service.dart`：SQLite 表、CRUD、初始化。
- `lib/core/database/models.dart`：提醒、记忆、药物等模型。
- `lib/core/database/data_reset.dart`：本地全部数据清除及确认流程。
- `lib/core/notification/notification_service.dart`：通知渠道、时区和排程。
- `lib/core/speech/speech_service.dart`：语音识别、Huawei ASR fallback、权限和状态。
- `lib/core/ai/intent_parser.dart`：本地中文规则解析、相对/绝对时间和物品句式清洗。
- `lib/core/ai/ai_intent_decoder.dart`：AI 返回 JSON 的校验和容错。
- `lib/core/ai/remote_intent_parser.dart`：标准版 Proxy 调用。
- `lib/core/ai/direct_glm_intent_parser.dart`：直连测试版 GLM 调用。
- `lib/core/sync/supabase_family_service.dart`：Supabase 邀请码、同步和家属操作。
- `android/app/src/main/kotlin/.../MainActivity.kt`：Android MethodChannel、Huawei ASR 接入。
- `android/app/src/main/kotlin/.../ReminderSpeechReceiver.kt`：AlarmManager 广播接收器，通知触发时原生朗读。
- `android/app/src/main/AndroidManifest.xml`：麦克风、通知、精确闹钟、Boot receiver 等声明。
- `android/app/build.gradle.kts`、`android/settings.gradle.kts`：Android/Flutter/Huawei 构建配置。

## 4. 已实现功能

### 4.1 提醒闭环

当前闭环已经在 Android 真机验证过：

1. 说“两分钟后提醒我喝水”或输入同类文字。
2. 解析为结构化提醒，先写入 SQLite。
3. 安排本地通知和原生 AlarmManager。
4. 退出 App、锁屏后到点仍收到通知。
5. 触发时同时执行原生 TTS。
6. 点击完成后进入已完成归档折叠区，避免列表无限变长。

时间解析支持“几分钟后”“今天/明天 + 上午/下午/晚上 + 时分”“明早八点”等常见中文表达。不要把“明天记得告诉我睡觉”误判为“明天此刻”；无法确定具体时间时应追问，而不是擅自创建提醒。

### 4.2 通知自动朗读

`ReminderSpeechReceiver.kt` 在通知触发时组装：

- 有称呼：`王爷爷，小智提醒您：现在您应该喝水了。`
- 无称呼：`小智提醒您：现在您应该喝水了。`

称呼从 Flutter SharedPreferences 的 `flutter.display_name` 读取；空值或默认“您好”时不加姓名。通知显示和 TTS 是两条通道，App 被移除、屏幕锁定时仍由 Android receiver 工作。

设备静音、勿扰模式、音量为零、系统 TTS 引擎缺失或厂商后台限制，可能导致“有通知但无声音”；这属于设备设置，不要先改业务逻辑。

### 4.3 语音识别

- `speech_to_text` 为通用入口。
- Huawei 设备可通过 Huawei ML Kit ASR fallback。
- 语音结果回到同一个自然语言解析器，因此语音和文字应产生一致的提醒/记忆。
- Huawei ASR 的 `appId`、SHA-256、网络和厂商服务状态必须正确；出现 `3002 appId is invalid` 时先查 AppGallery Connect 和 `agconnect-services.json`，不要用 AI 解决。

### 4.4 生活记忆

支持“水杯在衣服架上”“记得我的抽屉在水泥柜里”“公交卡我顺手搁蓝色外套兜里了”等表达。解析时会去掉“记得、告诉我、我把、顺手搁、放在”等叙述壳，只保存物品和位置；查询时可用“我的水杯在哪里”。

### 4.5 家属端第一版

老人端生成邀请码并选择是否同步生活记忆；家属输入邀请码后可读今日提醒、完成状态和已授权记忆。家属新增提醒/记忆通过受控 RPC 写入云端，老人端自动同步时拉回本地；家属不能修改/删除既有数据。

## 5. AI 接入方式

### 5.1 标准版（推荐给正式使用）

```text
App -> HTTPS AI Proxy (`ai_proxy/server.mjs`) -> GLM-4-Flash-250414
```

Proxy 的 `.env` 中保存 API key，App 只保存 Proxy URL。服务器密钥不应进入 APK，正式部署需 HTTPS、限流、日志脱敏和密钥轮换。

### 5.2 directTest（仅测试）

directTest flavor 直接从 App 请求 GLM：

- `GLM_DIRECT_TEST_MODE=true`
- `GLM_DIRECT_TEST_API_KEY=...`
- `GLM_DIRECT_TEST_MODEL=GLM-4-Flash-250414`

直连 key 能从 APK 或网络请求中提取，即使是免费 key 也不要作为正式版方案；测试结束应在模型平台撤销并换新 key。标准版和 directTest 是两个 Android applicationId，数据目录也分离。

### 5.3 Supabase Edge AI（已部署）

第三条通道已经作为独立 `edgeTest` flavor 实现：

```text
App -> Supabase Edge Function (`zhiyi-intent`) -> GLM-4-Flash-250414
```

- Flutter 调用端：`lib/core/ai/supabase_edge_intent_parser.dart`
- Edge Function：`supabase/functions/zhiyi-intent/index.ts`
- 限流迁移：`supabase/migrations/20260810_edge_ai_rate_limits.sql`
- 部署说明：`SUPABASE_EDGE_AI_README.md`
- 构建脚本：`build_supabase_edge_test.cmd`

GLM Key 只保存在 Supabase Function Secrets。默认每设备每分钟 5 次、每天 50 次，单次输入最多 300 字；本地规则能理解时不调用 Edge。

2026-08-10 已在 Supabase 项目 `slxljespmjjnyttnrzli` 完成 SQL 迁移、保存 `GLM_API_KEY`、部署 `zhiyi-intent`，并关闭平台的 legacy JWT 校验（函数内部仍校验 publishable key 和设备限流）。真实 HTTP 调用已验证：物品语句能得到正确物品与位置；“明天记得告诉我睡觉”会返回 `missing_field=time` 且 `scheduled_at=null`。服务端额外加入确定性校验，防止模型在没有具体时间时擅自猜测。

`edgeTest` 使用与 standard 相同的 Android applicationId，以复用当前 Huawei ASR 配置；两者不能同时安装，但构建方式和 AI 代码路径互相独立。directTest 仍为独立包名，可与它们并存。

### 5.4 AI 意图协议

AI 只能返回结构化 JSON，常见 intent：

- `create_reminder`
- `query_today`
- `save_object`
- `query_object`
- `medical_risk`
- `clear_all_data`
- `unknown`

AI 不直接写 SQLite、不直接安排通知、不声称“已经成功”。Flutter 端必须校验 intent、时间、内容和置信度，保存成功后才给用户成功反馈；AI 失败时回退本地规则或明确提示。

## 6. Supabase 家属同步

工作区根目录保留：

- `SUPABASE_FAMILY_READONLY_SETUP.sql`
- `SUPABASE_FAMILY_WRITE_MIGRATION.sql`

主要 RPC：`create_elder_account`、`sync_reminder`、`sync_memory`、`family_snapshot`、`family_add_reminder`、`family_add_memory`。使用 publishable/anon key 和 RLS，不要把 service-role key 放入 App。

清除本地数据只清理本机 SQLite、邀请码和配对状态，不会删除云端行；重新配对并同步后，云端数据可能再次出现，这是设计行为。

## 7. 构建、安装和验证

清理后第一次构建会重新生成 `.dart_tool/` 和 `build/`，这是正常现象；不需要手动恢复它们。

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
cmd /c build_direct_ai_test.cmd
cmd /c build_standard_debug.cmd
cmd /c build_supabase_edge_test.cmd
```

真机安装：

```powershell
$adb = "$work\android-sdk\platform-tools\adb.exe"
& $adb devices
& $adb install -r "C:\Users\20437\Downloads\zhiyi_app\build\app\outputs\flutter-apk\zhiyi-direct-ai-test.apk"
```

若设备不出现，先开启 USB 调试、解锁手机并在授权弹窗点“允许”；不要把 `flutter run` 的 Windows/Edge 设备当成 Android 真机。

## 8. 最近验证记录

2026-08-10 的最新源码验证结果：

- `flutter analyze --no-pub`：No issues found。
- `flutter test --no-pub`：41 tests passed。
- standard Debug APK 构建成功。
- directTest Debug APK 构建成功，产物名为 `zhiyi-direct-ai-test.apk`。
- edgeTest Debug APK 构建成功，产物名为 `zhiyi-supabase-edge-test.apk`。
- 三个最新 APK 已复制到 `build/app/outputs/flutter-apk/`；standard 和 directTest 曾安装到真机 `3JV0224522003760`。Edge 云端函数已部署并通过真实接口测试，edgeTest 只剩真机安装与完整回归。
- 自动朗读、直连 GLM、家属同步相关源码均已进入工程。

清理操作没有修改业务源码，只移除了可再生目录和临时备份；重新验证时按第 7 节执行即可。

## 9. 后续工作清单

### P0：当前最应该做

1. 用 edgeTest 真机回归：AI 状态、限流、提醒、退出 App、锁屏、到点通知和“王爷爷，小智提醒您……”朗读。
2. 测试常见自然语言：相对时间、明天/今晚、记忆保存、查询、完成归档、误说“清除/清楚全部数据”。
3. 测试家属：邀请码、今日同步、已完成状态、授权记忆、家属新增后老人自动同步。
4. 保留失败日志，但不要把用户语音、API key 或完整个人数据提交到仓库。

### P1：上线前必须做

1. 检查 AI Proxy 的服务器到期时间、HTTPS、GLM key 余额/限额和 429/5xx 处理；旧记录曾提示服务器在 2026-08-06 到期，接手时必须重新确认。
2. 配置正式签名 keystore，生成 release APK/AAB；debug APK 只能用于测试。
3. 完成隐私说明、麦克风/通知/精确闹钟权限说明和数据删除说明。
4. 在不同 Android 品牌测试 ASR、后台保活、Doze、重启后闹钟和 TTS。

### P2：可选增强

- 后续再拆分独立家属端 App；第一版不需要重构老人端。
- 增加提醒重复规则、失败重试和更细的同步冲突提示。
- 优化 UI 时只改页面和主题，不改变数据库、通知和意图协议。

## 10. 交接禁区与排错顺序

- 不要运行 `flutter create .`，会覆盖现有 Android 结构。
- 不要删除 `android/gradle/`、Gradle wrapper、Manifest、Huawei 配置或 `lib/core`。
- 不要把直连 key、Proxy `.env`、`.glm_direct_test.env`、`agconnect-services.json` 发给别人或提交 Git。
- 不要把“AI 返回成功”当作业务成功；必须看到数据库写入和通知排程结果。
- 标准版显示“Proxy 未配置”时，检查 Proxy URL/HTTPS/服务器状态；directTest 显示连接失败时，检查模型名、key、网络和 429。
- 语音无文字时先查麦克风权限、系统 RecognitionService、Huawei appId/SHA 和 logcat，再查解析器。
- 通知无声音时先查通知权限、铃声/媒体音量、勿扰模式、TTS 引擎和厂商电池策略。
- “清除全部数据”后云端数据重新出现，先确认是否重新配对并自动同步，不要误判为清除失败。

## 11. 给下一位 AI 的第一轮操作

1. 阅读本文件和实际工程 `pubspec.yaml`、`lib/core`、`lib/features`、`android/app`。
2. 确认工作目录与实际工程目录，不要只看历史 `PROJECT_STATUS.md`。
3. 先运行 `flutter analyze --no-pub` 和 `flutter test --no-pub`；需要完整构建时再执行 `flutter pub get`。
4. 修改前保留当前行为：提醒闭环、原生 TTS、ASR fallback、家属读写边界和 directTest/standard flavor。
5. 每次改动后说明实际验证的设备、命令和结果；没有真机验证就不要声称完成闭环。

## 12. 交接结论

当前工程不是“从零开始”的 Flutter 空壳，而是一个可构建、可安装、核心闭环已验证的 Android MVP。清理后保留了所有源码和配置，删除的只是可再生构建/缓存/调试文件。下一位 AI 应以 P0 真机回归和 P1 正式发布准备为主，不应重新生成工程或重构老人端核心结构。
