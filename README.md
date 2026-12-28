<div align="center">

<img src="docs/images/icon.png" width="88" alt="PawCursor for macOS"/>

# PawCursor for macOS 2.0

**把 3D 小猫、卜卜和五球请到你的 macOS 桌面。鼠标一动，今天的加场就开始了。🐾💙**

纯原生 Swift + AppKit + CoreGraphics + CoreAudio · 仅 6 MB · 零第三方依赖 · 离线运行

**简体中文** · [繁體中文](README.zh-Hant.md) · [English](README.en.md)

[🌐 官方主页 (GitHub Pages)](https://kaelzhang321.github.io/PawCursor-macOS/) · [📦 下载 macOS Release](https://github.com/KaelZhang321/PawCursor-macOS/releases) · [🐱 看控制台](docs/images/studio-cat.png) · [💬 反馈与建议](https://github.com/KaelZhang321/PawCursor-macOS/issues)

<img src="docs/images/studio-duo.png" width="980" alt="PawCursor for macOS Studio 双宠预览：左侧 60fps 实时舞台展示暹罗猫与经典橙卜，右侧提供互动说明与追逐控制。"/>

<sub>本仓库为 <a href="https://github.com/miniongk/PawCursor">miniongk/PawCursor 2.0</a> 的 100% 原生 macOS 移植版。全部 3D 体积小猫、41 款公仔、双宠追逐、逗猫指针与 5 国语言控制台均已 1:1 复刻。</sub>

</div>

---

## 第一次入场

**macOS 13.0+ (Apple Silicon)** · 原生 Swift 独立 App（6 MB）· 完全离线

1. 在 [Releases](https://github.com/KaelZhang321/PawCursor-macOS/releases) 下载最新版本的 `PawCursor-1.3-macOS-arm64.dmg`（或 `.zip`）。
2. 打开 `.dmg` 将 `PawCursor.app` 拖入「应用程序」文件夹，双击启动。
   > 若首次启动提示「无法验证开发者」，请右键 `PawCursor.app` → 点击「打开」，或在终端执行一次 `xattr -dr com.apple.quarantine /Applications/PawCursor.app`。
3. 按 <kbd>Option</kbd> + <kbd>P</kbd>（或点击右上角菜单栏猫爪图标）随时呼出 / 收起 **PawCursor Studio** 控制台。
4. 在「伙伴」里挑一只，先在左侧 60fps 实时舞台试一试。喜欢就按 <kbd>Enter</kbd> 或点「换到桌面」，想保留原来的伙伴按 <kbd>Esc</kbd> 即可。

在桌面上，所有点击都会**完全穿透**伙伴传给下方的窗口，不干扰任何日常工作；想放心试动作，留在控制台左侧预览区就好。

> **关于全局点击/滚轮拍爪权限**：鼠标追踪与 <kbd>Option</kbd> + <kbd>P</kbd> 快捷键**无需任何系统权限**即可直接工作。若希望在其他 App 处于前台时也能响应左/右/中键拍爪与滚轮翻滚，请在「系统设置 → 隐私与安全性 → 辅助功能 / 输入监控」中勾选 `PawCursor`。

---

## 五球同台，来一波人浪

在控制台选 **[伙伴 → 五球 → 五球同台](docs/images/studio-five-dark.png)**，把鼠标移到左侧预览区：

<div align="center">
<img src="docs/images/studio-five-dark.png" width="900" alt="PawCursor for macOS 五球同台暗色模式预览"/>
</div>

- **右边的朋友！** 在预览区右半边按一下中键，兽球起跳，冠球、信球、玛球、石球依次接力跟上。
- **安可！** 等石球落地，换到左半边再按一下中键，这次换石球带头反跳回来。
- **全场一起！** 点一下右键，五颗球一起比心。
- 顺手滚一下滚轮，它们就真的滚了一圈；用 MacBook 触控板时，点「动作 → 波浪」一样可以玩。

---

## 今天谁陪你

| 伙伴 | 亮点与玩法 | 实机预览 |
| --- | --- | --- |
| **[小猫](docs/images/studio-cat.png)**<br>89 种伙伴（19 只猫/小熊猫 + 仓鼠、狐狸、柴犬、兔、企鹅、浣熊、雪貂等 70 款新伙伴）× 16 种动作 | 3D 骨架 IK + CPU 毛发体积光栅化。左键拍左爪、右键拍右爪、中键双爪拍；把鼠标移到头顶轻抚听它呼噜打转；支持洗脸、踩奶、飞扑、三连拍。 | <img src="docs/images/studio-cat.png" width="260" alt="89 种伙伴预览"/> |
| **[卜卜](docs/images/studio-bubu.png)**<br>23 款造型 | 车床 3D 光照公仔引擎。选经典橙卜，左键落地露小牙、中键应援看星星眼、右键比心。 | <img src="docs/images/studio-bubu.png" width="260" alt="23 款卜卜预览"/> |
| **[五球](docs/images/studio-five.png)**<br>15 + 1 | 从 15 款单体造型中任选一颗，或让五颗同台守在屏幕角落接力人浪。 | <img src="docs/images/studio-five.png" width="260" alt="五球预览"/> |
| **[双宠](docs/images/studio-duo.png)**<br>暹罗猫 × 经典橙卜 | 点「追逐」，卜卜先跳、小猫紧追，折返时卜卜从小猫头顶优雅跃过；右键卜卜比心、小猫歪头。 | <img src="docs/images/studio-duo.png" width="260" alt="双宠预览"/> |

---

## 专为 macOS 打造的原生特性

| 能力 | macOS 原生实现 |
| --- | --- |
| **零依赖原生性能** | 100% Swift + AppKit + CoreGraphics + CoreAudio，安装包仅 ~6 MB，常驻内存 ~50 MB |
| **Retina 视网膜高清渲染** | 完整适配 macOS `backingScaleFactor`（1x / 2x / 3x）与多显示器拓扑 |
| **原生录屏/会议隐身** | 开启「截图 / 录屏时隐藏伙伴」直接调用 `NSWindow.sharingType = .none`，开会共享屏幕无压力 |
| **自适应深浅色主题** | Studio 控制台自动跟随 macOS 外观模式（Light / Dark）实时切换 |
| **菜单栏轻量常驻** | `LSUIElement` 无冗余 Dock 图标；左键菜单栏猫爪开合控制台，右键快速切回/暂停/静音/退出 |
| **逗猫指针与激光拖尾** | 完整复刻激光红点、小鱼干、毛线球、逗猫羽毛、小老鼠与自定义 PNG/ICNS 导入（通过 SIP 安全的零延迟悬浮玩具光标 + 全屏激光尾迹实现，Studio 舞台内同步切换原生 `NSCursor`） |
| **独立分组音效 & 5 国语言** | 11 个嵌入式 WAV + 5 个实时合成拟音；支持简体中文、繁體中文、English、日本語、한국어 |

<details>
<summary><b>更多使用技巧（固定位置、切回上一位、逗猫指针与设置）</b></summary>

<div align="center">
<img src="docs/images/studio-cursor.png" width="760" alt="逗猫指针与激光拖尾设置"/>
</div>

- **打字不挡字**：在任意 App 里敲键盘时，小猫会自动搬到鼠标光标正上方约 88pt 处自己玩耍（洗脸、踩奶、扑蝴蝶、伸懒腰、转圈等），键盘停下约 2.5 秒后回到光标旁。在其他 App 前台时生效需在「系统设置 → 隐私与安全性 → 输入监控」中勾选 `PawCursor`。
- **小猫语录气泡**：小猫会不定时（约 35–80 秒一次）在头顶冒一句搞怪语录，每次只显示一句、约 4–6 秒后淡出，30/60/120Hz 帧率下都不影响追逐。打字时自动让位，不会挡住正在输入的文字。打开 **Studio → 设置 → 小猫语录** 可开关，点「编辑语录」按**每行一句（回车换行）**替换成你自己的话；留空保存或点「恢复默认」即可还原内置 100 句（自定义内容保存在 `~/Library/Application Support/PawCursorFusion/quips.txt`）。
- **固定位置**：卜卜和五球可跟随鼠标，也可固定在四角或任意自选坐标。打开控制台后把鼠标移到目标点（不要点击），按 <kbd>F2</kbd> 取点，再按 <kbd>Enter</kbd> 确认。
- **切回上一位**：右键点击右上角菜单栏猫爪图标，选「切回」。
- **听不到声音？**：点击预览区右上角音量数字。小猫、卜卜、五球和双宠各记一份独立音量，请确认当前组别未静音且未处于暂停状态。
- **配置保存路径**：偏好与伙伴配置保存在 `~/Library/Application Support/PawCursorFusion/`，全部动画与音效纯本地离线运行。

</details>

---

## 本地从源码构建与自测

需要 macOS 13.0+ 与 Xcode Command Line Tools（Swift 5.9+）：

```bash
# 1. 编译 Release 并打包签名 build/PawCursor.app
./scripts/build_macos_app.sh

# 2. 运行全量无头回归自测（53 款角色 / 848 帧 / 14 花色 / 16 动作 / 30·60·120Hz / 双宠 / 5 语言）
./build/PawCursor.app/Contents/MacOS/PawCursor --test

# 3. 启动桌面伙伴
open build/PawCursor.app
```

支持命令行参数：`--studio`（启动时展开控制台）、`--desktop`（静默进入桌面）、`--exit`（向已运行实例发送优雅退出信号）、`--test`（全量自测）。

---

## 致谢与许可

- 本项目是 Windows 原作 **[miniongk/PawCursor 2.0](https://github.com/miniongk/PawCursor)** 的原生 macOS 移植版本，感谢原作者 miniongk 极其精妙的 3D 体积光栅化与行为物理架构。
- 原作灵感来源于 **[Bitan Paul 的 Cat Cursor](https://www.catcursor.space/)**，欢迎支持原作者。
- 程序代码沿用原仓库的 **[MIT License](LICENSE)**。根据原仓库 [NOTICE.txt](NOTICE.txt)，卜卜、五球的角色形象、图鉴、标识及衍生图像不在 MIT 代码许可范围内，相关权利归各自权利人所有。
