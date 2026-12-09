# PokeCatch iOS

原生 iPhone / iPad 网页容器，v1.6 对齐 Android v1.6 的双服选择与国服倍速功能。Windows 下保留完整 Xcode 源码工程，通过 GitHub macOS 编译生成未签名 IPA。现有 Android APK 和旧版 iOS 源码压缩包保留。

## 已包含

- 深色底、金色强调、圆角描边的选服主界面。国服为 `https://cqmth.asia/`，国际服为 `https://pokecatch-online.app/`。
- WKWebView、网页 Cookie 和本地存储；返回主界面退出当前游戏页面，重新选择后加载对应站点，两服按网站域名保存各自登录状态。
- 40×32pt 的辅助入口，拖动后贴左右边缘并记忆高度，点击展开。旋转后限制在可用区域内，面板在横屏空间不足时可滚动。
- 国服提供独立的辅助加速开关，以及 1×、5×、10×、15×、20× 五档，按钮等宽、单行居中；开关默认关闭，关闭时由原版 1× / 3× 控制，开启时辅助倍率接管，不叠加；开关和倍率分别保存。
- 辅助面板有“返回主界面”和“收起”。国际服显示“暂未适配辅助倍速”，只提供返回和收起，不加载国服适配脚本。
- 加载进度、返回、刷新、加载失败重试。
- 将网页新窗口继续在应用内打开；支持网页的提示、确认和输入对话框。
- 主页面出现 DNS 解析失败后，启用仅供应用使用的本机 CONNECT 通道。通道先尝试正常连接，失败后用 HTTPS 查询阿里公共 DNS 的地址，继续由 WebKit 校验网站证书。
- 不改系统 DNS，不申请 VPN 权限，不写死网站 IP，不关闭 HTTPS/ATS 验证。
- 完整 Xcode 工程、共享 Scheme、图标、9 项 XCTest 测试源码及可在 Windows 执行的 JavaScript 检查工具。

不包含捕捉概率或捕捉结果修改功能。

最低 **iOS / iPadOS 17.0**，需要 **Xcode 15 或更新版本、Mac**。选用 iOS 17 是因为 Apple 的 `WKWebsiteDataStore.proxyConfigurations` 从此版本开始提供。

## GitHub 云端编译

