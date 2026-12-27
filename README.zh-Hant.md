<div align="center">

<img src="docs/images/icon.png" width="88" alt="PawCursor for macOS"/>

# PawCursor for macOS 2.0

**把 3D 小貓、卜卜和五球請到你的 macOS 桌面。滑鼠一動，今天的加場就開始了。🐾💙**

純原生 Swift + AppKit + CoreGraphics + CoreAudio · 僅 6 MB · 零第三方相依 · 離線執行

[简体中文](README.md) · **繁體中文** · [English](README.en.md)

[🌐 官方主頁 (GitHub Pages)](https://kaelzhang321.github.io/PawCursor-macOS/) · [📦 下載 macOS Release](https://github.com/KaelZhang321/PawCursor-macOS/releases) · [🐱 看控制台](docs/images/studio-cat.png)

<img src="docs/images/studio-duo.png" width="980" alt="PawCursor for macOS Studio 雙寵預覽"/>

<sub>本專案為 <a href="https://github.com/miniongk/PawCursor">miniongk/PawCursor 2.0</a> 的 100% 原生 macOS 移植版。</sub>

</div>

## 快速開始

1. 前往 [Releases](https://github.com/KaelZhang321/PawCursor-macOS/releases) 下載 `PawCursor-2.1.0-macOS-arm64.dmg`（或 `.zip`）。
2. 將 `PawCursor.app` 拖入「應用程式」資料夾並啟動（若系統提示未驗證開發者，請右鍵選「打開」或執行 `xattr -dr com.apple.quarantine /Applications/PawCursor.app`）。
3. 按 <kbd>Option</kbd> + <kbd>P</kbd> 或點擊右上角選單列貓爪圖示開啟控制台。
4. 若想在切換其他視窗時仍能感應全局左右鍵與滾輪拍爪，請於「系統設定 → 隱私權與安全性 → 輔助使用 / 輸入監控」勾選 `PawCursor`。
5. 打字時小貓會自動移到滑鼠游標正上方約 88pt 處自己玩耍，不遮擋正在輸入的文字；鍵盤停下約 2.5 秒後回到游標旁（其他 App 前台時生效需開啟「輸入監控」權限）。

6. 小貓會不定時（約 35–80 秒一次）在頭頂冒出一個語錄氣泡，每次一句、約 4–6 秒後淡出；打字時自動讓位。可在 **Studio → 設定 → 小貓語錄** 開關，點「編輯語錄」以**每行一句（Enter 換行）**替換成自己的話，留空儲存或「恢復預設」還原內建 100 句。

## 從原始碼建置與測試

```bash
./scripts/build_macos_app.sh
./build/PawCursor.app/Contents/MacOS/PawCursor --test
open build/PawCursor.app
```

## 致謝與授權

- 移植自 **[miniongk/PawCursor 2.0](https://github.com/miniongk/PawCursor)**，靈感來自 **[Bitan Paul 的 Cat Cursor](https://www.catcursor.space/)**。
- 程式碼採用 [MIT 授權條款](LICENSE)；卜卜與五球之角色圖像與衍生素材不在 MIT 程式碼授權範圍內（詳見 [NOTICE.txt](NOTICE.txt)）。
