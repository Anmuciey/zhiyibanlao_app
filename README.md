# 当前真实状态以 AI_HANDOFF_COMPLETE_2026-08-10.md 为准；本文件包含早期产品说明。

# 智忆伴老 Zhiyi App

面向轻度记忆能力下降、视力下降或不熟悉复杂手机操作老人的本地优先生活记忆助手。

> 记不住没关系，我陪您一步一步来。

## 当前实现

- 适老化首页与四栏导航：首页 / 提醒 / 记忆 / 我的
- SQLite 本地持久化
- 今日提醒列表
- 创建提醒业务服务与幂等键
- 完成、延期、取消的业务基础能力
- 本地系统通知调度服务
- 语音识别与文字转语音接口
- 本地中文意图解析器
- RemoteIntentParser + HTTPS AI Proxy（未配置或异常时自动回退本地解析）
- 物品位置保存 / 查询 / 删除
- 生活用药记录页面骨架与医疗安全拒绝
- 数据清除与通知权限入口
- 基础解析器测试

## 重要产品边界

- AI 只负责理解和表达，不直接决定业务操作是否成功。
- 创建提醒必须先写数据库，再真实注册手机系统通知；通知注册失败时不得回复“已设置”。
- 用药功能仅记录已经确定的安排，不提供剂量、补服、停药、换药等医疗判断。
- 没有“完成确认”只能说“没有找到完成确认”，不能推断用户一定没有服药。

## 在装有 Flutter 的电脑上启动

当前交付目录故意不包含 Flutter 自动生成的平台样板文件，避免锁死 Flutter/Gradle 版本。

```bash
cd zhiyi_app
flutter create --platforms=android,ios .
flutter pub get
flutter test
flutter run --flavor standard
```

如果 `flutter create .` 覆盖了 `lib/main.dart` 或 `pubspec.yaml`，请先备份本目录，或使用：

```bash
flutter create --platforms=android,ios --project-name zhiyi_app bootstrap
```

然后把本项目的 `lib/`、`test/`、`pubspec.yaml`、`analysis_options.yaml` 覆盖到 `bootstrap/`。

## Android 必做配置

根据你使用的 `flutter_local_notifications` 和 Android SDK 版本，Codex 需要在生成的平台工程中完成：

1. Android 13+ 通知权限配置与运行时请求。
2. exact alarm 能力检测；如果设备不允许精确闹钟，必须给用户明确提示并采用系统允许的降级策略。
3. 通知点击与“已完成 / 10分钟后提醒”Action 的后台回调接线。
4. 设备重启后的提醒恢复 Receiver/机制。
5. 麦克风权限与 iOS `Info.plist` 语音权限说明。

## 下一步给 Codex 的任务

1. 安装/确认 Flutter stable 和 Android toolchain。
2. `flutter create` 生成平台目录。
3. `flutter pub get && flutter analyze && flutter test`。
4. 修复所有 API 版本差异。
5. Android 真机验证：创建 2 分钟后的提醒 → 锁屏/退出 App → 到点收到通知。
6. 接通通知 Action：已完成、10 分钟后提醒。
7. 再接 AI Proxy，不要先做 AI。

## AI Proxy 配置

当前 App 已按 `App -> HTTPS AI Proxy -> LLM` 接好意图理解链路。模型只返回
结构化意图，保存数据库和注册通知仍由 App 在用户确认后执行。

代理服务位于 `ai_proxy/`，具体配置见 `ai_proxy/README.md`。部署好 HTTPS
服务后通过编译参数启用：

```powershell
flutter run -d 3JV0224522003760 --flavor standard `
  --dart-define=AI_PROXY_URL=https://你的域名/v1/intent `
  --dart-define=AI_PROXY_CLIENT_TOKEN=你的代理访问令牌
```

正式版的模型服务 API Key 只能配置在 AI Proxy 服务端，不能放入 APK。

正式/代理版与内置一次性 Key 的直连测试版已经用不同 flavor、包名、应用名和构建脚本完全分开。直连测试版仅用于临时测试，具体见 [DIRECT_AI_TEST_README.md](DIRECT_AI_TEST_README.md)。

## 当前已知限制

本交付环境没有 Flutter/Dart SDK，所以这里无法进行真实编译、模拟器或 APK 验证。源代码已按无代码生成器、分层可替换的方式组织，最后的平台 API 兼容需要在 Codex 所在的 Flutter 环境中完成。
# 当前真实状态以 AI_HANDOFF_COMPLETE_2026-08-10.md 为准；本文件包含早期产品说明。
