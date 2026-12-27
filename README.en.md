<div align="center">

<img src="docs/images/icon.png" width="88" alt="PawCursor for macOS"/>

# PawCursor for macOS 2.0

**Bring a 3D kitten, Bubu and five bouncing balls to your macOS desktop. Move your mouse to start the show. 🐾💙**

100% Native Swift + AppKit + CoreGraphics + CoreAudio · ~6 MB · Zero Dependencies · Offline

[简体中文](README.md) · [繁體中文](README.zh-Hant.md) · **English**

[🌐 Homepage (GitHub Pages)](https://kaelzhang321.github.io/PawCursor-macOS/) · [📦 Download macOS Release](https://github.com/KaelZhang321/PawCursor-macOS/releases) · [🐱 See Studio](docs/images/studio-cat-en.png) · [💬 Issues](https://github.com/KaelZhang321/PawCursor-macOS/issues)

<img src="docs/images/studio-duo-en.png" width="980" alt="PawCursor for macOS Studio in Duo mode: live 60fps preview of Siamese kitten and classic orange Bubu on the left, interactive controls on the right."/>

<sub>A 100% native macOS port of <a href="https://github.com/miniongk/PawCursor">miniongk/PawCursor 2.0</a> — featuring the volumetric 3D kitten, 41 figurines, Duo chase, toy cursors, and 5-language Studio.</sub>

</div>

---

## Take Your Seat

**macOS 13.0+ (Apple Silicon)** · Standalone Native App (~6 MB) · Fully Offline

1. Download `PawCursor-2.1.0-macOS-arm64.dmg` (or `.zip`) from [Releases](https://github.com/KaelZhang321/PawCursor-macOS/releases).
2. Drag `PawCursor.app` into **Applications** and open it.
   > For ad-hoc signed builds, if macOS warns about an unidentified developer on first launch, right-click `PawCursor.app` → **Open**, or run `xattr -dr com.apple.quarantine /Applications/PawCursor.app`.
3. Press <kbd>Option</kbd> + <kbd>P</kbd> (or click the paw icon in the macOS menu bar) to toggle **PawCursor Studio**.
4. Pick a companion under **Partners**, try it in the 60fps stage on the left, then press <kbd>Enter</kbd> or click **Use on desktop**. Press <kbd>Esc</kbd> to keep your current companion.

On the desktop, clicks pass straight through the overlay to apps underneath.

> **Global click & scroll permissions**: Mouse tracking and the <kbd>Option</kbd> + <kbd>P</kbd> hotkey work immediately with **zero permissions**. To enable paw swats and rolls when other apps are focused, grant `PawCursor` access in **System Settings → Privacy & Security → Accessibility / Input Monitoring**.

---

## Who’s Joining You Today?

| Companion | Highlights | Preview |
| --- | --- | --- |
| **[Cats](docs/images/studio-cat-en.png)**<br>12 coats × 16 actions | Real-time 3D skeletal IK + CPU volumetric fur rasterizer. Left/right/middle click to swat, pet the head to purr, plus face wash, kneading, pounce & triple swat. | <img src="docs/images/studio-cat-en.png" width="260" alt="12 cat coats"/> |
| **[Bubu](docs/images/studio-bubu-en.png)**<br>23 looks | Lathed 3D-lit volumetric figurine engine. Pick classic orange Bubu for the landing grin, starry eyes on cheer, and hearts on right-click. | <img src="docs/images/studio-bubu-en.png" width="260" alt="23 Bubu looks"/> |
| **[Balls](docs/images/studio-five-en.png)**<br>15 + 1 | Choose any of 15 solo designs or put all five together for a middle-click relay wave across your screen. | <img src="docs/images/studio-five-en.png" width="260" alt="All five balls"/> |
| **[Duo](docs/images/studio-duo-en.png)**<br>Siamese × Bubu | Bubu hops, the Siamese kitten chases, and Bubu vaults cleanly over the kitten’s head on reversals. | <img src="docs/images/studio-duo-en.png" width="260" alt="Duo mode"/> |

---

## Native macOS Engineering

- **Ultra-lightweight**: Compiled arm64 Swift binary + all assets in a single **6.0 MB** `.app` (~50 MB RAM).
- **Retina HiDPI & Multi-Monitor**: Renders natively at display `backingScaleFactor` across multi-monitor macOS desktops.
- **Screen Sharing Privacy**: Uses native `NSWindow.sharingType = .none` to stay invisible during screenshots and video calls.
- **SIP-Safe Toy Cursors & Laser Trail**: Procedural Laser Dot, Dried Fish, Yarn Ball, Feather Wand, Toy Mouse, and custom PNG/ICNS import rendered via a zero-latency click-through cursor overlay + native `NSCursor` inside Studio.
- **Typing Companion Mode**: While you type in any app, the kitten hops to a spot straight above the mouse cursor (~88 pt) and plays by itself (face wash, kneading, butterfly batting, stretch, spins…), so the text line you are editing stays clear. It returns to the cursor about 2.5 s after the keyboard goes idle. Global keyboard activity needs `PawCursor` enabled under System Settings → Privacy & Security → Input Monitoring.
- **Random Quip Bubbles**: Every 35–80 seconds or so the kitten pops a thought balloon above its head with one snarky line, holds it for 4–6 seconds, then fades it out — and it steps aside while you type so the text line stays clear. Toggle it under **Studio → Settings → Cat quips**, or click **Edit quips** and type your own, **one phrase per line (press Return to separate)**; save an empty list or hit **Restore defaults** to bring back the built-in 100 lines. Custom lines live in `~/Library/Application Support/PawCursorFusion/quips.txt`.
- **5 Languages & Auto Dark Mode**: Simplified Chinese, Traditional Chinese, English, Japanese, and Korean; follows macOS Light/Dark appearance automatically.

---

## Building & Self-Testing on macOS

Requires macOS 13.0+ and Xcode Command Line Tools (Swift 5.9+):

```bash
./scripts/build_macos_app.sh
./build/PawCursor.app/Contents/MacOS/PawCursor --test
open build/PawCursor.app
```

CLI flags: `--studio`, `--desktop`, `--exit`, `--test`.

---

## Credits & License

- Native macOS port of **[miniongk/PawCursor 2.0](https://github.com/miniongk/PawCursor)**. Huge thanks to miniongk for the original architecture and artwork pipeline.
- Originally inspired by **[Bitan Paul’s Cat Cursor](https://www.catcursor.space/)**.
- Source code is licensed under the **[MIT License](LICENSE)**. Per upstream [NOTICE.txt](NOTICE.txt), the Bubu and five-ball character designs, artwork, logos, and derived images are excluded from the MIT code license and remain the property of their respective rights holders.
