# 私有 Git 仓库建立说明

## Git 仓库有什么用

- 保存每次代码修改和版本历史。
- 三个人可以知道谁改了什么。
- 出错时可以回退到上一个可运行版本。
- 用分支隔离新功能，避免互相覆盖。
- 用标签标记 `v1.0.0` 等正式版本。
- 私有仓库只对团队成员可见，适合保存源码和协作文档。

私有仓库不是密钥保险箱。签名密码、GLM key、Supabase secret、用户数据仍然不能提交。

## 推荐方案

使用 GitHub Private Repository 或 GitLab Private Project。仓库创建后，只邀请两名队友，不要设为 Public。

## 技术负责人第一次操作

在实际工程目录执行：

```powershell
cd C:\Users\20437\Downloads\zhiyi_app
git init
git add .
git status
git commit -m "chore: establish v1.0.0 baseline"
git branch -M main
```

确认 `git status` 中没有出现以下文件后再提交：

```text
android/key.properties
android/app/zhiyi-release.keystore
android/app/agconnect-services.json
.glm_direct_test.env
ai_proxy/.env
supabase/functions/.env
*.apk
*.aab
```

在 GitHub/GitLab 创建空的私有仓库后，再执行平台提供的远程地址命令，例如：

```powershell
git remote add origin <你们的私有仓库地址>
git push -u origin main
```

不要把仓库地址中的访问令牌写进脚本。使用 GitHub Desktop、Git Credential Manager 或 SSH key 保存登录授权。

## 队友第一次加入

```powershell
git clone <你们的私有仓库地址>
cd zhiyi_app
```

队友不能从 Git 获取密钥配置。技术负责人需要通过安全方式为需要构建的人配置：

```text
android/key.properties
android/app/zhiyi-release.keystore
android/app/agconnect-services.json
```

之后执行：

```powershell
flutter pub get
flutter analyze --no-pub
flutter test --no-pub
```

## 日常提交

```powershell
git pull --rebase origin main
git checkout -b task/fix-reminder-wording
# 修改和测试
git add <明确的文件>
git commit -m "fix: improve reminder wording"
git push -u origin task/fix-reminder-wording
```

技术负责人检查测试结果后合并。每次合并前不要把无关的格式化、缓存目录或个人设置一起提交。

## 正式版本

```powershell
git checkout main
git pull --rebase origin main
git tag -a v1.0.0 -m "formal Android release"
git push origin v1.0.0
```

正式发布前保存 APK/AAB 的 SHA-256 到发布记录，但不要把签名私钥提交到仓库。

