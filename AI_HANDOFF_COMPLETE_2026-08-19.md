# 智忆伴老完整 AI 交接文档

> 文档版本：2026-08-19  
> App 版本：`1.0.1+2`  
> 当前 Git 分支：`feature/medication-v1`  
> 用药功能提交：`b4ee040 feat: add daily medication reminders`  
> 真实工程：`C:\Users\20437\Downloads\zhiyi_app`  
> 目的：让下一位 AI 或开发者不依赖历史聊天即可准确继续工作。

## 0. 接手时必须先知道的结论

“智忆伴老”是一个 Flutter Android、本地优先的适老生活助手。它不是普通聊天机器人，也不是只依靠服务器运行的 App。

核心设计为：

```text
用户语音/文字
    ↓
本地规则优先理解，必要时 AI 辅助
    ↓
Flutter 校验意图和必要字段
    ↓
SQLite 保存真实业务数据
    ↓
Android 系统通知 + AlarmManager 原生朗读
    ↓
可选 Supabase 家属同步
```

截至 2026-08-19：

- 老人端普通提醒、生活记忆、语音输入、TTS、锁屏通知和通知朗读均已实现。
- 每日用药提醒已从“静态记录骨架”升级为真实功能。
- 用药语音入口已统一到首页“和我说”；用药页只负责查看、手动添加、修改时间、启用和暂停，避免出现两套语音状态机。
- 家属可以查看、添加、修改和暂停每日用药提醒。
- 用药同步 SQL `20260819_medication_reminders.sql` 已由用户在 Supabase 执行成功。
- `flutter analyze --no-pub` 通过，无问题。
- `flutter test --no-pub` 通过，共 52 项测试。
- Android/Kotlin 原生编译通过。
- production Release APK 构建成功，约 57.1 MB；固定文件名为 `build/app/outputs/flutter-apk/zhiyi-production-release.apk`。
- production Release 已使用原正式签名无损覆盖安装到真机，ADB 返回 `Success`。
- 每日用药“退出 App → 锁屏 → 到点通知并朗读”仍需要用户完成最终真机等待验收。
- 家属修改用药后老人端自动拉取的云端闭环仍需要双端真机验收。
- 本地 Git 已提交；分支比 `origin/feature/medication-v1` 领先 2 个提交。
- 2026-08-19 当前开发机无法连接 GitHub 443，因此新提交尚未推送。

## 1. 权威信息优先级

下一位 AI 判断项目事实时按以下顺序：

1. 当前源码和 Git 状态。
2. 本文档 `AI_HANDOFF_COMPLETE_2026-08-19.md`。
3. `SUPABASE_EDGE_AI_README.md`、`FORMAL_RELEASE_README.md`。
4. `AI_HANDOFF_COMPLETE_2026-08-10.md`。
5. 旧 `README.md`、`PROJECT_STATUS.md`、`CODEX_NEXT.md` 和更早交接文件。

旧文档可用于了解历史，但其中“平台工程未生成”“数据库版本 1”“用药只是骨架”“测试 41 项”等信息已经过期。

## 2. 不得破坏的开发约束

1. 不重构现有老人端四栏结构。
2. 不运行 `flutter create .`，Android 平台工程已经存在且包含华为 ASR、签名和原生朗读代码。
3. 不删除或整体替换 `android/`、`lib/core/`、Gradle wrapper、Manifest、Huawei 配置。
4. AI 只负责语言理解，不能直接写数据库、注册通知或声称业务成功。
5. 只有 SQLite 写入和系统通知注册实际成功后，UI 才能回复“已经设置”。
6. 不提供剂量、停药、换药、补服等医疗判断。
7. 不把 GLM key、Supabase secret/service-role key、签名密码或服务器密码写入仓库和聊天。
8. 修改后至少运行 `flutter analyze --no-pub` 和 `flutter test --no-pub`。
9. 涉及通知、锁屏、朗读、ASR 和家属同步时，自动化测试不能替代真机验收。

## 3. 产品端结构

当前没有两个完全独立的 APK。老人功能和家属功能暂时位于同一个 App：

