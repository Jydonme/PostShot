# PostShot

> Free & open-source iOS long-screenshot stitcher & device-frame studio — no ads, no watermark.

**PostShot** 是一款开源、免费、无广告、无水印的 iOS App，包含两组能力：

- **长截图拼接**：支持 **系统录屏滚动自动抽帧拼接**、**最近连续截图自动发现** 与 **相册手动多选拼接** 三种工作流，核心采用原生 `Accelerate`（vDSP）水平边缘 **NCC（归一化互相关）** 算法，**零第三方依赖，不使用 OpenCV**；
- **设备外壳加壳**：把截图或录屏套进 **255 款真实 iPhone / iPad 机壳**，截图输出**透明底 PNG**，录屏输出**保留原声的 MP4**，机型按 iPhone / iPad 两大类与发布代际分级挑选。

整个项目在无本地 Mac 环境下也能维护：工程文件由 [XcodeGen](https://github.com/yonaskolb/XcodeGen) 从 `project.yml` 生成，云端 GitHub Actions 负责编译与单测，设备端可通过 **SideStore** 或 **Windows + Sideloadly** 自签安装。

---

## ✨ 功能特性

- **三种长截图入口**（启动后默认停在「录制」页）：
  - **录制**：通过 ReplayKit 系统级屏幕录制扩展实时稀疏抽帧，在任意 App 中匀速滚动一遍即可回到 PostShot 生成长图；
  - **自动**：自动聚类相册中最近连续截取的同屏截图并恢复滚动顺序；
  - **拼图**：通过系统 `PhotosPicker` 手动多选原图并自由调整顺序。
- **稳健拼接与画质保真**：
  - 水平边缘特征 NCC 抑制聊天固定壁纸干扰，精准对齐文字与卡片边界；
  - 像素级硬拼接（无羽化重影），保持原图分辨率与 sRGB 色彩清晰度；
  - 自动识别顶部状态栏 / 导航栏与底部输入栏 / Home 指示条并给出裁剪建议；
  - 遇到跨页面过渡帧或重叠证据不足时安全停止（不静默乱拼），自动高亮断档帧并提供一键剔除重拼按钮。
- **设备外壳加壳（「加壳」tab，截图 / 录屏两种模式）**：
  - 内置 **255 款真实机壳 PNG**，覆盖 iPhone 5c 至 iPhone 18 Pro Max 及多代 iPad 的官方配色；颜色名采用 **Apple 中国大陆官网发布时的官方中文命名**，后附实心圆色点；
  - 机型选择器按 **iPhone / iPad 两大类**分段：iPhone 依发布时间由新到旧分 12 代，iPad 先分产品线（Pro / Air / iPad / mini）再按代由新到旧，支持按机型名或配色名搜索；
  - **截图模式**：画面居中 aspect fill 铺进机壳屏幕挖空区，按机壳 alpha 逐像素让位，并从图像边界 flood fill 清除机身外四角，输出**透明底 PNG**，可保存到相册、分享、全屏预览；
  - **录屏模式**：用 AVFoundation 自定义 `AVVideoCompositing` 逐帧合成，按遮罩裁掉圆角外侧再叠上机壳位图，导出**保留原声的 MP4**，带生成进度，可保存 / 分享 / 全屏播放；
  - 支持**最近使用的机壳历史记录**与**自定义机壳 PNG 导入**（需带透明屏幕挖空区）；
  - 屏幕区几何全部取自权威元数据，素材均以官方元数据 **sha256 逐字节核验**；解码与合成均在后台完成。
  - ⚠️ **格式边界**：MP4/H.264 不带 alpha 通道，机壳之外的区域在成片里呈**黑色**；只有截图模式是透明底。横屏录屏的方向处理覆盖 0/90/180/270 四种标准旋转。
- **纯本地隐私安全**：所有帧传输（仅 `127.0.0.1` 本地回环）、拼接与加壳合成（含视频导出）均在设备本地完成，不连接外部服务器、不收集任何数据。
- **开源、免费、无广告、无水印**。

---

## 📲 自签安装（无需 Mac、无需付费开发者账号）

由于使用免费 Apple ID 自签，**每个人都需要 fork 本仓库、用自己的账号自行编译和签名**，不能直接分发给陌生人。

### 通用前置：Fork 与 CI 出包

1. **Fork** 本仓库到你自己的 GitHub 账号。
2. 进入 fork 后的仓库，打开 **Actions** 标签页并启用 Actions。
3. 运行名为 **Build Unsigned IPA** 的 workflow（手动触发 `workflow_dispatch` 或推送提交到 `main`）。
4. 构建完成后，在该次运行页面底部下载 artifact **`PostShot-ipa`**，**解压**出未签名的 `PostShot.ipa`（GitHub 匿名下载 API 返 401，需网页登录态下载）。

### 方式 A：iPhone 上用 SideStore

1. 将 `.ipa` 传到 iPhone，使用 **[SideStore](https://sidestore.io/)** 打开并用你的 Apple ID 完成签名安装。
2. 保持设备偶尔联网，SideStore 会在 **7 天有效期内自动续签**。

### 方式 B：Windows 上用 Sideloadly（当前维护者实际使用）

1. 在 Windows 上安装**网页版 iTunes + iCloud（非 Microsoft Store 版）**与 **[Sideloadly](https://sideloadly.io/)**，USB 连接 iPhone。
2. Sideloadly 中选中设备、拖入 `.ipa`、填入你的 Apple ID；首次安装可勾选 `Use automatic bundle ID`，之后**不要再改 Bundle ID**。
3. 点击 **Start** 完成自签安装；首次需要在 iPhone 上到 **设置 → 通用 → VPN 与设备管理** 信任该 Apple ID，并在 **设置 → 隐私与安全性 → 开发者模式** 开启后重启、输入设备密码确认。
4. 保持 Start 按钮**左侧的自动刷新图标开启**（Sideloadly 的 Automatic App Refreshing）：电脑开机、守护进程运行、设备同 Wi-Fi 或接 USB 时会自动重签，**7 天有效期**内基本无感。
5. 续签或升级新包时，用**同一个 Apple ID + 完全一样的 Bundle ID** 直接覆盖安装（**不要先卸载**，否则 App 内历史记录会丢）；开发者模式需**保持开启**，关闭后开发签名的 App 无法启动。

### ⚠️ 免费 Apple ID 限制

- **App 有效期 7 天**，从签名那一刻算起，到期前需自动或手动续签；**2 台设备各自独立计算**。
- **每台设备最多同时侧载 3 个自签 App**；**同一 Apple ID 每 7 天最多 10 个 App ID**，而 PostShot 带 `.broadcast` 扩展，一次签名要占 **2 个 App ID**，别频繁改 Bundle ID。
- **开发者模式必须保持开启**：Sideloadly 免费账号签名属 Personal Team 开发签名，关掉后 App 打不开（图标与数据仍在，重新开启并重启即可恢复）。
- **iOS 系统限制**：iOS 不允许第三方 App 自动替用户滚动其他应用界面，录屏模式下仍需手指匀速滚动目标页面，PostShot 负责自动抽帧、去状态栏与无缝拼接。

### 💡 修改 Bundle ID（避免冲突）

所有 Target 的包名均由 `APP_BUNDLE_ID` 变量统一派生（主应用 `$(APP_BUNDLE_ID)`、录屏扩展 `$(APP_BUNDLE_ID).broadcast`、单测 `$(APP_BUNDLE_ID).tests`）：

- **Fork 后走云端 CI + 自签安装**：在 [Config/Base.xcconfig](Config/Base.xcconfig) 中修改 `APP_BUNDLE_ID` 为你自己的唯一包名（例如 `com.yourname.postshot`），重新触发 Actions 即可。
- **仅在本地真机编译调试**：请在被 `.gitignore` 忽略的 `Config/Local.xcconfig` 中取消注释并修改 `APP_BUNDLE_ID`（见下方「本地构建并安装到真机」），这样不会污染 Git 仓库。

`CaptureView` 会自动根据主包名匹配 `.broadcast` 扩展，无需修改源码。

---

## 🛠️ 从源码构建与测试

- **请勿直接手改 `.xcodeproj`**：工程结构唯一事实来源是 `project.yml`，由 `xcodegen generate` 生成。
- **系统要求**：iOS 16.0+。

在本地 Mac 上复现 CI 构建与测试：

```bash
brew install xcodegen
xcodegen generate

# 运行模拟器单元测试
xcodebuild test -project PostShot.xcodeproj -scheme PostShot \
  -destination 'platform=iOS Simulator,name=iPhone 17'

# 构建未签名 Release 包
xcodebuild -project PostShot.xcodeproj -scheme PostShot \
  -configuration Release -sdk iphoneos \
  -destination 'generic/platform=iOS' \
  CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY="" build
```

### 📱 本地构建并安装到真机

公开仓库默认在 [Config/Base.xcconfig](Config/Base.xcconfig) 中将 `DEVELOPMENT_TEAM` 留空，以确保云端 CI 与任意贡献者都能无证书编译；同时通过 `#include? "Local.xcconfig"` 支持本地私有配置覆盖，**不会将你的 Team ID 提交到 Git**。

真机运行前请先满足以下准备条件：

1. **登录 Apple 账号**：在 Xcode → **Settings → Accounts** 中登录你的 Apple ID（免费个人账号即可，需曾在该账号下触发过一次真机调试以生成本地开发证书）。
2. **开启开发者模式**：在 iPhone 上开启 **设置 → 隐私与安全性 → 开发者模式**，并通过数据线连接 Mac 且在手机端点击「信任此电脑」。
3. **如遇包名冲突请覆盖 `APP_BUNDLE_ID`**：若签名提示 `com.postshot.app` 已被其他团队占用，可在下方 `Config/Local.xcconfig` 中取消注释并设置 `APP_BUNDLE_ID = com.yourname.postshot`。

#### 方式一：通过 `Config/Local.xcconfig` 一次配置，永久生效（推荐）

1. 查询个人 10 位 Team ID（输出中 `OU=` 后的字符）：

```bash
security find-certificate -c "Apple Development" -p | openssl x509 -noout -subject
```

2. 复制模板文件并填入你的 Team ID（`Config/Local.xcconfig` 已加入 `.gitignore`，不会被提交）：

```bash
cp Config/Local.xcconfig.example Config/Local.xcconfig
```

编辑 `Config/Local.xcconfig`：

```xcconfig
DEVELOPMENT_TEAM = <YOUR_TEAM_ID>
// 若 com.postshot.app 冲突，取消下行注释并改成你的包名：
// APP_BUNDLE_ID = com.yourname.postshot
```

3. 生成工程并运行：

```bash
xcodegen generate
```

打开 `PostShot.xcodeproj`，顶部设备栏选择已连接的 iPhone，直接按下 **`⌘R`** 即可编译签名并安装到真机。此后即使重新执行 `xcodegen generate`，你的本地签名配置依然会自动保留。

> 如习惯使用命令行直接编译安装到真机（先用 `xcrun devicectl list devices` 查询 `<YOUR_DEVICE_UDID>`）：
>
> ```bash
> DERIVED_DIR="/tmp/PostShot-DeviceBuild"
> xcodebuild -project PostShot.xcodeproj -scheme PostShot \
>   -configuration Debug -sdk iphoneos \
>   -destination "platform=iOS,id=<YOUR_DEVICE_UDID>" \
>   -derivedDataPath "$DERIVED_DIR" \
>   -allowProvisioningUpdates build
>
> xcrun devicectl device install app \
>   --device "<YOUR_DEVICE_UDID>" \
>   "$DERIVED_DIR/Build/Products/Debug-iphoneos/PostShot.app"
>
> xcrun devicectl device process launch \
>   --device "<YOUR_DEVICE_UDID>" \
>   com.postshot.app
> ```

#### 方式二：临时在 Xcode 图形界面选择 Team

如果不想创建 `Config/Local.xcconfig`，也可以：

1. 执行 `xcodegen generate` 后打开 `PostShot.xcodeproj`。
2. 分别选中 **`PostShot`** 与 **`PostShotBroadcast`** 两个 Target，在 **Signing & Capabilities** 中选择你的 **Team**（请勿提交修改后的工程文件）。
3. 顶部设备栏选择已连接的 iPhone，按下 **`⌘R`** 编译运行。

> 注意：每次重新运行 `xcodegen generate` 会重置图形界面中手动选择的 Team；如经常重新生成工程，建议使用方式一的 `Config/Local.xcconfig`。

> **首次安装提示**：若手机弹出「未受信任的开发者」或启动被拦截，请前往 iPhone 的 **设置 → 通用 → VPN 与设备管理**，找到你的开发者证书并点击 **信任** 后即可打开（免费个人账号签名有效期同样为 7 天）。

---

## 🔍 工作原理简述

1. **录屏稀疏抽帧（`FrameEncoder` + `FrameSelector`）**：在 Broadcast Extension 的 50MB 内存预算内，将视频帧在 Core Image 空间下采样为 `64×64` 灰度签名，忽略首尾固定系统栏并结合最小滚动位移门限，仅对有效推进的关键帧编码全分辨率 PNG 通过回环 TCP 发送给主应用。
2. **固定栏检测与规范化（`ImageNormalizer` + `FixedBarDetector`）**：统一 EXIF 方向与 sRGB 色彩空间，自动检测跨帧恒定的顶部/底部 UI 栏比例。
3. **两段式边缘 NCC 重叠检测（`PixelBuffer` + `OverlapDetector`）**：提取 64 列水平边缘特征，先由一维行均值粗筛候选并做非极大值抑制，再用 `vDSP` 精算二维 NCC 与竞争峰显著性裕度，覆盖常规重叠与微移高重叠区间。
4. **硬切合成（`ImageCompositor`）**：按精确重叠行数在画布上逐段硬切覆盖，消除半透明混合重影。
5. **截图加壳（`Sources/Views/Shell/` 下的 `DeviceShellRenderer` + `DeviceShellCatalog`）**：255 款机壳 PNG 随 App 内置，`screenRects` 给出每款挖空区权威几何（不用猜圆角或 EXIF 方向）。渲染在 identity-CTM 的透明画布上先画截图、再画机壳，**按机壳 alpha coverage 逐像素让位**；coverage 用边界 flood fill 区分「屏幕挖空区」与「机身外透明背景」，因此四角不会溢出。目录由 `groups` 派生出 `categories`（iPhone / iPad 两大类 → 代际分组），配色名与色点来自 Apple 官方中文命名。
6. **录屏加壳（`ShellVideoExporter` + `ShellVideoCompositor`）**：`makeVideoFrameSheet` 把机壳与挖空区遮罩缩放至统一视频画布；自定义 `AVVideoCompositing` 在每帧 `startRequest` 里把源画面居中 aspect fill、`CIBlendWithAlphaMask` 裁掉圆角外侧、机壳 `composited(over:)` 叠最上层，再由 `AVAssetExportSession` 导出 MP4 并保留原声。刻意不用 `AVVideoCompositionCoreAnimationTool`（导出时 CALayer 坐标系相反，会导致画面倒置）。

---

## 📄 License

本项目采用 **[GNU AGPL-3.0](LICENSE)** 许可证：

- ✅ **任何人都能免费使用、自由 fork、修改、自签与分发**。
- ⚠️ **任何分发（包括修改后的衍生版本）都必须以同样的 AGPL-3.0 许可证开放完整源码**，禁止闭源商用或套壳加广告/水印售卖。
