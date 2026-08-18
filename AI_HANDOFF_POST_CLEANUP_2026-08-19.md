# 智忆伴老 AI 交接文档（磁盘清理后最终状态）

> 文档日期：2026-08-19  
> 当前版本：`1.0.1+2`  
> 当前分支：`feature/medication-v1`  
> 当前 HEAD：`ceb3f79 fix: guard plan intent time normalization`  
> 真实工程：`C:\Users\20437\Downloads\zhiyi_app`  
> 当前权威交接文件：本文档  
> 交接原则：先读本文档，再读源码和 Git 状态；旧交接文档只用于追溯历史。

## 1. 接手后的第一结论

“智忆伴老”是 Flutter Android 本地优先的适老生活助手，目前老人端和简化家属端位于同一个 APK。它不是纯聊天机器人，也不依赖电脑持续开机。

核心链路：

```text
语音或手动文字
    ↓
本地规则解析（常见表达）
    ↓ 必要时
Supabase Edge Function → GLM AI（复杂表达与用药意图）
    ↓
Flutter 二次校验意图、内容和时间
    ↓
SQLite 写入真实业务数据
    ↓
Android 通知 + AlarmManager + 原生 TTS 朗读
    ↓
可选同步到 Supabase，供家属查看和维护
```

截至本文档生成时：

- 普通提醒、生活记忆、语音输入、页面 TTS、锁屏通知和通知自动朗读已实现。
- 每日用药提醒已实现，老人可通过首页“和我说”语音/文字添加，也可在用药页手动维护。
- 家属可通过邀请码查看提醒、完成状态、授权记忆及每日用药，并可新增或修改允许的内容。
- production 正式版使用 Supabase Edge AI，不需要电脑开机。
- `zhiyi-intent` Edge Function 已部署到 Supabase 项目 `slxljespmjjnyttnrzli`。
- 用药同步 migration 已由用户确认执行成功。
- 最近一次完整验证为 `flutter analyze --no-pub` 无问题、`flutter test --no-pub` 共 52 项通过。
- production Release APK 已使用正式签名覆盖安装到真机。
- 磁盘清理后 `build/` 已删除，因此当前源码目录里没有可直接安装的构建产物；最终 APK 已单独保存。

## 2. 磁盘清理结果与目录真相

### 2.1 清理结果

用户清理前观察到 C 盘约 147 GB 可用。清理完成后实测：

```text
C 盘总容量：469.24 GB
C 盘可用空间：166.85 GB
本次约释放：19.8 GB
```

已删除的内容全部是可重新生成或重复的开发产物：

- 当前工程 `C:\Users\20437\Downloads\zhiyi_app\build`，约 3.67 GB。
- Codex 旧副本中的 `build` 与 `.dart_tool`，约 8.18 GB。
- `work\gradle-home` 和 `work\gradle-user-home` 中的旧 caches、daemon、native、临时目录。
- 未使用的全局 Gradle `9.4.1` 缓存。
- 第二份重复的工作区 Gradle 9.1 wrapper；仍保留一份离线 wrapper。

没有删除：

- 当前源码、`.git`、`pubspec.lock` 和当前 `.dart_tool`。
- `android/key.properties` 与 `android/app/zhiyi-release.keystore`。
- Huawei ASR 配置、Supabase 源码和 migration。
- Flutter SDK、Android SDK、Platform Tools。
- 当前 Gradle 9.1 全局缓存、Pub 缓存和 NPM 缓存。
- 最新 production APK。

### 2.2 清理后的重要路径

| 用途 | 路径 | 状态 |
| --- | --- | --- |
| 唯一真实工程 | `C:\Users\20437\Downloads\zhiyi_app` | 必须在这里开发 |
| 最终正式 APK | `C:\Users\20437\Downloads\智忆伴老正式版_2026-08-19\zhiyi-production-release.apk` | 已保留并校验 |
| Flutter SDK | `C:\Users\20437\Documents\Codex\2026-07-29\readme-md-project-status-md-codex\work\flutter` | 保留 |
| Android SDK | `...\work\android-sdk` | 保留 |
| Pub 缓存 | `...\work\pub-cache` | 保留 |
| NPM/Supabase CLI 缓存 | `...\work\npm-cache` | 保留 |
| 当前 Gradle 用户目录 | `C:\Users\20437\.gradle` | 保留，当前使用 9.1 |
| Codex 旧项目副本 | `...\readme-md-project-status-md-codex\zhiyi_app` | 只剩约 0.01 GB，禁止作为开发源 |

旧项目副本没有 Git，虽然其主源码曾与当前工程一致，但为避免误删独有小文件而保留。下一位 AI 不得在该副本中开发、构建或提交。

### 2.3 发布产物注意事项

最终 APK：