```text
智忆伴老 App
├─ 老人端主界面
│  ├─ 首页
│  ├─ 提醒
│  ├─ 记忆
│  └─ 我的
│     ├─ 每日用药提醒
│     └─ 家属查看/邀请码
└─ 家属查看页面
   ├─ 输入邀请码
   ├─ 查看提醒状态
   ├─ 查看授权记忆
   ├─ 代老人新增提醒/记忆
   └─ 查看和维护每日用药提醒
```

这种方式是第一版的低成本方案。以后可以建立独立家属 App，但应复用现有 Supabase RPC，不要为拆 App 重构老人端核心业务。

## 4. Flutter 应用层

### 4.1 启动过程

入口为 `lib/main.dart`：

1. 初始化 Flutter Binding。
2. 初始化 `DatabaseService`。
3. 初始化 `NotificationService`。
4. 恢复未完成普通提醒和已启用每日用药提醒。
5. 启动 `ZhiyiApp`。
6. 后台尽力上传本地家属数据并拉取云端变更。

云端失败不会阻止 App 启动，本地提醒也不依赖电脑或服务器持续开机。

### 4.2 页面导航

`lib/features/home/home_shell.dart` 使用 `IndexedStack` 保持四个页面：

| 页面 | 文件 | 职责 |
| --- | --- | --- |
| 首页 | `home_page.dart` | 问候、今日概览、“和我说”入口 |
| 提醒 | `reminders_page.dart` | 待办、完成、延期、取消、完成归档折叠 |
| 记忆 | `memories_page.dart` | 物品位置查看、删除、朗读 |
| 我的 | `settings_page.dart` | 称呼、权限、用药、家属、隐私、清除数据 |

App 从后台恢复时，`HomeShell` 会尽力拉取家属端云端数据并刷新提醒和记忆页面。

## 5. 语言理解与 AI 层

### 5.1 本地规则优先

核心解析器为 `lib/core/ai/intent_parser.dart` 中的 `DemoIntentParser`。

本地规则负责高频、确定性的表达：

- “两分钟后提醒我喝水”
- “明天下午四点半提醒我取快递”
- “水杯在衣服架上”
- “公交卡我顺手搁蓝色外套兜里了”
- “每天晚上八点提醒我吃降压药”

本地能完整理解时通常不调用 AI，降低等待时间和费用。用药安排是明确例外：用户已于 2026-08-19 明确同意把用药语句中的药品名称和服药时间发送到 Supabase Edge Function 和 GLM，因此完整和缺少时间的每日用药表达都会调用所选 AI 通道；网络失败或限流时安全回退到本地解析。

### 5.2 结构化意图

主要意图包括：

- `createReminder`
- `createMedication`
- `queryToday`
- `saveObject`
- `queryObject`
- `clearAllData`
- `medicalRisk`
- `unknown`

AI JSON 由 `ai_intent_decoder.dart` 二次校验。模型不能把“明天提醒我睡觉”擅自解释成“明天当前时刻”；没有具体几点时必须追问。若未说日期的钟点今天已经过去，按下一次该钟点处理，避免创建过去时间。解码层仍保留旧 Edge Function 兼容逻辑。

### 5.3 三种 AI 路径

| flavor | AI 路径 | 用途 |
| --- | --- | --- |
| `standard` | App → HTTPS AI Proxy → GLM | 保留的独立代理方案 |
| `directTest` | App → GLM | 临时直连测试，Key 会进入 APK |
| `edgeTest` | App → Supabase Edge → GLM | Edge 调试 |
| `production` | App → Supabase Edge → GLM | 当前正式发行路径 |

production 和 edgeTest 现在会根据 flavor 自动启用 Supabase Edge AI，即使手工构建时漏写 `SUPABASE_EDGE_AI_MODE` 也不会再次静默退回无 AI 模式。production 不需要电脑开机。只要手机有网络、Supabase Edge Function 和 GLM 服务可用，App 可独立调用 AI。AI 不可用时，本地规则仍能处理常见提醒、记忆和用药语句。

`supabase/functions/zhiyi-intent/index.ts` 已增加 `create_medication`、第一人称计划句保护和过去时间保护，并于 2026-08-19 通过 Supabase CLI 部署到项目 `slxljespmjjnyttnrzli`。线上实测：“每天晚上八点提醒我吃降压药”返回 `create_medication / 降压药 / 20:00`；“我要在下午三点去超市买菜”返回 `create_reminder / 去超市买菜`，不会再保存为物品位置，若当天 15:00 已过去则安排到下一次 15:00。

