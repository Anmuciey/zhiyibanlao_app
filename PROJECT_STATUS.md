# 当前真实状态以 AI_HANDOFF_COMPLETE_2026-08-19.md 为准；本文件包含早期阶段记录。

# 项目状态

## 已做

- 独立 Flutter App 业务/UI 源码
- 首页 / 提醒 / 记忆 / 我的
- 适老化主题、大字号、大点击区域
- SQLite schema 与提醒、物品、用药记录数据层
- ReminderService：创建、完成、取消、延期
- NotificationService：本地调度、取消、启动时恢复
- SpeechService：STT/TTS 封装
- DemoIntentParser：本地意图解析与医疗风险分类
- RemoteIntentParser：HTTPS AI Proxy、严格 JSON 校验与本地自动降级
- `ai_proxy/`：兼容 Chat Completions 模型服务的安全代理
- Assistant：单问补全、确认后执行、查询今日事项、物品记忆
- 设置：通知权限、称呼、隐私、清除数据
- Parser 基础测试

## 尚未在本环境完成

本环境没有 Flutter/Dart SDK，因此以下项目必须由有 Flutter 环境的 Codex/开发机完成：

- `flutter analyze`
- `flutter test` 实际运行
- Android/iOS 平台工程生成
- APK 构建
- Android exact alarm 权限适配
- 通知 Action（已完成 / 10 分钟后）后台回调
- 开机重启 Receiver 真机验证
- 麦克风真机权限验证
- AI Proxy 的模型厂商账号、API Key 与生产 HTTPS 部署

因此本包属于“可继续编译落地的 MVP 源码”，不是已经签名的 APK。