```text
C:\Users\20437\Downloads\智忆伴老正式版_2026-08-19\zhiyi-production-release.apk
SHA-256: 9262D4C64F713990D18C7E6BC096EBB8484D31DE43BD2C51F2D1C2B1E7BD94CA
大小：约 57.1 MB
```

清理时没有保留旧 AAB，因为它早于最后一次客户端时间保护修复，不能当作最终商店包。准备 AppGallery 时必须从当前 HEAD 重新构建 production Release AAB。

## 3. 不得破坏的约束

1. 不重构老人端现有四栏结构：主页、提醒、记忆、我的。
2. 不运行 `flutter create .`；Android 工程已包含 Huawei ASR、签名、Flavor、AlarmManager 和原生朗读逻辑。
3. 不整体替换或删除 `android/`、`lib/core/`、Manifest、Gradle wrapper 或 Huawei 配置。
4. AI 只负责语言理解，不直接写数据库、不注册通知，也不能提前声称“已设置成功”。
5. 只有 SQLite 写入与通知注册成功后才能向用户确认成功。
6. 不给出药量、停药、换药、补服等医疗判断。
7. 不公开 GLM Key、Supabase service-role、签名密码、邀请码或服务器凭据。
8. 修改 Dart 后至少执行 `flutter analyze --no-pub` 与 `flutter test --no-pub`。
9. 涉及 ASR、锁屏通知、后台朗读、划掉 App、手机重启或双端同步时，必须真机验收。
10. 不要为了节省空间删除当前 Flutter、Android SDK、正式签名或全局 Gradle 9.1 环境。

## 4. 产品页面与功能

```text
智忆伴老 App
├─ 老人端
│  ├─ 首页：问候、今日概览、“和我说”
│  ├─ 提醒：待办、完成、延期、取消、完成归档折叠
│  ├─ 记忆：物品位置、删除、朗读
│  └─ 我的
│     ├─ 称呼与权限
│     ├─ 每日用药提醒
│     ├─ 家属查看/邀请码
│     ├─ 隐私说明
│     └─ 清除数据
└─ 家属查看页面
   ├─ 输入邀请码
   ├─ 查看提醒及完成状态
   ├─ 查看老人授权的生活记忆
   ├─ 新增普通提醒或记忆
   └─ 查看、新增、修改或暂停每日用药提醒
```

家属功能仍在同一 APK 内。以后若拆成独立家属 App，应复用现有 Supabase 表和 RPC，不应重构老人端核心。

## 5. 启动与本地数据

入口为 `lib/main.dart`。启动流程：

1. 初始化 Flutter Binding。
2. 初始化 `DatabaseService`。
3. 初始化 `NotificationService`。
4. 恢复未完成普通提醒和已启用每日用药提醒。
5. 启动主界面。
6. 后台尽力同步本地数据并拉取家属端变化。

SQLite 当前 schema 版本为 2：

| 表 | 用途 |
| --- | --- |
| `reminders` | 一次性提醒及状态 |
| `object_memories` | 物品名称和位置 |
| `medication_records` | 每日用药计划 |
| `medication_checkins` | 预留服药确认，业务尚未完成 |

SQLite 是老人端主数据源。Supabase 不可用时，本地常见提醒和通知仍应工作。

## 6. AI 与自然语言理解

### 6.1 解析顺序

`DemoIntentParser` 先处理确定性高频表达。未知表达、普通提醒缺字段和每日用药意图按 flavor 进入相应 AI 通道。

主要结构化意图：

- `createReminder`
- `createMedication`
- `queryToday`
- `saveObject`
- `queryObject`
- `clearAllData`
- `medicalRisk`
- `unknown`

`ai_intent_decoder.dart` 必须二次校验模型结果：

- 没有具体时间时不能由模型猜时间。
- 只说钟点、没有日期且今天已过时，按下一次该钟点处理。
- “我要在……、我准备在……、我打算在……”不能把“我要”保存成物品名称。
- 有具体时间的第一人称计划可生成普通提醒；没有具体时间时不自动保存生活记忆。
- 旧 Edge 返回的明确每日用药普通提醒可兼容升级为 `createMedication`。

用户已明确同意将用药语句中的药品名称和服药时间发送到 Supabase Edge Function 与 GLM 做意图理解。网络失败或限流时仍回退到本地规则。

### 6.2 Flavor

| Flavor | AI 路径 | 说明 |
| --- | --- | --- |
| `standard` | App → HTTPS Proxy → GLM | 保留方案 |
| `directTest` | App → GLM | Key 进入 APK，仅测试 |
| `edgeTest` | App → Supabase Edge → GLM | 云函数测试 |
| `production` | App → Supabase Edge → GLM | 正式发行路径 |