## 6. 普通提醒业务

普通提醒由 `ReminderService` 协调：

```text
解析结果
  ↓
检查内容、时间、幂等键
  ↓
SQLite 写入 reminders
  ↓
NotificationService 注册系统通知
  ↓
Android 原生 AlarmManager 注册同一时刻的朗读任务
```

支持一次性提醒、今日和未来列表、完成、10 分钟后再提醒、取消、完成归档折叠，以及 App 启动后恢复未到期提醒。

通知展示和语音朗读是两条并行链路。即使原生 TTS 桥接异常，系统通知仍应尽量保留。

## 7. 每日用药提醒

### 7.1 产品边界

用药提醒只记录用户、家属或医护人员已经确认的安排：药品名称和每日时间。它不判断药量、不建议服药、不处理停药、换药和补服。

### 7.2 老人端入口

老人可以通过两种方式添加：

1. 在“和我说”中输入或说：“每天晚上八点提醒我吃降压药”。
2. 在“我的 → 每日用药提醒”中点击“手动添加”，填写药品名称和每日时间。

用药页不再包含独立语音按钮；所有语音识别统一经过首页“和我说”的 ASR、意图解析、AI 回退、数据库写入和通知排程链路。

可以修改药名和时间，也可以暂停/重新启用。当前没有远程删除，暂停用于安全停止每日通知并避免云端删除冲突。

### 7.3 数据结构

`MedicationRecord` 包含 `id`、`displayName`、`scheduleText`、`timeMinutes`、`isEnabled`、兼容字段 `locationText`、`createdAt` 和 `updatedAt`。

SQLite 版本为 2。由版本 1 升级时给 `medication_records` 增加：

- `time_minutes INTEGER`
- `is_enabled INTEGER NOT NULL DEFAULT 1`

旧记录没有明确时间时 `timeMinutes` 保持 null，不进行猜测和自动排程。

### 7.4 每日通知与朗读

`NotificationService.scheduleDailyMedication()` 计算下一个时间，注册 Flutter 每日通知，并通过 MethodChannel 调用 Android `scheduleDaily`。`ReminderSpeechReceiver` 到点朗读后为第二天重新注册 AlarmManager。

朗读示例：

```text
王爷爷，小智提醒您：现在您应该按已确定的安排服用降压药了。
```

当前一个记录代表一个药品的一个每日时间。同一药品多个时间需要创建多条记录；复杂多时段模型尚未实现。

`medication_checkins` 表仍存在，但“已经服药”确认和家属查看服药确认尚未真正实现，不能把收到通知推断为已经服药。

## 8. SQLite 数据层

数据库文件由 `sqflite` 管理，当前 schema 版本为 2。

| 表 | 用途 |
| --- | --- |
| `reminders` | 普通一次性提醒和完成状态 |
| `object_memories` | 物品名称与位置 |
| `medication_records` | 每日用药安排 |
| `medication_checkins` | 预留服药确认，业务未完成 |

本地 SQLite 是老人端的日常主数据源。Supabase 是家属同步层，不是通知触发的唯一数据源。

## 9. 通知和 Android 原生层

`NotificationService` 负责通知权限、精确闹钟检测、普通提醒和每日用药排程、取消和恢复。

`MainActivity.kt` 暴露 `schedule`、`scheduleDaily`、`cancel`、`cancelAll`。`ReminderSpeechReceiver.kt` 不依赖 Flutter Engine，即使 App 从最近任务划掉或锁屏，仍可由 AlarmManager 唤醒并调用 Android TTS。

当前没有专门的设备重启 `BOOT_COMPLETED` Receiver；App 再次启动会恢复排程，但“手机重启后未打开 App 仍保证每日朗读”尚未验收。

## 10. 语音识别与 TTS

`SpeechService` 优先尝试 Huawei ML Kit ASR，不可用时回退 Android 系统 `RecognitionService`。语音和手动文字进入相同解析器。开始录音前停止 TTS，避免 App 自己的声音被再次识别。

