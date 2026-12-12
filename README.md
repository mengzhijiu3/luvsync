# LuvSync 情侣专属空间 💕（零基础全自动部署指南）

这是一个专门为你们两人定制的跨平台情侣互动 App：
- **一套代码同时支持**：你的鸿蒙手机（安装 Android APK）、Ta 的 iQOO 手机（Android APK），未来换 **iPhone (iOS)** 也能直接用同一套代码打包。
- **免费云端架构**：后端使用 **Cloudflare Workers + Durable Objects**（免费额度完全够两人日常高频使用，24 小时在线）；安装包使用 **GitHub Actions** 云端自动编译，你的 Windows 电脑不需要安装几十 GB 的 Android Studio。

---

## 已包含的全部功能

1. **桌面小组件传纸条 / 传照片**：在手机桌面添加「LuvSync 情侣传纸条」小组件，随时把想说的话或相册照片同步到对方主页和桌面组件。
2. **远程“想你了”自定义震动**：支持 **心跳震动💓 / 亲亲连震💋 / 抱抱长震🫂 / 紧急呼唤🆘**，点击后对方手机会按对应节奏震动并弹出悄悄话提示。
3. **双人同步涂鸦画板**：两人同时在一块画板上画画，支持选颜色、笔触粗细、撤销自己上一笔、清空画板，笔迹实时同步。
4. **心情同步 & 共同小窝养成**：同步今日心情与小字条；一起养一只叫「糯米团」的小猫，传纸条/震动/下棋都能赚取「心动值」，用来喂食和购买家具布置房间。
5. **同屏娱乐**：内置 **双人联机五子棋**（实时判胜负）和 **同屏听歌/看视频进度条同步**。
6. **申请查看对方手机状态（带隐私授权）**：点击「申请查看对方状态」后，对方手机会弹出明确授权窗口；只有对方点「同意（1小时）」，才能看到对方的**电量、充电状态、网络类型、活跃状态**，且对方可随时点击「撤回授权」。
7. **申请同步看对方屏幕（带隐私授权）**：点击「申请同步看对方屏幕」后，对方手机会弹出授权窗口并唤起系统录屏确认；同意后即可在主页或全屏界面实时同步观看对方手机屏幕画面（支持双指缩放），通知栏与 App 内均可随时一键停止共享。

---

## 零基础 3 步上线教程（全程免费）

### 第 1 步：把本文件夹上传到你的 GitHub 仓库

1. 打开浏览器访问 [https://github.com](https://github.com) 并注册/登录账号。
2. 点击右上角 **`+`** -> **`New repository`**，仓库名填 `luvsync`（建议选 **Private 私人仓库**，只属于你们俩），点击 **`Create repository`**。
3. 在新建的仓库页面中，点击 **`uploading an existing file`**（上传已有文件），把本目录里的所有文件和文件夹（注意包含 `.github` 隐藏文件夹、`.gitignore`、`app`、`backend`）拖进去提交即可。
   > 💡 如果 Windows 资源管理器看不到 `.github` 文件夹：在文件夹顶部菜单点 **查看 -> 显示 -> 隐藏的项目** 勾选即可看到。

---

### 第 2 步：免费部署 Cloudflare 后端（获得服务器地址）

后端只需要部署一次，后续不用再管。推荐用 GitHub Actions 一键部署（无需在自己电脑敲命令）：

1. 注册并登录 [https://dash.cloudflare.com](https://dash.cloudflare.com)（用邮箱免费注册即可）。
2. 点击右上角头像 -> **`My Profile（我的个人资料）`** -> 左侧 **`API Tokens（API 令牌）`** -> **`Create Token（创建令牌）`**。
3. 找到 **`Edit Cloudflare Workers`** 模板，点击 **`Use template`**，底部直接点 **`Continue to summary`** -> **`Create Token`**，复制生成的那一长串 Token。
4. 回到你的 GitHub `luvsync` 仓库页面：
   - 点击顶部的 **`Settings`** -> 左侧 **`Secrets and variables`** -> **`Actions`**。
   - 点击 **`New repository secret`**，Name 填 `CLOUDFLARE_API_TOKEN`，Secret 粘贴刚才复制的 Token，保存。
5. 点击仓库顶部的 **`Actions`** -> 左侧选择 **`Deploy Cloudflare Backend`** -> 点击右侧 **`Run workflow`** -> 绿色的 **`Run workflow`**。
6. 等大约 1 分钟变绿后点进去，在 `Deploy to Cloudflare Workers` 日志末尾会看到一行网址，例如：
   `https://luvsync-backend.你的名字.workers.dev`
   **把这个网址记下来，这就是你们的专属服务器地址！**

---

### 第 3 步：在 GitHub 下载自动打包好的安卓 APK

1. 在你上传代码时，GitHub 已经自动开始运行 **`Build Android APK`**（也可以去仓库 **`Actions`** -> **`Build Android APK`** 手动点一次 `Run workflow`）。
2. 等待大约 4～6 分钟，任务变成绿色对勾 ✅ 后点进去。
3. 拉到页面最底部的 **`Artifacts`**，点击 **`LuvSync-Android-APK`** 就会下载一个压缩包。
4. 解压压缩包，里面就是 **`app-release.apk`**，把安装包发到你的鸿蒙手机和 Ta 的 iQOO 手机上直接安装！

---

## 手机端使用与权限设置（重要）

1. **首次配对**：
   - 两人打开 App，在「后端服务器地址」填入第 2 步获得的 `https://...workers.dev` 地址，写上各自的昵称和设备备注。
   - **第一位**点「创建新情侣房间」，进入主页后把顶部显示的 **6 位房间号**发给另一半。
   - **第二位**填入同样的服务器地址和房间号，点「我有房间号：直接加入」即可连接成功。

2. **添加桌面小组件**：
   - 在手机桌面双指捏合（或长按空白处）-> **`小组件 / 原子组件`** -> 找到 **LuvSync 情侣传纸条** 拖到桌面。
   - 以后对方发纸条或照片时，App 收到消息就会自动刷新桌面小组件内容。

3. **鸿蒙 / iQOO 后台保活建议（防止收不到震动）**：
   - **iQOO (OriginOS)**：系统设置 -> 电池 -> 后台耗电管理 -> 找到 `LuvSync` 设为 **允许后台高耗电**；在多任务界面下拉 `LuvSync` 卡片加锁 🔒。
   - **鸿蒙**：设置 -> 应用和服务 -> 应用启动管理 -> 找到 `LuvSync` 关闭“自动管理”，打开 **允许自启动、允许后台活动**。

---

## 未来换 iPhone (iOS) 怎么办？

项目中的 `.github/workflows/build-apk.yml` 已经同时包含 `--platforms=android,ios`，所有 Flutter 界面和 Cloudflare 后端 100% 通用。未来需要 iOS 版时，只需在 GitHub Actions 里新增一个 `macos-latest` 的 `flutter build ios --no-codesign` 流程，配合自签工具（如 AltStore / 爱思助手）即可安装到 iPhone。