`production` 和 `edgeTest` 会根据 flavor 自动启用 Edge AI，避免手工构建漏传 `SUPABASE_EDGE_AI_MODE` 后静默失去 AI。

### 6.3 Supabase Edge 当前线上状态

函数源码：`supabase/functions/zhiyi-intent/index.ts`  
函数名：`zhiyi-intent`  
项目 ref：`slxljespmjjnyttnrzli`

2026-08-19 已通过 Supabase CLI 部署。线上实测：

```text
每天晚上八点提醒我吃降压药
→ create_medication / 降压药 / 20:00

我要在下午三点去超市买菜
→ create_reminder / 去超市买菜
→ 若当天 15:00 已过，则安排到下一天 15:00
```

修改函数后必须重新部署；GitHub 不会自动部署：

```powershell
& "C:\Program Files\nodejs\npx.cmd" --yes supabase@latest functions deploy zhiyi-intent --project-ref slxljespmjjnyttnrzli
```

## 7. 普通提醒与朗读

`ReminderService` 的业务顺序：校验内容和时间 → SQLite 写入 → Flutter 通知注册 → Android 原生朗读任务注册。

支持：

- 相对时间和绝对时间提醒。
- 今日/未来列表。
- 完成、取消、10 分钟后再提醒。
- 完成记录归档折叠。
- App 启动后恢复未到期提醒。
- 锁屏通知和原生 TTS 自动朗读。

原生朗读由 `MainActivity.kt`、`ReminderSpeechReceiver.kt` 和 AlarmManager 完成，不依赖 Flutter 页面保持前台。

## 8. 每日用药提醒

产品只记录老人、家属或医护人员已经确认的药品名称与每日时间，不做医疗决策。

老人端入口：

1. 首页“和我说”：语音或文字，例如“每天晚上八点提醒我吃降压药”。
2. “我的 → 每日用药提醒”：手动添加、修改、暂停或启用。

用药页没有第二套语音按钮。所有语音统一经过首页 ASR、AI、本地校验、SQLite 和通知链路。

每日排程由 `NotificationService.scheduleDailyMedication()` 与 Android `scheduleDaily` 完成。到点示例朗读：

```text
王爷爷，小智提醒您：现在您应该按已确定的安排服用降压药了。
```

尚未完成：通知中的“已服用”Action、真实服药确认、漏服追踪和家属查看确认结果。

## 9. 语音识别

`SpeechService` 优先 Huawei ML Kit ASR，不可用时回退 Android `RecognitionService`。语音和文字使用同一意图解析流程。

Huawei ASR 依赖：

- 正确 appId/API 配置。
- Debug/Release SHA-256。
- HMS Core 与网络。
- `agconnect-services.json`。

非华为手机依赖系统 RecognitionService 或 HMS 能力，尚未完成跨品牌真机矩阵。

## 10. 家属同步

主要云表：

- `elder_accounts`
- `shared_reminders`
- `shared_memories`
- `shared_medications`
- `edge_ai_rate_limits`

主要 RPC：

- `create_elder_account`
- `sync_reminder`
- `sync_memory`
- `sync_medication`
- `family_snapshot`
- `family_add_reminder`
- `family_add_memory`
- `family_save_medication`

用药 migration：`supabase/migrations/20260819_medication_reminders.sql`，用户已确认执行成功。

老人端启动或恢复时先上传本地变化，再拉取云端变化。家属修改用药后，老人端恢复时应比较 `updatedAt`，保存较新记录并重新注册通知。该双端链路仍需真机验收。

邀请码当前相当于访问凭证，不应公开。比赛 MVP 可使用，正式大规模运营前应增加 Supabase Auth、邀请码吊销、账号绑定和审计日志。

## 11. 构建、签名和安装

### 11.1 环境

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

由于清理删除了 `build/`，下一次构建属于正常的完整重建，会比增量构建慢。

### 11.2 production APK

```powershell
cmd /c build_production_release.cmd
```

或只构建 APK：

```powershell
flutter build apk --release --flavor production --no-pub `
  --dart-define=SUPABASE_EDGE_AI_MODE=true `
  --dart-define=SUPABASE_EDGE_AI_FUNCTION=zhiyi-intent
```

### 11.3 production AAB

准备应用商店时必须从当前源码重新构建：

```powershell
flutter build appbundle --release --flavor production --no-pub `
  --dart-define=SUPABASE_EDGE_AI_MODE=true `
  --dart-define=SUPABASE_EDGE_AI_FUNCTION=zhiyi-intent
```

### 11.4 安装

若只想安装已经保存的正式 APK：

```powershell
$adb = "$work\android-sdk\platform-tools\adb.exe"
& $adb install -r "C:\Users\20437\Downloads\智忆伴老正式版_2026-08-19\zhiyi-production-release.apk"
```

