# 智忆伴老 Supabase Edge AI

这套实现是现有两条 AI 通道之外的第三条独立通道：

| 构建方式 | AI 路径 | GLM Key 所在位置 |
| --- | --- | --- |
| standard | App -> HTTPS AI Proxy -> GLM | Proxy 服务器 |
| directTest | App -> GLM | 测试 APK 内，可被提取 |
| edgeTest | App -> Supabase Edge Function -> GLM | Supabase Function Secrets |

Edge 版不会删除或替换另外两条代码路径。`edgeTest` 使用正式包名以沿用当前已经验证过的 Huawei ASR 配置，因此它与 standard 不能同时安装；安装其中一个会覆盖另一个。directTest 使用独立包名，可以与它们并存。

## 当前部署状态（2026-08-10）

- Supabase 项目 `slxljespmjjnyttnrzli` 已执行限流 SQL 迁移。
- `GLM_API_KEY` 已保存到 Function Secrets，未写入 Flutter APK。
- `zhiyi-intent` 已部署，平台 legacy JWT 校验已关闭；函数内部仍校验 publishable key。
- 真实调用已返回 HTTP 200，并确认每分钟、每日剩余额度响应头正常。
- “公交卡我顺手搁蓝色外套兜里了”能正确解析为物品“公交卡”和位置“蓝色外套兜里”。
- “明天记得告诉我睡觉”会要求补充时间，不会擅自创建提醒。

## 文件

- `supabase/functions/zhiyi-intent/index.ts`：Edge Function。
- `supabase/migrations/20260810_edge_ai_rate_limits.sql`：每设备限流表和原子计数函数。
- `lib/core/ai/supabase_edge_intent_parser.dart`：Flutter 调用端。
- `build_supabase_edge_test.cmd`：独立 APK 构建脚本。

## 默认安全限制

- 每台设备每分钟最多 5 次 AI 请求。
- 每台设备每天最多 50 次 AI 请求。
- 单次输入最多 300 个 Unicode 字符。
- Edge Function 不记录用户原文、Supabase Key 或 GLM Key。
- 设备随机 ID 经过 SHA-256 后才写入数据库。
- GLM 失败时 Flutter 回退本地解析，不影响 SQLite、提醒和通知。

设备 ID 可以被技术人员伪造，因此此限流用于降低普通滥用风险，不等同于强身份认证。公开用户规模扩大后，应增加 Supabase Auth 或服务端签发的设备令牌。

## 部署顺序

### 1. 建表和限流函数

在 Supabase Dashboard 的 SQL Editor 中打开并执行：

`supabase/migrations/20260810_edge_ai_rate_limits.sql`

执行成功后会创建：

- `public.edge_ai_rate_limits`
- `public.consume_edge_ai_quota(...)`

表已启用 RLS，anon/authenticated 无权读取；只有 Edge Function 使用的 service role 可以调用计数函数。

### 2. 配置 Function Secrets

在 Supabase Dashboard 的 Edge Functions -> Secrets 中增加：

```text
GLM_API_KEY=填写智谱 API Key
GLM_MODEL=GLM-4-Flash-250414
GLM_CHAT_COMPLETIONS_URL=https://open.bigmodel.cn/api/paas/v4/chat/completions
EDGE_AI_DAILY_LIMIT=50
EDGE_AI_MINUTE_LIMIT=5
ZHIYI_CLIENT_PUBLISHABLE_KEY=填写 App 当前使用的 sb_publishable_ 公钥
```

`ZHIYI_CLIENT_PUBLISHABLE_KEY` 是客户端本来就会携带的公钥，不是秘密；不要把 `GLM_API_KEY` 写入 Dart、CMD、SQL、Git 或截图。

### 3. 部署函数

使用 Supabase CLI：

```powershell
cd C:\Users\20437\Downloads\zhiyi_app
supabase login
supabase link --project-ref slxljespmjjnyttnrzli
supabase db push
supabase functions deploy zhiyi-intent --no-verify-jwt
```

`verify_jwt=false` 并不表示完全公开：函数会自行校验 Supabase publishable key，再执行数据库限流。GLM Key 始终只存在于 Function Secrets。

### 4. 构建 Edge 测试 APK

清理后的第一次构建先运行：

```powershell
flutter pub get
flutter analyze
flutter test
cmd /c build_supabase_edge_test.cmd
```

产物：

`build/app/outputs/flutter-apk/zhiyi-supabase-edge-test.apk`

安装：

```powershell
$work = "C:\Users\20437\Documents\Codex\2026-07-29\readme-md-project-status-md-codex\work"
$adb = "$work\android-sdk\platform-tools\adb.exe"
& $adb install -r "C:\Users\20437\Downloads\zhiyi_app\build\app\outputs\flutter-apk\zhiyi-supabase-edge-test.apk"
```

## 验收

1. “两分钟后提醒我喝水”应由本地规则直接完成，不消耗 Edge 次数。
2. 输入本地规则无法识别的自然口语，页面应显示“Edge AI 已理解”。
3. “明天记得告诉我睡觉”必须追问时间，不能猜明天当前时刻。
4. “公交卡我顺手搁蓝色外套兜里了”应保存物品“公交卡”。
5. 连续请求超过每分钟 5 次时应提示达到限制，并安全回退。
6. 退出 App、锁屏后提醒通知和 TTS 与其他版本保持一致。