Huawei ASR 依赖 appId、API key、签名 SHA-256、HMS Core 和网络配置。非华为手机能否识别取决于系统识别服务或 HMS 能力，不能只靠 Flutter 代码保证所有品牌一致。

## 11. 家属同步与 Supabase

### 11.1 权限边界

家属使用邀请码查看提醒状态、查看授权记忆、代老人新增普通提醒和记忆，并查看、添加、修改或暂停每日用药提醒。家属不能远程删除记录、远程控制手机或进行医疗决策。

### 11.2 同步顺序

老人端启动或恢复时先 `syncLocalData`，再 `pullRemoteData`。用药记录根据 `updatedAt` 判断新旧；家属在云端的新修改不会被老人端日期更旧的数据覆盖。拉回变化后，老人端取消旧用药排程并重新注册新时间。

### 11.3 Supabase 数据

主要云表：`elder_accounts`、`shared_reminders`、`shared_memories`、`shared_medications`、`edge_ai_rate_limits`。

主要 RPC：`create_elder_account`、`sync_reminder`、`sync_memory`、`sync_medication`、`family_snapshot`、`family_add_reminder`、`family_add_memory`、`family_save_medication`。

用药迁移文件为 `supabase/migrations/20260819_medication_reminders.sql`。用户已于 2026-08-19 确认 SQL 执行成功，仍需真机确认 RPC 返回和双端同步效果。

Supabase 不需要连接 GitHub 才能运行。GitHub 连接仅在以后需要自动部署 migration/Edge Function 时有帮助。

### 11.4 安全限制

publishable key 可以存在客户端，但安全依赖 RLS 和受控 RPC。邀请码目前等同于家属访问凭证，不应公开。正式大规模使用前应考虑 Supabase Auth、账号绑定、邀请码吊销和审计日志。当前方案适合比赛 MVP 和小规模受控测试，不等同于成熟医疗数据平台。

## 12. 构建 flavor 与发布

| flavor | applicationId | AI | 用途 |
| --- | --- | --- | --- |
| `standard` | `com.zhiyibanlao.zhiyi_app` | Proxy | 保留代理方案 |
| `edgeTest` | `com.zhiyibanlao.zhiyi_app` | Supabase Edge | Edge 调试 |
| `production` | `com.zhiyibanlao.zhiyi_app` | Supabase Edge | 当前正式版 |
| `directTest` | `com.zhiyibanlao.zhiyi_app.directtest` | GLM 直连 | 临时测试，可与正式版并存 |

正式 production Release 使用 `android/key.properties` 和 `android/app/zhiyi-release.keystore`。这些材料不能提交公开仓库。丢失永久 keystore 后无法无损升级已发布 App。

2026-08-19 的正式 APK 位于 `build/app/outputs/flutter-apk/app-production-release.apk`，已使用原签名覆盖安装成功。

## 13. 环境和常用命令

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
flutter analyze --no-pub
flutter test --no-pub
```

正式构建可运行 `cmd /c build_production_release.cmd`。安装时使用：

```powershell
$adb = "$work\android-sdk\platform-tools\adb.exe"
& $adb devices
& $adb install -r "C:\Users\20437\Downloads\zhiyi_app\build\app\outputs\flutter-apk\app-production-release.apk"
```

若出现 `INSTALL_FAILED_UPDATE_INCOMPATIBLE`，说明签名不同。不要立刻卸载，因为卸载会清空 SQLite；应构建使用同一 keystore 的 APK。

## 14. Git 与 GitHub 当前状态

远端为 `https://github.com/Anmuciey/zhiyi_app.git`，当前分支 `feature/medication-v1`，本地提交 `b4ee040 feat: add daily medication reminders`。

分支比远端领先 2 个提交。2026-08-19 检查时开发机连接 GitHub 443 失败，因此没有推送。网络恢复后：

```powershell
cd C:\Users\20437\Downloads\zhiyi_app
git push -u origin feature/medication-v1
```

推送后先检查变更，再决定是否合并到 `main`。不要在未完成真机闭环前直接把功能分支当作最终稳定版。

## 15. 测试状态

### 已完成

