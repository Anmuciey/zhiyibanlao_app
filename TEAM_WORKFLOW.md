# 智忆伴老团队协作规则

适用项目：`zhiyi_app`  
适用团队：三名 Android/Flutter 初学者  
原则：一个代码入口、一个发布负责人、所有改动可回退。

## 1. 三人的实际分工

### 技术负责人（唯一合并人）

- 维护 `main` 分支和真实工程。
- 接收其他成员的问题单，使用 AI 实现代码修改。
- 运行 `flutter analyze`、`flutter test`、构建 APK/AAB。
- 合并分支、创建版本标签、保管 keystore。
- 不把 `key.properties`、keystore、GLM key、Huawei 配置提交到 Git。

### 产品/测试负责人

- 设计老人日常场景和比赛演示流程。
- 在真机上测试文字、语音、提醒、锁屏、朗读和家属功能。
- 用问题模板记录输入、期望、实际结果、设备和截图。
- 不直接修改 Gradle、Huawei 配置、通知接收器和数据库结构。

### 云端/材料负责人

- 管理 Supabase 表、RPC、Edge Function 和限流。
- 检查 AI 云端配置，不接触或传播正式签名密码。
- 准备项目介绍、隐私说明、截图、AppGallery 材料。
- 需要修改 Flutter 代码时，提交问题单，由技术负责人合并。

三个人都可以提出代码建议，但同一时间只允许技术负责人合并到 `main`。

## 2. 分支和提交规则

```text
main                 永远保持可运行、可构建
task/<简短任务名>     一次只处理一个任务
```

工作流程：

1. 测试或产品成员创建问题单。
2. 技术负责人从 `main` 创建 `task/...` 分支。
3. 一次只修改一个目标，不顺手重构其他模块。
4. 运行 `flutter analyze --no-pub` 和 `flutter test --no-pub`。
5. 测试负责人安装 APK 验收。
6. 验收通过后合并回 `main`。
7. 发布版本创建标签，例如 `v1.0.0`。

如果团队暂时不会使用分支，可以由技术负责人直接在 `main` 修改，但其他成员不要同时复制项目改代码。

## 3. 问题单模板

```text
标题：[BUG]/[功能] 简短描述

设备：手机型号和 Android 版本
APK：standard / edgeTest / production / directTest
输入：用户说了什么或点击了什么
期望：应该发生什么
实际：实际发生了什么
复现步骤：1、2、3
截图/日志：附件或关键日志
验收标准：修复后如何判定通过
负责人：
```

没有复现步骤、设备和期望结果的问题，先补充信息，不直接修改核心代码。

## 4. 每个任务的完成定义

- 代码改动范围与问题单一致。
- `flutter analyze --no-pub` 通过。
- `flutter test --no-pub` 通过。
- 涉及提醒/语音/通知时完成真机测试。
- 文档说明实际验证了什么，没有把未验证内容写成已完成。
- 不新增公开密钥、不提交用户数据。

## 5. 安全禁区

- 不运行 `flutter create .`。
- 不删除 `android/gradle/`、Manifest、Huawei 配置模板或 `lib/core`。
- 不提交 `android/key.properties`、`*.keystore`、`.glm_direct_test.env`、Proxy `.env`、Supabase secret。
- 不把 `agconnect-services.json` 提交到远程仓库；由技术负责人通过安全方式放入本地工程。
- 不把正式 APK/AAB、用户语音和数据库文件提交到 Git。
- 不把 Debug/直连测试 APK 当作正式发布包。

## 6. 当前任务顺序

1. 正式 APK 安装和提醒/朗读真机验收。
2. 家属邀请码、查看和受控新增回归。
3. 多品牌 Android 测试。
4. 隐私政策、截图和 AppGallery 材料。
5. 只在真实问题被记录后继续改进 UI 或解析器。

