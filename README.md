<div align="center">

<img src="docs/images/icon.png" width="88" alt="KaelCat for macOS"/>

# KaelCat for macOS 1.3

**把 85 款会卖萌、会捣蛋、会陪你上班的动物伙伴带到 macOS 桌面。🐾**

纯原生 Swift + AppKit + CoreGraphics + CoreAudio · 约 6 MB · 零第三方依赖 · 完全离线

**简体中文** · [繁體中文](README.zh-Hant.md) · [English](README.en.md)

[🌐 官方主页 (GitHub Pages)](https://kaelzhang321.github.io/KaelCat/) · [📦 下载 Release](https://github.com/KaelZhang321/KaelCat/releases) · [💬 反馈与建议](https://github.com/KaelZhang321/KaelCat/issues)

<img src="docs/images/studio-animals.png" width="980" alt="KaelCat Studio 动物伙伴画廊：85 款动物与 2.5D 实机预览"/>

<sub>基于开源项目 <a href="https://github.com/miniongk/PawCursor">miniongk/PawCursor</a>（v2.3.0 标签，MIT 代码许可）的 Swift 原生 macOS 移植与商业清洁重构版。保留上游 MIT 版权署名，已彻底移除未获授权的第三方角色形象、奶蛙造型与授权不明的第三方生成音效。</sub>

</div>

---

## 快速安装

**macOS 13.0+ (Apple Silicon)** · 原生独立 App · 完全离线

1. 在 [Releases](https://github.com/KaelZhang321/KaelCat/releases) 下载 `KaelCat-1.3-macOS-arm64.dmg`（或 `.zip`）。
2. 打开 `.dmg`，将 `KaelCat.app` 拖入「应用程序」文件夹并双击启动。
   > 首次若提示「无法验证开发者」，右键 `KaelCat.app` →「打开」，或执行 `xattr -dr com.apple.quarantine /Applications/KaelCat.app`。
3. 按 <kbd>Option</kbd> + <kbd>P</kbd>（或点菜单栏猫爪图标）呼出 **KaelCat Studio** 控制台。
4. 在「伙伴」页挑选动物、调整体型或在「装扮」里换花纹帽子。喜欢就点「换到桌面」（或按 <kbd>Enter</kbd>），按 <kbd>Esc</kbd> 收起面板。

桌面上的伙伴完全鼠标穿透，不抢焦点、不挡点击。

> **权限说明**：鼠标追踪与 <kbd>Option</kbd> + <kbd>P</kbd> 快捷键无需任何权限。打字时自动上移玩耍、全局点击拍爪等功能需要在「系统设置 → 隐私与安全性 → 输入监控」中勾选 `KaelCat`。KaelCat 采用固定代码签名证书（Designated Requirement 绑定证书指纹），更新重装后不会反复丢失已授权的输入监控权限。

---

## 伙伴与玩法一览

| 模块 | 功能亮点 | 实机预览 |
| --- | --- | --- |
| **[85 款动物伙伴](docs/images/studio-animals.png)** | 猫毛色与小熊猫 + 赤狐、柴犬、兔、企鹅、浣熊、小鸡、6 大仓鼠谱系、蛇、守宫、蛙类、昆虫、雪貂、黄鼠狼、鸭与鹦鹉等，共 85 款可选（14 个动物大类分组）。实时 3D 骨架 IK + 体积光栅化渲染。 | <img src="docs/images/studio-animals.png" width="260" alt="85 款动物伙伴"/> |
| **[毛线球牵引与扑球互动](docs/images/studio-pointer-yarn.png)** | 指针尾部连接真实重力摆动的 2.5D 立体毛线球（体积光照渲染，大小随动物体型自适应）；动物会在随机间隔内主动追踪、飞扑和拍打球体，可设置玩耍时长（秒）与休息间隔（分钟）。 | <img src="docs/images/studio-pointer-yarn.png" width="260" alt="毛线球互动"/> |
| **[动作与趣味互动](docs/images/studio-actions.png)** | 左/右/中键拍爪、摸头呼噜、洗脸、踩奶、飞扑、三连拍等 16 种动作；支持「鼠标转圈后晕倒」与「嘴硬傲娇」互动反馈，附心情值系统。 | <img src="docs/images/studio-actions.png" width="260" alt="动作互动"/> |
| **[打字陪伴模式](docs/images/studio-cat.png)** | 开启输入监控后，打字时动物自动上浮到光标上方一段距离自己玩耍（洗脸、呼噜等），不再遮挡光标下方的文字；停止输入约 2.5 秒后回落。距离比例已调校为贴近光标且不压字。 | <img src="docs/images/studio-cat.png" width="260" alt="桌面陪伴"/> |

---

## 实用小工具（都在「陪伴 / 薪资 / 语音 / 设置」页）

- **搞怪语录与自定义词库**：不定时弹出一句话（回车换行逐句管理），可在「设置」里用回车分隔替换成你自己的句子，留空恢复默认 100 句；打字时自动让位。
- **薪资计算器**：在「薪资」页输入月薪、上下班时间、每月工作天数，自动算出时薪；开启播报后每逢整点播报「截止今天已经赚了多少钱」，与语录共用同一套气泡组件。
- **语言播报与每日背单词**：在「语音」页配置 TTS 播报文字、播报工资或每日单词；每天随机抽取设定数量的单词，在随机时间弹出并朗读英文与中文释义，支持每日循环词数设置。
- **久坐与喝水提醒 + 轻量心情值**：在「陪伴」页设置定时提醒牌，摸头、互动与冷落会改变伙伴的心情反馈。
- **截图/录屏隐身**：开启后调用 `NSWindow.sharingType = .none`，共享屏幕时伙伴自动隐藏。

---

## 本地构建与自测

需要 macOS 13.0+ 与 Xcode Command Line Tools（Swift 5.9+）：

```bash
# 1. 编译 Release 并打包签名 build/KaelCat.app
./scripts/build_macos_app.sh

# 2. 运行全量无头回归自测（85 款动物 / 2552 帧 / 6 万步随机操作压测 / 30·60·120Hz / 5 语言）
./build/KaelCat.app/Contents/MacOS/KaelCat --test

# 3. 打 DMG + ZIP + SHA256SUMS 包
./scripts/package_release.sh 1.3
```

常用参数：`--studio`（启动时展开控制台）、`--desktop`（静默进入桌面）、`--exit`（优雅退出已运行实例）、`--test`（全量自测）。

---

## 致谢与许可

- 核心体积动物渲染与行为架构源自 **[miniongk/PawCursor](https://github.com/miniongk/PawCursor)**（`v2.3.0` MIT 标签版本），感谢原作者 miniongk 与灵感来源 **[Bitan Paul 的 Cat Cursor](https://www.catcursor.space/)**。
- 原开源代码部分遵循随附的 **[MIT License](LICENSE)**，原版权声明 `Copyright (c) 2026 miniongk` 予以完整保留。
- 本商业清洁版本已在代码、资源、音效与文档层面物理移除第三方未授权角色、奶蛙造型与第三方 AI 生成音效录音，详见 [NOTICE.txt](NOTICE.txt)。

### 商业授权与双轨许可说明

KaelCat 采用**上游 MIT + 自有原创部分商业 EULA** 的双轨模式：上游移植自 MIT 的代码与基础资源始终按 [LICENSE](LICENSE)（含 `Copyright (c) 2026 miniongk`）授权；KaelCat 独立新写的毛线球交互、打字避让、薪资计算、语音背单词、语录与 Studio 新布局等原创功能及品牌标识按 [EULA.txt](EULA.txt) 授权最终用户使用。三份法律文件（`LICENSE`、`NOTICE.txt`、`EULA.txt`）均随 App 打包在 `Contents/Resources/`，也可在 Studio「设置」页底部点击「开源许可 MIT」「商业授权协议」按钮直接查看。详细商业化说明见 [COMMERCIAL_GUIDE.md](COMMERCIAL_GUIDE.md)；海外上架收款（Dodo/Waffo/Paddle）、英文官网与 Developer ID 公证打包实操见 [OVERSEAS_LAUNCH_GUIDE.md](OVERSEAS_LAUNCH_GUIDE.md)，英文官网与英文法律文件见 [英文站点](https://kaelzhang321.github.io/KaelCat/en/)。