若出现 `INSTALL_FAILED_UPDATE_INCOMPATIBLE`，是签名不同。不要直接卸载，因为卸载会清除手机 SQLite 数据；应先确认使用原 release keystore 构建。

正式签名文件：

- `android/key.properties`
- `android/app/zhiyi-release.keystore`

不得公开或丢失。丢失 keystore 后无法对已安装/已发布应用做同签名升级。

## 12. Git 状态

远端：`https://github.com/Anmuciey/zhiyi_app.git`  
分支：`feature/medication-v1`  
生成本文档前：本地领先远端 2 个提交  
最近提交：

```text
ceb3f79 fix: guard plan intent time normalization
73cc608 fix: restore AI and unify medication voice
1f6db19 docs: refresh architecture and AI handoff
```

2026-08-19 曾出现 GitHub 443 无法连接，因此最新提交可能仍未推送。网络恢复后先检查：

```powershell
git status -sb
git log --oneline -5
git push -u origin feature/medication-v1
```

不要未经真机验收直接合并到 `main`。

## 13. 已完成验证与未完成验收

已完成：

- `flutter analyze --no-pub`：No issues found。
- `flutter test --no-pub`：52 tests passed。
- production Release APK 构建成功并同签名覆盖安装。
- Supabase Edge Function 部署成功。
- 线上用药意图与“我要在……”计划句实测成功。
- “我要/我准备/我打算”不会再被存为物品名。
- AI 不得猜测缺失时间，过去钟点会规范为下一次出现时间。

仍需真机完成：

1. 用首页“和我说”创建两分钟后的用药提醒。
2. 退出 App、锁屏，到点确认通知和自动朗读。
3. 验证用药记录确实出现在用药页面。
4. 家属输入邀请码查看该记录。
5. 家属修改药名、时间或暂停。
6. 老人端恢复，确认自动拉取并重新排程。
7. 断网验证本地提醒仍工作。
8. 非华为手机验证 ASR、通知和朗读。
9. 手机重启后、不先打开 App 的提醒恢复验证。

## 14. 已知限制

- 用药只支持每天固定时间；同一药品多个时间需要多条记录。
- 尚无“已服用”确认和漏服追踪。
- 家属功能尚未拆成独立 APK。
- 家属修改不会实时推送唤醒老人端，只在启动或恢复时拉取。
- 云同步没有完整离线队列、推送唤醒和可视化冲突提示。
- 手机重启后的无启动恢复尚未证明。
- 非华为 ASR 兼容性没有完整验证。
- `flutter_tts`、`speech_to_text` 有未来 Built-in Kotlin 警告，当前构建不受影响。
- `build/` 已清理，下一次正式构建需要重新生成约数 GB 临时文件。

## 15. 下一阶段优先级

### P0：真机闭环

先完成“每日用药 → 退出 App → 锁屏 → 通知和朗读”以及“家属修改 → 老人端拉取 → 重新排程”两条闭环。

### P1：服药确认

若比赛要求家属查看是否服药，实现通知 Action“已服用”、`medication_checkins` 写入与同步。未确认只能显示“尚未收到完成确认”，不能断言老人没吃药。

### P2：可靠性

增加 BOOT_COMPLETED 恢复、同步失败重试、云端推送/可靠轮询、跨品牌测试和隐私日志。

### P3：发布

推送并合并 GitHub、递增版本号、从当前 HEAD 重建 AAB、备份 release keystore、准备 AppGallery 隐私与权限材料。

## 16. 给下一位 AI 的首条指令

```text
先完整阅读：
C:\Users\20437\Downloads\zhiyi_app\AI_HANDOFF_POST_CLEANUP_2026-08-19.md
然后读取当前源码、git status 和 git log。

只在 C:\Users\20437\Downloads\zhiyi_app 开发。
不要使用 Codex 工作目录中的旧 zhiyi_app 副本。
不要重构老人端，不要运行 flutter create .，不要删除 Android 原生通知朗读、
Huawei ASR、Supabase 家属同步、AI flavor 或正式签名配置。

当前 build 目录已为释放磁盘而删除；这不是源码缺失。
最新正式 APK 独立保存在 Downloads\智忆伴老正式版_2026-08-19。
修改后运行 flutter analyze --no-pub、flutter test --no-pub 和相应 Android 构建。
通知、锁屏、朗读、ASR 与双端同步没有真机证据时必须明确标注“尚未真机验证”。
```

## 17. 最终状态

项目当前处于：核心老人端、AI、Supabase 家属同步和每日用药代码已实现；Edge AI 已部署；正式 APK 已安装并独立保存；构建缓存已清理；下一步应集中完成用药锁屏朗读和家属双端同步真机闭环。

不要先扩展复杂业务，也不要再次大规模改 UI。先把现有闭环用真机证据做实，再决定服药确认、重启恢复和独立家属端。
