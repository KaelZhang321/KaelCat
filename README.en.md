<div align="center">

<img src="docs/images/icon.png" width="88" alt="KaelCat for macOS"/>

# KaelCat for macOS 1.3

**85 animated desktop animals, trailing yarn-ball physics, typing companion mode, salary & voice tools — built natively for macOS. 🐾**

Pure Swift + AppKit + CoreGraphics + CoreAudio · ~6 MB · Zero dependencies · Fully offline

[简体中文](README.md) · [繁體中文](README.zh-Hant.md) · **English**

[🌐 Website](https://kaelzhang321.github.io/KaelCat/) · [📦 Releases](https://github.com/KaelZhang321/KaelCat/releases) · [💬 Issues](https://github.com/KaelZhang321/KaelCat/issues)

<img src="docs/images/studio-animals.png" width="980" alt="KaelCat Studio animal gallery"/>

<sub>Derived from <a href="https://github.com/miniongk/PawCursor">miniongk/PawCursor</a> (v2.3.0 tag, MIT-licensed code). Upstream MIT attribution is preserved. All unlicensed third-party characters, the four excluded Milk Frog looks, and third-party AI-generated voice samples have been physically removed.</sub>

</div>

---

## Quick Install

**macOS 13.0+ (Apple Silicon)** · Offline, native `.app`

1. Download `KaelCat-1.3-macOS-arm64.dmg` (or `.zip`) from [Releases](https://github.com/KaelZhang321/KaelCat/releases).
2. Drag `KaelCat.app` into Applications and launch.
   > If macOS blocks first launch, right-click → **Open**, or run `xattr -dr com.apple.quarantine /Applications/KaelCat.app`.
3. Press <kbd>Option</kbd> + <kbd>P</kbd> (or click the menu-bar paw) to open **KaelCat Studio**.

Desktop overlays are click-through and never steal focus.

> **Permissions**: Cursor tracking and hotkeys need zero permissions. Typing-companion mode and global click swats use macOS Input Monitoring (`System Settings → Privacy & Security → Input Monitoring → KaelCat`). KaelCat uses a fixed local signing certificate identity so permissions persist across updates.

---

## Highlights

- **85 Animals Across 14 Categories**: Cat coats, red pandas, foxes, shiba inu, rabbits, penguins, raccoons, hamsters, snakes, geckos, frogs, insects, ferrets, weasels, birds and more — all rendered with real-time 3D IK and CPU volumetric fur shading.
- **Gravity Yarn String & Ball Play**: A 2.5D shaded yarn ball hangs from the cursor tail with natural pendulum physics. Animals periodically stalk, pounce, and bat the ball at randomized intervals; play/rest durations are configurable (play in seconds, rest in minutes).
- **Typing Companion Mode**: When you type, the animal plays above the cursor rather than covering the text you are reading, then returns after you stop typing.
- **Actions & Mood**: 16 actions plus spin-to-faint and tsundere ("嘴硬") interactions with a lightweight mood model.
- **Quips, Salary & Voice Tools**:
  - Custom quips separated by Return (falls back to 100 built-in lines when empty).
  - **Salary Calculator**: Enter monthly pay, work hours and workdays to compute hourly pay; optionally announce how much you've earned so far at every whole hour, rendered in the same bubble component.
  - **Voice & Daily Vocabulary**: TTS playback for text, salary and a daily randomized set of words (spoken in English + Chinese translation at random times each day).

---

## Build & Test

```bash
./scripts/build_macos_app.sh
./build/KaelCat.app/Contents/MacOS/KaelCat --test
./scripts/package_release.sh 1.3
```

CLI flags: `--studio`, `--desktop`, `--exit`, `--test`.

---

## Attribution & License

- Core 3D rasterization and motion architecture derived from **[miniongk/PawCursor](https://github.com/miniongk/PawCursor)** (`v2.3.0` MIT tag). Original code copyright `Copyright (c) 2026 miniongk` and the MIT license text are retained in [LICENSE](LICENSE).
- Original inspiration: [Bitan Paul's Cat Cursor](https://www.catcursor.space/).
- See [NOTICE.txt](NOTICE.txt) for details on excluded third-party designs and replaced audio samples.
- **Dual-track licensing**: Upstream MIT portions remain governed by [LICENSE](LICENSE) (including `Copyright (c) 2026 miniongk`); KaelCat's independently developed modules (yarn physics play, typing-companion behavior, salary & voice tools, quips, new Studio layout) and brand identity are distributed under the accompanying [EULA.txt](EULA.txt). `LICENSE`, `NOTICE.txt`, and `EULA.txt` are all bundled inside `Contents/Resources/` and accessible via buttons at the bottom of Studio's Settings tab. See [COMMERCIAL_GUIDE.md](COMMERCIAL_GUIDE.md) and the overseas launch guide [OVERSEAS_LAUNCH_GUIDE.md](OVERSEAS_LAUNCH_GUIDE.md). Full English terms are bundled as `EULA.en.txt`, `PRIVACY_POLICY.en.txt`, and `REFUND_POLICY.en.txt`, and published on the [English website](https://kaelzhang321.github.io/KaelCat/en/).
