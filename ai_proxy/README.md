# 智忆伴老 AI Proxy

该服务把 Flutter App 的自然语言请求转发给兼容 Chat Completions
协议的模型服务，并把模型输出校验成固定意图 JSON。模型密钥只放在服务端。
当前模板已填入智谱 GLM-4.7-Flash 的接口地址和模型名。

## 配置

需要 Node.js 18 或更高版本。`ai_proxy/.env` 已经准备好，按所选模型
服务填写以下变量即可：

- `LLM_CHAT_COMPLETIONS_URL`：模型的 Chat Completions 完整地址
- `LLM_MODEL`：模型名称
- `LLM_API_KEY`：模型服务密钥，绝不能写入 Flutter 工程
- `AI_PROXY_CLIENT_TOKEN`：自定义的 App 访问令牌
- `USE_JSON_RESPONSE_FORMAT`：模型不支持 `json_object` 时设为 `false`

智谱 GLM-4.7-Flash 使用：

- 接口：`https://open.bigmodel.cn/api/paas/v4/chat/completions`
- 模型：`GLM-4-Flash-250414`
- 认证：`Authorization: Bearer <API Key>`

这些接口和参数以智谱官方文档为准；只需要在 `.env` 填 `LLM_API_KEY`。

PowerShell 本地启动：

```powershell
cd C:\Users\20437\Downloads\zhiyi_app\ai_proxy
.\start.ps1
```

也可以直接运行 `node server.mjs`。服务会自动读取同目录的 `.env` 文件。

检查服务：

```powershell
Invoke-RestMethod http://127.0.0.1:8787/health
```

生产环境必须部署为 HTTPS。Flutter 端只接受 HTTPS 地址：

```powershell
flutter run -d 3JV0224522003760 `
  --dart-define=AI_PROXY_URL=https://你的域名/v1/intent `
  --dart-define=AI_PROXY_CLIENT_TOKEN=与代理一致的令牌
```

如果没有配置 `AI_PROXY_URL`、服务不可用、返回超时或 JSON 不合法，App 会自动
回退到现有 `DemoIntentParser`，提醒和物品记忆不会因此失效。

## Android 真机本地联调

保持 `node server.mjs` 窗口运行，在项目根目录打开另一个终端并执行：

```powershell
.\run_android_with_local_ai.cmd
```

该脚本通过 `adb reverse` 把手机的 `127.0.0.1:8787` 转发到电脑代理，并只在
Debug 构建中显式允许本地 HTTP。Release 构建仍要求 HTTPS。