当前仓库为 [JJwang126/iosBuildpub](https://github.com/JJwang126/iosBuildpub)。本文件夹是仓库根目录，保留 `.github/workflows/ios.yml`。推送到 `main` 后自动构建，也可以在 Actions → Build iOS IPA → Run workflow 手动运行。

流程使用 `macos-15` 和 Xcode 16.4，先检查 JavaScript，再构建 arm64 真机 App、打包未签名 IPA，并执行 iPhone 模拟器 XCTest。构建日志和测试结果保留 7 天。成功后从 Actions 的 Artifacts 下载 `PokeCatch-iOS-unsigned`，解压得到 IPA 和 SHA-256 校验文件。

仅模拟器测试构建覆盖 `IPHONEOS_DEPLOYMENT_TARGET=18.4`，规避 [WebKit #293831](https://bugs.webkit.org/show_bug.cgi?id=293831) 记录的 iOS 18.5 模拟器 Swift WebKit 运行库加载问题。真机 Release IPA 的最低版本仍为 iOS 17.0。

**未签名 IPA 需要另行签名才能安装到 iPhone。** 此流程不要求或保存 Apple 账号、证书、描述文件；仓库也不包含游戏账号和登录信息。首次运行前请确认账号的 GitHub Actions 额度可用，流程不会修改账单或付费设置。

本机 Mac 也可执行 `bash tools/build-ios.sh` 生成同样的未签名 IPA。Windows 无法运行该构建脚本。

## 在 Mac 上运行

1. 将整个 `pokeCatch-ios` 文件夹复制到 Mac。
2. 用 Xcode 打开 `PokeCatch.xcodeproj`，选中 `PokeCatch` Scheme。
3. 选择一个 iOS 17 或更新系统的模拟器，点击 Run；模拟器不需要 Apple 签名账号。
4. 安装到自己的 iPhone 时，选择应用 Target → Signing & Capabilities，启用 Automatically manage signing 并选择自己的 Team。如包名被占用，将 `com.pokecatch.app` 改为自己的唯一 Bundle Identifier；测试 Target 的包名也相应修改。
5. 连接手机、按系统提示信任电脑并启用开发者模式，在 Xcode 选择该手机后 Run。

Apple 签名资料没有写入工程；云端产物为未签名 IPA。安装前需要配置相应签名身份与分发方式。

## 已验证的云端构建

2026-12-10（北京时间），[GitHub Actions #3](https://github.com/JJwang126/iosBuildpub/actions/runs/48348679119) 全部通过，构建提交 `57c7051`：Xcode 16.4 / iOS 18.5 SDK 完成 Release arm64 真机编译与 IPA 打包，iOS 18.5 模拟器执行 9 项 XCTest，0 失败。模拟器测试部署目标按上文设为 18.4，真机 IPA 保持 17.0。

产物为 `PokeCatch-v1.6-unsigned.ipa`，版本 1.6 / build 7。已检查 ZIP 完整性、arm64 Mach-O、最低 iOS 17.0、内置 JavaScript 资源和下载校验值。尚未签名或在 iPhone 上验收；登录、WebKit 自定义资源/CSP 接入、实际游戏倍速和触控布局仍需真机确认。

## 构建与测试

在 Mac 上，从工程根目录运行不签名的模拟器构建：

```sh
xcodebuild -project PokeCatch.xcodeproj -scheme PokeCatch \
  -destination 'generic/platform=iOS Simulator' \
  -derivedDataPath build/DerivedData CODE_SIGNING_ALLOWED=NO build
```

在 Xcode 中使用 Product → Test 运行测试。或者先用 `xcrun simctl list devices available` 查看模拟器的 UDID，再运行：

```sh
xcodebuild -project PokeCatch.xcodeproj -scheme PokeCatch \
  -destination 'platform=iOS Simulator,id=YOUR_SIMULATOR_UDID' test
```

测试源码覆盖 CONNECT 分片、透传数据保留、非法协议和端口、超长请求头、DNS CNAME / A 记录及错误响应，另有双服地址、适配边界和脚本地址限制测试。9 项 XCTest 已在云端模拟器通过；测试本身不依赖公网。

## 国服倍速的 iOS 接入

`script-loader.js` 在主页面文档开始时接入动态 script 的 `src` 设置，仅将国服 `/bundle/app.*.js` 改为应用的 `pokecatch-script` 资源地址。当前站点 `boot.js` 使用 `Object.assign(document.createElement("script"), {src: ...})` 逐个加载脚本，该路径能被此设置器匹配；不拦截其他脚本、页面导航或国际服。

`GameScriptHandler.swift` 用正常校验证书的 HTTPS 下载当前公开脚本，`GameSpeedAdapter.swift` 仅替换与 Android 相同的唯一已知冒险速度表达式。脚本内容未匹配时按原文返回。传输和 CSP 加载失败时，JavaScript 会尝试原站脚本；辅助界面只有在读取到适配标记后才启用开关和倍率按钮。

这个加载方式包含原生 WKWebView 的自定义资源处理，Windows 上只能验证 JavaScript 行为，不能证明实际 WebKit 加载成功。若 iPhone 上显示“尚未接入倍速”，请先完成游戏加载后重新打开面板；持续显示则表示尚未适配成功，不能当作已开启加速。

不修改 Date、performance、网页时钟、随机数、登录和网络定时器。游戏内服务器等待、独立小游戏和有最低时长的动画不保证跟随倍率。20× 的“下坠”反馈未作修复。

## Windows 上已做的检查与限制

交付环境只有 Windows，没有 Xcode、Apple SDK 或 iPhone。已进行 11 份 Swift 文件的语法树解析、Xcode 源文件/资源编译阶段引用、plist、Scheme 和图标检查。另对 2026-12-09 下载的实际国服脚本执行 JavaScript 语法与倍率函数测试，覆盖五档倍率、关闭恢复原版 1×/3×、国际服排除、脚本地址限制和失败回退。

Windows 静态检查本身不等于成功编译。后续已通过上述 GitHub 云端 Xcode 构建和模拟器 XCTest；WKWebView 自定义脚本/CSP 与真机游戏功能仍未验收。

可选的静态检查工具不参与 App 运行：

```sh
python -m pip install -r requirements-dev.txt
python tools/verify_project.py
node tools/check-speed.cjs
```

第二条命令默认使用已知速度函数样本。检查实际游戏脚本可传入路径：`node tools/check-speed.cjs /path/to/game-bundle.js`。检查工具不会执行整份游戏或登录账号，仅解析整份脚本并提取速度函数执行。

## 文件

- `PokeCatch/ServerSelectionViewController.swift`：双服主界面与共用配色。
- `PokeCatch/GameServer.swift`：两服地址与支持范围。
- `PokeCatch/BrowserViewController.swift`：网页容器、辅助接入和自动重试入口。
- `PokeCatch/SpeedAssistantView.swift`：可拖动入口、倍速开关和返回选服。
- `PokeCatch/GameSpeedAdapter.swift`、`GameScriptHandler.swift`：国服公开脚本的适配与 HTTPS 加载。
- `PokeCatch/game-speed.js`、`script-loader.js`：文档开始脚本，已加入 Xcode 资源复制阶段。
- `PokeCatch/LocalDNSProxy.swift`：仅监听 `127.0.0.1` 的 CONNECT 通道。
- `PokeCatch/DNSResolver.swift`：HTTPS 备用域名解析与响应校验。
- `PokeCatch/ConnectRequest.swift`：CONNECT 请求解析。
- `PokeCatchTests/PokeCatchTests.swift`：单元测试。

## 验收

在手机确认：冷启动选服、国服/国际服登录和切换后的登录保留、辅助面板返回主页、拖动及旋转、原版 3×、辅助开关与五档倍率、关闭后恢复原版倍率、刷新、Wi-Fi/移动网络访问、进入后台再回来。若当前网络的 DNS 出错，确认应用能自动重试；如果仍失败，保留弹窗错误码。不要为测试修改手机的系统 DNS。

参考 Apple 官方 API：[WKWebsiteDataStore.proxyConfigurations](https://developer.apple.com/documentation/webkit/wkwebsitedatastore/proxyconfigurations-cdc1)、[ProxyConfiguration](https://developer.apple.com/documentation/network/proxyconfiguration)。