- `flutter analyze --no-pub`：No issues found。
- `flutter test --no-pub`：52 tests passed。
- Kotlin `compileStandardDebugKotlin`：BUILD SUCCESSFUL。
- standard Debug 和 production Release APK 构建成功。
- production Release 真机覆盖安装成功。
- 用药测试覆盖每日时间、药名、缺失时间、一次性吃药提醒不被错误转成每日提醒、完整用药语句进入 Edge AI、AI `create_medication` 解码、模型不能猜测缺失时间，以及旧 Edge 返回普通提醒时的兼容纠正。
- 本地解析、提示词和 AI 解码均防止把“我要在……、我准备在……、我打算在……”误存成“我要在某处”的生活记忆。

### 仍需真机完成

1. 老人端创建两分钟后的用药时间。
2. 退出 App、锁屏，到点确认通知和自动朗读。
3. 语音说“每天晚上八点提醒我吃降压药”，确认药名与时间。
4. 家属输入邀请码，查看用药记录。
5. 家属修改药名、时间或暂停。
6. 老人端恢复，确认自动拉取且通知重新排程。
7. 测试断网时本地提醒仍可工作。
8. 增加非华为手机测试。

## 16. 已知限制

- 用药目前只支持每天固定时间，不支持星期、疗程或复杂重复规则。
- 同一药品多个时间需要多条记录。
- 服药完成确认/漏服追踪尚未实现。
- 家属功能仍在同一个 App 内。
- 云同步没有完整离线队列、推送唤醒和冲突提示。
- 家属修改不会实时唤醒老人 App；老人端启动或恢复后拉取。
- 手机重启后不打开 App 的排程恢复尚未证明。
- 非华为语音取决于系统 RecognitionService/HMS 环境。
- `flutter_tts` 和 `speech_to_text` 有未来 Built-in Kotlin 兼容警告，当前不影响构建。
- GitHub 当前网络不可达，新提交只在本地分支。
- Supabase Edge Function 已部署；以后修改 `supabase/functions/zhiyi-intent/index.ts` 后仍需重新执行 `supabase functions deploy zhiyi-intent --project-ref slxljespmjjnyttnrzli`，GitHub 不会自动部署该函数。

## 17. 下一步优先级

### P0：完成用药闭环

先完成第 15 节的锁屏朗读和家属双端同步测试。记录手机型号、Android 版本、APK flavor、具体语句、时间以及通知/朗读/页面结果。

### P1：补齐服药确认

若比赛需求包含“家属查看是否服药”，应实现通知 Action“已服用”、写入 `medication_checkins`、同步到 Supabase，并让家属查看明确的确认状态。未确认只能显示“尚未收到完成确认”，不能说老人一定没吃药。

### P2：提高可靠性

增加手机重启恢复、云端推送或可靠轮询、同步失败重试、冲突提示，以及华为/非华为真机矩阵。

### P3：正式发布

推送并合并 GitHub 分支、递增版本号、完善隐私与权限材料、准备 AppGallery 资料，并离线备份 release keystore。

## 18. 给下一位 AI 的首条指令

```text
先完整阅读 C:\Users\20437\Downloads\zhiyi_app\AI_HANDOFF_COMPLETE_2026-08-19.md
和当前源码。不要重构老人端，不要运行 flutter create .，不要删除现有 AI flavor、
Huawei ASR、Android 原生朗读或 Supabase 家属同步结构。

当前分支 feature/medication-v1；用药功能提交为 b4ee040，实际 HEAD 以 git log 为准。
用药功能和 Supabase migration 已实现，用户确认 SQL 已执行成功。
第一任务是完成老人端锁屏每日用药通知+朗读，以及家属修改后老人端自动拉取的真机闭环。
所有修改后运行 flutter analyze --no-pub、flutter test --no-pub 和相应 Android 构建。
没有真机证据时必须明确写“尚未真机验证”。
```

## 19. 最终结论

项目当前处于“普通提醒和生活记忆核心闭环稳定、AI 与家属同步已接入、每日用药提醒代码和云端迁移已完成、production APK 已安装，等待用药与家属双端最终真机验收”的阶段。

下一步不是重新设计 App，也不是先增加更多功能，而是先证明用药提醒在真实锁屏场景能持续通知和朗读，并证明家属修改能正确同步、覆盖本地旧数据和重新安排通知。
