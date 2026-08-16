# 接手前请先阅读 AI_HANDOFF_COMPLETE_2026-08-10.md；本文是早期任务清单。

# 给 Codex 的下一步执行任务

你接手的是《智忆伴老》Flutter MVP。不要推倒现有结构。

## 第一优先级

1. 阅读 README.md 和现有 `lib/`。
2. 生成 Flutter Android/iOS 平台目录。
3. 运行 `flutter pub get`、`flutter analyze`、`flutter test`。
4. 修复所有编译和 lint 错误，但不要改变产品边界。
5. 在 Android 真机完成通知闭环。

## 通知闭环验收

必须证明：

- 设定 2 分钟后的提醒；
- App 退到后台；
- 锁屏；
- 到点出现通知；
- “已完成”动作真实更新 SQLite；
- “10分钟后提醒”动作真实改时间并重新调度；
- 取消后不再通知；
- App 再次启动仍能读到提醒状态。

在这些项目没有通过前，不要接入大模型。

## AI 接入原则

将 `DemoIntentParser` 替换成 `RemoteIntentParser`：

App -> HTTPS AI Proxy -> LLM

LLM 返回结构化 JSON；业务层仍使用现有 ReminderService / DatabaseService / NotificationService。
LLM 不得写 SQLite，不得调用系统通知，不得返回业务 success 作为最终成功依据。
