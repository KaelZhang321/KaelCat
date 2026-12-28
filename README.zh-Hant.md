<div align="center">

<img src="docs/images/icon.png" width="88" alt="KaelCat for macOS"/>

# KaelCat for macOS 1.3

**85 款動物桌面夥伴、重力毛線球互動、打字陪伴上移到游標上方、薪資計算與每日單字朗讀。🐾**

原生 Swift + AppKit + CoreGraphics + CoreAudio · 約 6 MB · 零依賴 · 完全離線

[简体中文](README.md) · **繁體中文** · [English](README.en.md)

[🌐 官方主頁](https://kaelzhang321.github.io/KaelCat/) · [📦 Releases](https://github.com/KaelZhang321/KaelCat/releases)

<img src="docs/images/studio-animals.png" width="980" alt="KaelCat Studio 動物畫廊"/>

<sub>基於 <a href="https://github.com/miniongk/PawCursor">miniongk/PawCursor</a>（v2.3.0 標籤，MIT 程式碼許可）的 macOS 原生移植與商業清潔版，完整保留上游 MIT 署名。已徹底移除未獲授權的第三方角色、奶蛙造型與第三方 AI 生成音效。</sub>

</div>

---

## 安裝與重點功能

1. 從 [Releases](https://github.com/KaelZhang321/KaelCat/releases) 下載 `KaelCat-1.3-macOS-arm64.dmg`，將 `KaelCat.app` 拖入「應用程式」。
2. 首次啟動如被阻擋，請右鍵「打開」或執行 `xattr -dr com.apple.quarantine /Applications/KaelCat.app`。
3. 按 <kbd>Option</kbd> + <kbd>P</kbd> 呼出控制台，桌面夥伴完全滑鼠穿透。

- **85 款動物夥伴**：貓毛色、小貓熊、赤狐、柴犬、兔子、企鵝、浣熊、倉鼠、蛇、守宮、蛙、昆蟲、雪貂、鳥類等，支援 16 種動作、裝扮與心情值。
- **重力毛線球**：游標尾部連接具 2.5D 立體光照的毛線球，動物隨機主動追逐、飛撲與拍球，可調整玩耍秒數與休息分鐘數。
- **打字不擋字**：開啟輸入監控後，打字時動物自動浮到游標上方一段距離自己玩耍，停止輸入後回落。
- **語錄、薪資與語音**：自訂語錄以回車分隔；薪資計算器支援整點播報今日已賺金額；語音頁支援文字/薪資播報與每日隨機單字英中朗讀（可設每日單字數）。
- **固定簽名權限保留**：採用固定本機簽名憑證，更新版本後輸入監控權限不會重複失效。

## 建置與授權

```bash
./scripts/build_macos_app.sh
./build/KaelCat.app/Contents/MacOS/KaelCat --test
```

- 原程式碼遵循 [MIT License](LICENSE)，保留 `Copyright (c) 2026 miniongk` 署名；靈感源自 [Bitan Paul 的 Cat Cursor](https://www.catcursor.space/)。
- 第三方角色、奶蛙與第三方生成音效移除說明詳見 [NOTICE.txt](NOTICE.txt)。
- **雙軌授權**：上游 MIT 部分依 [LICENSE](LICENSE) 提供；KaelCat 獨立新寫的功能模組與品牌標識依 [EULA.txt](EULA.txt) 授權使用（完整英文正式版見 `EULA.en.txt` 與[英文官網](https://kaelzhang321.github.io/KaelCat/en/)）。App 內同時附帶 `LICENSE`、`NOTICE.txt`、`EULA.txt` 與英文法律文件，可在 Studio「設定」頁底部點擊按鈕直接檢視。
