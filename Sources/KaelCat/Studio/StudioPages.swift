import Foundation
import CoreGraphics

extension StudioWindow {
    func gallery(_ g: CGContext) {
        // Only animal companions (cats, red pandas, and all new animal species) are offered.
        family = 0
        let banner = Self.r(Self.rx, 138, Self.rw, 33)
        Self.fillRound(g, banner, 10, soft, line, 1)
        Self.dot(g, banner.minX + 18, banner.midY, 4.2, accent)
        write(g, t("全部动物", "All animals"), Self.r(banner.minX + 30, banner.minY, 260, 33), 13.5, accentInk, bold: true, left: true)
        write(g, "\(AnimalBook.companionCount) " + t("款", "choices"), Self.r(banner.maxX - 120, banner.minY, 108, 33), 12, muted, bold: false, left: false)

        let editing = editingLook
        if editing {
            btn(g, Self.r(Self.rx, 181, 86, 30), "‹   " + t("返回", "Back"), "lookBack", 0, on: false, size: 12.5)
            write(g, t("装扮", "Style") + "  ·  " + words.name(selection), Self.r(Self.rx + 96, 181, 441, 32), 14, ink, bold: true, left: true)
        } else {
            write(g, loc.coatSection, Self.r(Self.rx, 181, 241, 32), 14, ink, bold: true, left: true)
            let pages = max(1, (filteredIds().count + 14) / 15)
            if pages > 1 {
                btn(g, Self.r(Self.rx + 246, 182, 30, 28), "‹", "pagePrev", 0, on: false, size: 17, enabled: page > 0)
                write(g, "\(min(max(0, page), pages - 1) + 1) / \(pages)", Self.r(Self.rx + 278, 182, 56, 27), 12.5, muted, bold: true)
                btn(g, Self.r(Self.rx + 336, 182, 30, 28), "›", "pageNext", 0, on: false, size: 17, enabled: page < pages - 1)
            }
            btn(g, Self.r(Self.rx + 370, 182, 88, 28), loc.randomCoat, "random", 0, on: false, size: 12)
            btn(g, Self.r(Self.rx + 464, 182, 85, 28), t("装扮 ›", "Style ›"), "lookEdit", 0, on: false, size: 12)
        }
        if editingLook {
            lookEditor(g, selection.id)
        } else {
            groupBar(g)
            grid(g, columns: 5, top: 268, height: 94, gap: 7)
        }

        divider(g, Self.rx, 579, Self.rx + Self.rw)
        write(g, words.label, Self.r(Self.rx, 589, 54, 38), 13, muted, bold: true, left: true)
        bar(g, Self.r(Self.rx + 48, 589, 226, 38), loc.sizes, selection.size, "size", 12.5)
        write(g, words.catCursor, Self.r(Self.rx + 284, 589, 265, 38), 11.5, muted)
    }

    func groupBar(_ g: CGContext) {
        let groups = AnimalBook.companionGroups
        let labels = [t("全部", "All")] + groups.map { current.lang <= 1 ? $0.zh : $0.en }
        let gap: CGFloat = 5
        let perRow = 8
        let w = (Self.rw - CGFloat(perRow - 1) * gap) / CGFloat(perRow)
        let active = groupFilter + 1
        for (i, label) in labels.enumerated() {
            let row = i / perRow, col = i % perRow
            let rect = Self.r(Self.rx + CGFloat(col) * (w + gap), 218 + CGFloat(row) * 24, w, 21)
            let on = i == active
            let hover = isHover("groupPick", i)
            Self.fillRound(g, rect, 7, on ? peach : (hover ? panel : soft), on || hover ? accent : line, on ? 1.4 : 0.8)
            write(g, label, rect, 10.5, on ? accentInk : muted, bold: on)
            addZone(rect, "groupPick", i)
        }
    }

    func grid(_ g: CGContext, columns: Int, top: CGFloat, height: CGFloat, gap: CGFloat) {
        let gallery = filteredIds()
        let pages = max(1, (gallery.count + 14) / 15)
        let safePage = max(0, min(page, pages - 1))
        let start = safePage * 15
        let shown = max(0, min(15, gallery.count - start))
        for i in 0..<shown {
            let across = min(columns, shown - i + i % columns)
            let width = (Self.rw - CGFloat(across - 1) * gap) / CGFloat(across)
            let cellId = gallery[start + i]
            var card = selection
            card.id = cellId
            let selected = selection.id == card.id
            let hover = isHover("role", card.id)
            let tile = Self.r(
                Self.rx + CGFloat(i % columns) * (width + gap),
                top + CGFloat(i / columns) * (height + gap),
                width,
                height
            )
            Self.fillRound(g, tile, 13, (selected || hover) ? peach : soft, (selected || hover) ? accent : line, selected ? 1.75 : 1.0)
            let cx = tile.minX + width * 0.5
            portrait(g, card.id, Self.r(cx - 40, tile.minY + 1, 80, 80))
            write(
                g,
                words.name(card),
                Self.r(tile.minX + 4, tile.maxY - 30, width - 8, 23),
                12,
                selected ? accentInk : ink,
                bold: selected
            )
            if selected {
                check(g, tile.maxX - 15, tile.minY + 15)
            }
            addZone(tile, "role", card.id)
        }
    }

    func flag(_ g: CGContext, _ y: CGFloat, _ label: String, _ tag: String, _ on: Bool) {
        let row = Self.r(Self.rx, y, Self.rw, 46)
        let hover = isHover(tag, 0)
        Self.fillRound(g, row, 12, hover ? peach : soft, hover ? accent : line, 1)
        write(g, label, Self.r(Self.rx + 14, y, Self.rw - 80, 46), 13, ink, bold: false, left: true)
        let x = Self.rx + Self.rw - 58
        Self.fillRound(g, Self.r(x, y + 12, 42, 22), 11, on ? accent : Self.c(dark ? 0x4b5260 : 0xd2d5dc), .clear, 0)
        Self.dot(g, x + (on ? 31 : 11), y + 23, 8, .white)
        addZone(row, tag, 0)
    }

    func flagW(_ g: CGContext, _ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ label: String, _ tag: String, _ on: Bool) {
        let row = Self.r(x, y, w, 40)
        let hover = isHover(tag, 0)
        Self.fillRound(g, row, 11, hover ? peach : soft, hover ? accent : line, 1)
        write(g, label, Self.r(x + 12, y, w - 64, 40), 12.5, ink, bold: false, left: true)
        let tx = x + w - 52
        Self.fillRound(g, Self.r(tx, y + 10, 40, 21), 10.5, on ? accent : Self.c(dark ? 0x4b5260 : 0xd2d5dc), .clear, 0)
        Self.dot(g, tx + (on ? 29 : 11), y + 20.5, 7.5, .white)
        addZone(row, tag, 0)
    }

    func toys(_ g: CGContext) {
        write(g, loc.cursorSection, Self.r(Self.rx, 142, Self.rw, 34), 15, ink, bold: true, left: true)
        write(g, words.catCursor, Self.r(Self.rx, 173, Self.rw, 24), 12.5, muted, bold: false, left: true)
        for i in 0..<8 {
            let box = Self.r(Self.rx + CGFloat((i % 2) * 280), CGFloat(201 + (i / 2) * 52), 269, 45)
            let isImport = i == 7
            let selected = current.cursorToy == i
            let tag = isImport ? "cursorImport" : "cursor"
            let index = isImport ? 0 : i
            let hover = isHover(tag, index)
            Self.fillRound(
                g,
                box,
                12,
                (selected || hover) ? peach : (isImport ? panel : soft),
                (selected || hover) ? accent : line,
                selected ? 1.6 : 1.0
            )
            let icon = Self.r(box.minX + 12, box.minY + 8, 29, 29)
            if !isImport {
                CursorToys.drawToyIcon(in: g, rect: icon, toyId: i, darkBg: dark, customThumb: customThumb)
            } else {
                write(g, "+", icon, 21, accentInk, bold: true)
            }
            var title = isImport ? loc.cursorImport : (i < loc.cursors.count ? loc.cursors[i] : "")
            if i == CursorToys.custom && !current.customCursorPath.isEmpty {
                let stem = URL(fileURLWithPath: current.customCursorPath).deletingPathExtension().lastPathComponent
                if !stem.isEmpty { title = stem }
            }
            write(g, title, Self.r(box.minX + 53, box.minY, box.width - 82, 45), 13, selected ? accentInk : ink, bold: true, left: true)
            if selected {
                check(g, box.maxX - 19, box.minY + 24)
            }
            addZone(box, tag, index)
        }
        flagW(g, Self.rx, 411, 270, t("指针牵引毛线球", "Yarn ball on string"), "yarnString", current.yarnString)
        flagW(g, Self.rx + 281, 411, 268, loc.yarnLabel, "yarn", current.yarn)
        flagW(g, Self.rx, 456, 270, loc.laserTrailLabel, "laserTrail", current.laserTrail)
        flagW(g, Self.rx + 281, 456, 268, loc.toyReactionLabel, "toyReaction", current.toyReaction)
        write(g, t("毛线球互动", "Ball pace"), Self.r(Self.rx, 502, 104, 34), 13, ink, bold: true, left: true)
        bar(g, Self.r(Self.rx + 104, 500, Self.rw - 104, 34), [t("安静", "Calm"), t("适中", "Medium"), t("活泼", "Lively"), t("自定义", "Custom")], current.yarnPace, "yarnPace", 12.5)
        write(g, t("休息分钟", "Rest min"), Self.r(Self.rx, 543, 104, 34), 13, ink, bold: true, left: true)
        let restLabels = YarnPlayController.restMinutesChoices.map { langIsZh() ? "\(Int($0)) 分钟" : "\(Int($0)) min" }
        bar(g, Self.r(Self.rx + 104, 541, Self.rw - 104, 34), restLabels, current.yarnPace == 3 ? current.yarnRestChoice : -1, "yarnRest", 12.5)
        write(g, current.yarnPace == 3 ? t("自定义模式：玩耍 2.5–5.5 秒，休息约所选分钟数 ±15%。", "Custom: 2.5–5.5s play, chosen rest ±15%.") : loc.cursorSafeNote,
              Self.r(Self.rx, 583, Self.rw, 24), 11, muted, bold: false, left: true)
    }

    func gestureCard(_ g: CGContext, _ i: Int, _ title: String, _ key: Int, _ top: CGFloat, _ height: CGFloat) {
        let box = Self.r(Self.rx + CGFloat((i % 2) * 280), top + CGFloat(i / 2) * (height + 9), 269, height)
        let tag = family == 0 ? "cat" : "move"
        let hover = isHover(tag, key)
        Self.fillRound(g, box, 12, hover ? peach : soft, hover ? accent : line, 1)
        let pill = Self.r(box.minX + 11, box.minY + height * 0.5 - 13, 74, 26)
        Self.fillRound(g, pill, 8, panel, .clear, 0)
        write(g, i < words.keys.count ? words.keys[i] : "", pill, 11.5, muted, bold: true)
        write(g, title, Self.r(box.minX + 89, box.minY, 175, height), 13, hover ? accentInk : ink, bold: true)
        addZone(box, tag, key)
    }

    func actions(_ g: CGContext) {
        write(g, words.mouse + "    ·    " + words.name(selection), Self.r(Self.rx, 140, Self.rw, 36), 15, ink, bold: true, left: true)
        for i in 0..<4 {
            let key = 4 + i
            gestureCard(g, i, petAction(key), key, 184, 60)
        }
        write(g, words.gestures, Self.r(Self.rx, 327, Self.rw, 32), 14, ink, bold: true, left: true)
        let moves = [0, 1, 2, 3, 8, 9, 10, 11, 12]
        for i in 0..<moves.count {
            let key = moves[i]
            btn(
                g,
                Self.r(Self.rx + CGFloat((i % 3) * 186), CGFloat(358 + (i / 3) * 58), 176, 50),
                key == 12 ? loc.quickChips[2] : petAction(key),
                "cat",
                key,
                on: false,
                size: 13
            )
        }
        flagW(g, Self.rx, 534, 270, t("鼠标转圈/嘴硬互动", "Spin & tsundere"), "tsundere", current.tsundereEnabled)
        btn(g, Self.r(Self.rx + 281, 534, 130, 38), t("试演晕倒", "Faint demo"), "previewDizzy", 0, on: false, size: 12)
        btn(g, Self.r(Self.rx + 419, 534, 130, 38), t("试演傲娇", "Humph demo"), "previewHumph", 0, on: false, size: 12)
        divider(g, Self.rx, 582, Self.rx + Self.rw)
        write(g, words.stageOnly, Self.r(Self.rx, 593, Self.rw, 31), 12.5, muted, bold: false, left: true)
    }

    func companionPage(_ g: CGContext) {
        let ql = Quips.labels(current.lang)
        write(g, ql.section, Self.r(Self.rx, 136, Self.rw, 26), 14.5, ink, bold: true, left: true)
        write(g, t("词库", "Pack"), Self.r(Self.rx, 165, 88, 32), 13, ink, bold: true, left: true)
        bar(g, Self.r(Self.rx + 88, 164, Self.rw - 88, 32), [t("吐槽100句", "Roast 100"), t("温柔治愈", "Gentle"), t("英语短句", "English"), t("自定义", "Custom")], current.quipPreset, "quipPreset", 12)
        write(g, t("触发方式", "Trigger"), Self.r(Self.rx, 205, 88, 32), 13, ink, bold: true, left: true)
        bar(g, Self.r(Self.rx + 88, 204, Self.rw - 88, 32), [t("不定时", "Random"), t("按回车", "On Return"), t("点小猫", "On Click")], current.quipTrigger, "quipTrigger", 12)
        write(g, t("防刷屏冷却", "Cooldown"), Self.r(Self.rx, 245, 88, 32), 13, ink, bold: true, left: true)
        bar(g, Self.r(Self.rx + 88, 244, Self.rw - 88, 32), [t("15秒", "15s"), t("30秒", "30s"), t("60秒", "60s"), t("2分钟", "2 min")], current.quipCooldown, "quipCooldown", 12)
        flagW(g, Self.rx, 290, 270, t("语录气泡开关", "Quip bubbles"), "quips", current.quipsEnabled)
        btn(g, Self.r(Self.rx + 281, 290, 268, 38), "\(ql.edit) · \(current.quipCount) \(ql.countUnit)", "editQuips", 0, on: false, size: 12.5)

        divider(g, Self.rx, 338, Self.rx + Self.rw)
        write(g, t("健康提醒牌", "Health reminder"), Self.r(Self.rx, 345, Self.rw, 26), 14.5, ink, bold: true, left: true)
        flagW(g, Self.rx, 376, 270, t("久坐/喝水提醒", "Sedentary / water"), "reminderEnabled", current.reminderEnabled)
        btn(g, Self.r(Self.rx + 281, 376, 268, 38), t("自定义提醒文字 ›", "Edit text ›"), "editReminder", 0, on: false, size: 12.5)
        write(g, t("提醒间隔", "Interval"), Self.r(Self.rx, 421, 104, 34), 13, ink, bold: true, left: true)
        let opts = [HealthReminders.intervalLabel(0, lang: current.lang), HealthReminders.intervalLabel(1, lang: current.lang),
                    HealthReminders.intervalLabel(2, lang: current.lang), HealthReminders.intervalLabel(3, lang: current.lang)]
        bar(g, Self.r(Self.rx + 104, 420, Self.rw - 104, 34), opts, current.reminderIntervalIndex, "reminderInterval", 12)
        let preview = String((current.reminderPreview.isEmpty ? HealthReminders.defaultLines[0] : current.reminderPreview).prefix(22))
        write(g, t("提醒内容：", "Now: ") + preview, Self.r(Self.rx, 459, Self.rw - 156, 28), 12, muted, bold: false, left: true)
        btn(g, Self.r(Self.rx + Self.rw - 144, 458, 144, 30), t("立即试发一条", "Send now"), "remindNow", 0, on: true, size: 12)
        write(g, t("到点自动弹牌提醒；打字中会延后，避免挡住文字。", "Pops up on schedule and defers while typing."), Self.r(Self.rx, 491, Self.rw, 22), 11.5, muted, bold: false, left: true)

        divider(g, Self.rx, 520, Self.rx + Self.rw)
        write(g, t("轻量心情", "Light mood"), Self.r(Self.rx, 528, 140, 26), 14.5, ink, bold: true, left: true)
        write(g, current.moodLabel.isEmpty ? t("心情：平静舒服", "Mood: content") : current.moodLabel,
              Self.r(Self.rx + 135, 528, Self.rw - 135, 26), 12.5, accentInk, bold: true, left: true)
        flagW(g, Self.rx, 560, 244, t("心情陪伴", "Mood mode"), "moodEnabled", current.moodEnabled)
        write(g, t("抚摸玩耍会开心，久不理会打盹", "Pet/play lifts mood; neglect naps"), Self.r(Self.rx + 256, 562, Self.rw - 256, 36), 11.5, muted, bold: false, left: true)
    }

    func permissionBanner(_ g: CGContext) {
        guard current.keyPermIssue != 0 else { return }
        let rect = Self.r(36, 322, 338, 38)
        g.saveGState()
        g.setShadow(offset: CGSize(width: 0, height: 2), blur: 6, color: ARGBColor(argb: 0x33000000).cgColor)
        Self.fillRound(g, rect, 11, ARGBColor(argb: 0xfffff3e0), ARGBColor(argb: 0xffe59a3d), 1.2)
        g.restoreGState()
        Self.dot(g, rect.minX + 16, rect.midY, 4.5, warning)
        let msg = current.keyPermIssue == 1
            ? t("未开启输入监控，打字陪伴不可用", "Input Monitoring off")
            : t("已授权但未连上，需关开权限开关", "Granted but stale · toggle off/on")
        write(g, msg, Self.r(rect.minX + 26, rect.minY, 224, rect.height), 11.5, ink, bold: true, left: true)
        btn(g, Self.r(rect.maxX - 84, rect.minY + 5, 78, 28), t("去开启", "Open"), "keyPermFix", 0, on: true, size: 11.5)
    }


    func options(_ g: CGContext) {
        // Page header
        write(g, t("设置", "Settings"), Self.r(Self.rx, 132, Self.rw - 180, 30), 16, ink, bold: true, left: true)
        btn(g, Self.r(Self.rx + 389, 132, 160, 32), book.muted ? words.soundOn : words.muteAll, "mute", 0, on: book.muted, size: 12)
        write(g, t("声音、桌面交互、打字陪伴、更新与语言偏好", "Audio, behavior, typing companion, updates & language"),
              Self.r(Self.rx, 158, Self.rw, 20), 11.5, muted, left: true)

        // Group 1: audio card
        Self.fillRound(g, Self.r(Self.rx - 8, 182, Self.rw + 16, 80), 14, soft, line, 1)
        write(g, t("伙伴音量", "Companion volume") + "  ·  " + t("动物", "Animals"),
              Self.r(Self.rx + 8, 188, Self.rw - 16, 20), 12.5, ink, bold: true, left: true)
        bar(g, Self.r(Self.rx, 210, Self.rw, 34), [loc.mute, "15%", "35%", "65%", "100%"], book.levels[family], "vol", 12)
        write(g, words.soundTip, Self.r(Self.rx, 246, Self.rw, 18), 10.5, muted, left: true)

        // Group 2: desktop behavior card
        Self.fillRound(g, Self.r(Self.rx - 8, 268, Self.rw + 16, 136), 14, soft, line, 1)
        flagW(g, Self.rx, 272, 270, t("打字陪伴", "Typing companion"), "typingCompanion", current.typingCompanion)
        flagW(g, Self.rx + 281, 272, 268, t("减少动态", "Reduce motion"), "reduceMotion", current.reduceMotion)
        flagW(g, Self.rx, 314, 268, t("身体描边", "Body outline"), "bodyOutline", current.bodyOutline)
        flagW(g, Self.rx + 281, 314, 268, t("智能避让", "Smart space"), "smartSpace", current.smartSpace)
        flagW(g, Self.rx, 356, 268, words.privacy, "captureHide", current.hideFromCapture)
        write(g, t("模式与防干扰在「模式」页", "Modes & guards in Modes tab"),
              Self.r(Self.rx + 281, 356, 268, 40), 11, muted, left: false)

        // Typing companion distance row
        write(g, t("打字距离", "Typing dist"), Self.r(Self.rx, 410, 108, 30), 12, ink, bold: true, left: true)
        bar(g, Self.r(Self.rx + 110, 410, Self.rw - 110, 30),
            [t("贴近", "Close"), t("适中", "Medium"), t("稍远", "Far")], current.typingDistance, "typingDistance", 11.5)

        // Language section
        write(g, loc.languageSection, Self.r(Self.rx, 448, Self.rw, 20), 12, ink, bold: true, left: true)
        bar(g, Self.r(Self.rx, 470, Self.rw, 32), AppLocale.nativeNames, current.lang, "lang", 11.5)

        // Software update row (KaelCat's own GitHub Releases only; never auto-downloads).
        flagW(g, Self.rx, 508, 184, t("每日检查更新", "Auto updates"), "autoUpdate", current.autoCheckUpdates)
        btn(g, Self.r(Self.rx + 192, 512, 108, 32), t("立即检查", "Check now"), "checkUpdate", 0, on: false, size: 12)
        btn(g, Self.r(Self.rx + 308, 512, 96, 32), t("更新页面", "Releases"), "openUpdate", 0, on: false, size: 12)
        let statusText = current.updateStatus.isEmpty
            ? (t("当前 ", "Now ") + (Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.3"))
            : current.updateStatus
        write(g, String(statusText.prefix(22)), Self.r(Self.rx + 412, 508, Self.rw - 412, 36), 10.5,
              current.updateAvailable ? accentInk : muted, bold: current.updateAvailable, left: true)

        // Footer brand version + quit button
        Self.fillRound(g, Self.r(Self.rx, 572, 26, 26), 7, accent, .clear, 0)
        Self.drawPawIcon(g, Self.rx + 13, 585, .white, 1.05)
        let ver = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.3"
        write(g, "KaelCat \(ver)", Self.r(Self.rx + 32, 570, 108, 30), 12.5, ink, bold: true, left: true)
        write(g, words.hotkeyHint, Self.r(Self.rx, 608, Self.rw - 10, 20), 10.5, muted, left: true)
        let mitBtn = Self.r(Self.rx + 142, 568, 114, 34)
        let mitHover = isHover("openLicense", 0)
        Self.fillRound(g, mitBtn, 10, mitHover ? peach : soft, mitHover ? accent : line, 1)
        write(g, t("开源许可 MIT", "Open Source MIT"), mitBtn, 11.5, ink, bold: true)
        addZone(mitBtn, "openLicense", 0)
        let eulaBtn = Self.r(Self.rx + 264, 568, 118, 34)
        let eulaHover = isHover("openLicense", 1)
        Self.fillRound(g, eulaBtn, 10, eulaHover ? peach : soft, eulaHover ? accent : line, 1)
        write(g, t("商业授权协议", "Commercial EULA"), eulaBtn, 11.5, ink, bold: true)
        addZone(eulaBtn, "openLicense", 1)
        let exit = Self.r(Self.rx + 392, 568, 157, 34)
        Self.fillRound(g, exit, 10, isHover("quit", 0) ? peach : soft, isHover("quit", 0) ? warning : line, 1)
        write(g, loc.quit, exit, 12.5, warning, bold: true)
        addZone(exit, "quit", 0)
    }

    func followPage(_ g: CGContext) {
        family = 0
        let spot = selection.spot
        write(g, t("陪伴方式与防干扰", "Companion mode & pointer comfort"), Self.r(Self.rx, 134, Self.rw, 24), 15, ink, bold: true, left: true)
        write(g, t("切换陪伴方式立即对桌面生效；已移除的伙伴不会恢复", "Mode changes apply to the desktop immediately"),
              Self.r(Self.rx, 160, Self.rw, 20), 11.5, muted, left: true)

        write(g, t("陪伴方式", "Follow mode"), Self.r(Self.rx, 188, Self.rw, 20), 12.5, ink, bold: true, left: true)
        let modeLabels = [t("经典跟随", "Classic"), t("贴身互动", "Playful"), t("智能陪伴", "Smart"), t("自由定位", "Custom pin")]
        let modeIdx: Int = spot == Partner.spotClassic ? 0 : (spot == Partner.spotPlayful ? 1 : (spot == Partner.spotSmart ? 2 : (spot == Partner.spotCustom ? 3 : -1)))
        bar(g, Self.r(Self.rx, 210, Self.rw, 36), modeLabels, modeIdx, "spotMode", 12.5)

        write(g, t("四角固定", "Screen corners"), Self.r(Self.rx, 256, Self.rw, 20), 12.5, ink, bold: true, left: true)
        let cornerLabels = [t("左上角", "Top-left"), t("右上角", "Top-right"), t("左下角", "Bottom-left"), t("右下角", "Bottom-right")]
        let cornerIdx = (spot >= 0 && spot <= 3) ? spot : -1
        bar(g, Self.r(Self.rx, 278, Self.rw, 36), cornerLabels, cornerIdx, "spotCorner", 12.5)

        btn(g, Self.r(Self.rx, 326, 186, 34), t("3 秒后鼠标取点", "Pin after 3s"), "spotPick", 0, on: spot == Partner.spotCustom, size: 12)
        write(g, t("当前：", "Now: ") + selection.modeLabel(lang: current.lang),
              Self.r(Self.rx + 196, 326, Self.rw - 196, 34), 11.5, accentInk, bold: true, left: true)
        write(g, t("经典跟随：更贴近光标跑、急转弯自动减速，停稳后朝向屏幕内侧。", "Classic hugs closer, brakes into turns and faces open space at rest."),
              Self.r(Self.rx, 364, Self.rw, 20), 11, muted, left: true)

        divider(g, Self.rx, 390, Self.rx + Self.rw)
        write(g, t("防干扰设置", "Pointer comfort"), Self.r(Self.rx, 400, Self.rw, 24), 14.5, ink, bold: true, left: true)
        write(g, t("只读取系统光标图标形状（不读文字内容），不需要屏幕录制权限。", "Reads cursor icon shape only — never text content or screen recording."),
              Self.r(Self.rx, 425, Self.rw, 20), 11, muted, left: true)

        write(g, t("文字/十字光标", "Text / crosshair"), Self.r(Self.rx, 454, 120, 32), 12, ink, bold: true, left: true)
        bar(g, Self.r(Self.rx + 122, 454, Self.rw - 122, 32),
            [t("暂时隐藏", "Hide"), t("让开一步", "Give way"), t("继续跟随", "Follow")],
            max(0, min(2, current.textPolicy)), "textPolicy", 12)

        let thirdW = (Self.rw - 16) / 3
        flagW(g, Self.rx, 498, thirdW, t("指针避让", "Keep clear"), "pointerKeepClear", current.pointerKeepClear)
        flagW(g, Self.rx + thirdW + 8, 498, thirdW, t("拖选保护", "Drag guard"), "pointerDragGuard", current.pointerDragGuard)
        flagW(g, Self.rx + (thirdW + 8) * 2, 498, thirdW, t("点击标记", "Click mark"), "clickMark", current.clickMark)

        write(g, t("指针避让：让开时身体与光标尖留出安全间距，不替换成系统光标。", "Keep clear leaves space around the cursor tip without replacing the OS cursor."),
              Self.r(Self.rx, 546, Self.rw, 22), 11, muted, left: true)
        write(g, t("你的「不在鼠标正下方」与「打字上移玩耍」规则在所有模式下继续生效。", "Your above-cursor & typing-play rules stay active in every mode."),
              Self.r(Self.rx, 570, Self.rw, 22), 11, muted, left: true)
    }

    // MARK: - Look editor (2.3 parity: markings, colours, headwear & neckwear)


    static let swatches: [UInt32] = [
        0xfffcf4, 0xefdabc, 0xd79d69, 0xb96738, 0x794c3a, 0x453034, 0xa6a6ae, 0x576272, 0x292436,
        0xffc663, 0xcb453c, 0xf6909e, 0x9b75c2, 0x506eb8, 0x77bfd6, 0x238778, 0x87a65b, 0xa6dbbf
    ]

    private func langIsZh() -> Bool { current.lang <= 1 }

    func t(_ zh: String, _ en: String) -> String {
        return current.lang <= 1 ? zh : en
    }

    func printLabel(_ p: PrintType) -> String {
        switch p {
        case .natural: return t("原色", "Natural")
        case .blaze: return t("流星", "Blaze")
        case .tips: return t("尾尖", "Tips")
        case .saddle: return t("鞍斑", "Saddle")
        case .splash: return t("泼墨", "Splash")
        case .socks: return t("白袜", "Socks")
        case .freckles: return t("雀斑", "Freckles")
        case .domino: return t("面具", "Domino")
        case .cap: return t("小帽", "Cap")
        case .cheeks: return t("腮红", "Cheeks")
        case .bib: return t("围兜", "Bib")
        case .ring: return t("环纹", "Ring")
        case .belt: return t("腰带", "Belt")
        case .dapple: return t("花斑", "Dapple")
        case .brows: return t("眉纹", "Brows")
        case .wingmark: return t("翼纹", "Wing mark")
        }
    }

    func partLabel(_ i: Int) -> String {
        switch i {
        case 0: return t("主色", "Coat")
        case 1: return t("胸腹", "Chest")
        case 2: return t("花纹", "Marks")
        case 3: return t("眼睛", "Eyes")
        case 4: return t("爪子", "Paws")
        case 5: return t("尾巴", "Tail")
        case 6: return t("头饰", "Head")
        case 7: return t("颈饰", "Neck")
        default: return t("贴花", "Print")
        }
    }

    func lookEditor(_ g: CGContext, _ id: Int) {
        Outfits.ensureSize()
        guard id >= 0, id < draftLooks.count || id < Outfits.saved.count else { return }
        let look = draftLook(for: id)
        let tabs = [t("花色", "Markings"), t("配件", "Accessories"), t("还原", "Reset")]
        bar(g, Self.r(Self.rx, 220, Self.rw, 36), tabs, lookTab == 2 ? -1 : lookTab, "lookTab", 13)

        if lookTab == 2 {
            Self.fillRound(g, Self.r(Self.rx, 270, Self.rw, 246), 12, soft, line, 1)
            write(g, t("将当前动物外观恢复为出厂默认搭配", "Restore factory outfit for this companion"),
                  Self.r(Self.rx + 20, 288, Self.rw - 40, 26), 14, ink, bold: true, left: true)
            write(g, t("重置只会修改草稿，点下方「保存搭配」后才会应用到桌面并保存。",
                       "Reset only edits the draft. Click Save look below to apply to the desktop."),
                  Self.r(Self.rx + 20, 322, Self.rw - 40, 24), 12, muted, left: true)
            write(g, t("在按保存前，随时可以点「撤销」回到之前的修改。",
                       "You can Undo any time before saving."),
                  Self.r(Self.rx + 20, 348, Self.rw - 40, 24), 12, muted, left: true)
            btn(g, Self.r(Self.rx + 20, 396, 228, 40), t("重置为默认搭配", "Reset to default"), "lookResetDraft", 0, on: true, size: 12.5)
            drawLookDraftBar(g)
            return
        }

        if lookTab == 1 {
            let hats = [t("不戴", "None"), t("小绿芽", "Sprout"), t("贝雷帽", "Beret"), t("毛线帽", "Beanie"), t("蝴蝶结", "Ribbon")]
            let necks = [t("不戴", "None"), t("围巾", "Scarf"), t("铃铛", "Bell"), t("领结", "Bow tie"), t("三角巾", "Bandana")]
            write(g, t("头饰", "Headwear"), Self.r(Self.rx, 262, Self.rw, 20), 12.5, ink, bold: true, left: true)
            for i in 0..<5 {
                btn(g, Self.r(Self.rx + CGFloat(i) * 111.4, 284, 103, 34), hats[i], "lookHat", i, on: look.hat.rawValue == i, size: 12)
            }
            write(g, t("颈饰", "Neckwear"), Self.r(Self.rx, 322, Self.rw, 20), 12.5, ink, bold: true, left: true)
            for i in 0..<5 {
                btn(g, Self.r(Self.rx + CGFloat(i) * 111.4, 344, 103, 34), necks[i], "lookNeck", i, on: look.collar.rawValue == i, size: 12)
            }
            for k in 0..<2 {
                let part = 6 + k
                let rect = Self.r(Self.rx + CGFloat(k) * 277, 386, 269, 34)
                let on = colorPart == part
                Self.fillRound(g, rect, 10, on ? peach : soft, on ? accent : line, on ? 1.5 : 1.0)
                Self.dot(g, rect.minX + 20, rect.midY, 8, Self.c(Int(look.colour(id, part) & 0xffffff)))
                write(g, partLabel(part) + t("颜色", " colour"), Self.r(rect.minX + 36, rect.minY, rect.width - 42, rect.height), 12, on ? accentInk : ink, bold: on, left: true)
                addZone(rect, "lookPart", part)
            }
            let active = colorPart == 7 ? 7 : 6
            paintSwatches(g, id: id, look: look, part: active, top: 426, cellH: 32)
            drawLookDraftBar(g)
            return
        }

        // Markings tab: print chips, then paint parts and swatches.
        let prints = AnimalBook.patterns(id)
        let chips = max(1, prints.count)
        let chipW = (Self.rw - CGFloat(chips - 1) * 6) / CGFloat(chips)
        for (i, p) in prints.enumerated() {
            let rect = Self.r(Self.rx + CGFloat(i) * (chipW + 6), 264, chipW, 34)
            btn(g, rect, printLabel(p), "lookPrint", p.rawValue, on: look.printType == p, size: 12)
        }
        let parts = [0, 1, 2, 3, 4, 5, 6, 7]
        let pw = (Self.rw - 7 * 6) / 8
        for (i, part) in parts.enumerated() {
            let rect = Self.r(Self.rx + CGFloat(i) * (pw + 6), 306, pw, 42)
            let on = colorPart == part
            Self.fillRound(g, rect, 10, on ? peach : soft, on ? accent : line, on ? 1.5 : 1.0)
            Self.dot(g, rect.midX, rect.minY + 13, 8, Self.c(Int(look.colour(id, part) & 0xffffff)))
            write(g, partLabel(part), Self.r(rect.minX, rect.minY + 22, rect.width, 20), 11, on ? accentInk : muted, bold: on)
            addZone(rect, "lookPart", part)
        }
        let part = colorPart == 7 ? 7 : (colorPart == 6 ? 6 : min(colorPart, 5))
        btn(g, Self.r(Self.rx, 356, 128, 28), t("恢复原色", "Default colour"), "lookDefault", 0, on: false, size: 11.5)
        if let a = AnimalBook.get(id), a.ham != nil {
            let longOn = look.long
            btn(g, Self.r(Self.rx + 136, 356, 84, 28), t("短毛", "Short"), "lookLong", 0, on: !longOn, size: 11.5)
            btn(g, Self.r(Self.rx + 226, 356, 84, 28), t("长毛", "Long"), "lookLong", 1, on: longOn, size: 11.5)
        } else {
            write(g, t("草稿预览中 · 保存前不影响桌面", "Draft preview · desktop unchanged until saved"),
                  Self.r(Self.rx + 142, 356, Self.rw - 142, 28), 11, muted, left: false)
        }
        paintSwatches(g, id: id, look: look, part: part, top: 394, cellH: 38)
        drawLookDraftBar(g)
    }

    func drawLookDraftBar(_ g: CGContext) {
        let y: CGFloat = 536
        btn(g, Self.r(Self.rx, y, 56, 36), t("撤销", "Undo"), "lookUndo", 0, size: 11.5, enabled: !lookUndoStack.isEmpty)
        btn(g, Self.r(Self.rx + 62, y, 56, 36), t("重做", "Redo"), "lookRedo", 0, size: 11.5, enabled: !lookRedoStack.isEmpty)
        btn(g, Self.r(Self.rx + 124, y, 64, 36), t("随机", "Mix"), "lookRandom", 0, size: 11.5)
        let dirty = hasUnsavedLookChanges
        Self.dot(g, Self.rx + 204, y + 18, 3.8, dirty ? accent : green)
        write(g, dirty ? t("有未保存修改", "Unsaved edits") : t("草稿与桌面一致", "In sync with desktop"),
              Self.r(Self.rx + 214, y, Self.rw - 330, 36), 10.8, dirty ? accentInk : muted, left: true)
        btn(g, Self.r(Self.rx + Self.rw - 114, y, 114, 36), t("保存搭配", "Save look"), "lookSave", 0, on: dirty, size: 12)
    }

    func paintSwatches(_ g: CGContext, id: Int, look: PetLook, part: Int, top: CGFloat, cellH: CGFloat) {
        let currentCol = look.colour(id, part) & 0xffffff
        let gap: CGFloat = 6
        let w = (Self.rw - 8 * gap) / 9
        for (i, rgb) in Self.swatches.enumerated() {
            let col = i % 9, row = i / 9
            let rect = Self.r(Self.rx + CGFloat(col) * (w + gap), top + CGFloat(row) * (cellH + 6), w, cellH)
            let on = currentCol == (rgb & 0xffffff)
            Self.fillRound(g, rect, 9, Self.c(Int(rgb)), on ? accent : (isHover("lookPaint", i) ? ink : line), on ? 2 : 1)
            if on { check(g, rect.maxX - 9, rect.minY + 9) }
            addZone(rect, "lookPaint", i)
        }
        let rows = max(1, (Self.swatches.count + 8) / 9)
        let hex = String(format: "#%06X", currentCol)
        write(g, partLabel(part) + "  " + hex, Self.r(Self.rx, top + CGFloat(rows) * (cellH + 6) + 4, Self.rw, 24), 11.5, muted, bold: true)
    }

}

// MARK: - Salary calculator & voice settings pages
extension StudioWindow {
    func moneyText(_ value: Double, decimals: Int = 2) -> String {
        let fmt = NumberFormatter()
        fmt.numberStyle = .decimal
        fmt.minimumFractionDigits = decimals
        fmt.maximumFractionDigits = decimals
        fmt.groupingSeparator = ","
        fmt.decimalSeparator = "."
        let symbol = current.lang <= 1 ? "¥" : "$"
        return symbol + (fmt.string(from: NSNumber(value: value)) ?? String(format: "%.2f", value))
    }

    private func payLabel(_ g: CGContext, _ y: CGFloat, _ label: String, width: CGFloat = 96) {
        write(g, label, Self.r(Self.rx, y, width, 34), 12.5, ink, bold: true, left: true)
    }

    func salaryPage(_ g: CGContext) {
        let zh = langIsZh()
        let cfg = current.salary
        write(g, zh ? "薪资计算器" : "Salary calculator", Self.r(Self.rx, 134, Self.rw, 24), 15, ink, bold: true, left: true)
        write(g, zh ? "设置月薪与作息，自动算时薪并在每个整点播报今天已赚" : "Hourly rate from salary & schedule, hourly earnings report",
              Self.r(Self.rx, 158, Self.rw, 20), 11.5, muted, left: true)

        payLabel(g, 186, zh ? "月薪" : "Salary", width: 74)
        Self.fillRound(g, Self.r(Self.rx + 74, 184, 333, 38), 11, soft, line, 1)
        let salaryStr = moneyText(cfg.monthlySalary, decimals: cfg.monthlySalary.truncatingRemainder(dividingBy: 1) == 0 ? 0 : 2)
        write(g, salaryStr, Self.r(Self.rx + 88, 184, 310, 38), 14.5, accentInk, bold: true, left: true)
        btn(g, Self.r(Self.rx + 417, 186, 132, 34), zh ? "修改月薪" : "Edit salary", "salaryAmount", 0, on: false)

        payLabel(g, 229, zh ? "上下班" : "Hours", width: 74)
        btn(g, Self.r(Self.rx + 74, 228, 230, 36),
            (zh ? "上班：" : "Start ") + SalaryCalculator.formatTime(cfg.startMinute), "salaryStart", 0, on: false, size: 13)
        btn(g, Self.r(Self.rx + 314, 228, 235, 36),
            (zh ? "下班：" : "End ") + SalaryCalculator.formatTime(cfg.endMinute), "salaryEnd", 0, on: false, size: 13)

        payLabel(g, 275, zh ? "午休扣减" : "Lunch", width: 96)
        let lunchLabels = zh ? ["不扣", "扣30分", "扣60分", "扣90分"] : ["None", "-30m", "-60m", "-90m"]
        bar(g, Self.r(Self.rx + 96, 274, Self.rw - 96, 36), lunchLabels,
            SalaryCalculator.lunchChoices.firstIndex(of: cfg.lunchMinutes) ?? 0, "salaryLunch", 12)

        payLabel(g, 319, zh ? "每月工作" : "Work days", width: 96)
        let daysLabels = SalaryCalculator.workDaysChoices.map { d -> String in
            let num = d.truncatingRemainder(dividingBy: 1) == 0 ? String(Int(d)) : String(format: "%.2f", d)
            return num + (zh ? "天" : "d")
        }
        let dayIdx = SalaryCalculator.workDaysChoices.enumerated().min(by: { abs($0.element - cfg.workDaysPerMonth) < abs($1.element - cfg.workDaysPerMonth) })?.offset ?? 0
        bar(g, Self.r(Self.rx + 96, 318, Self.rw - 96, 36), daysLabels, dayIdx, "salaryDays", 12.5)

        payLabel(g, 363, zh ? "出勤规则" : "Schedule", width: 96)
        let schedLabels = zh ? ["双休 周一至五", "单休 周一至六", "每天都上班"] : ["Mon–Fri", "Mon–Sat", "Every day"]
        bar(g, Self.r(Self.rx + 96, 362, Self.rw - 96, 36), schedLabels,
            max(0, min(2, cfg.scheduleMode)), "salarySchedule", 12)

        // Highlight card
        Self.fillRound(g, Self.r(Self.rx, 412, Self.rw, 70), 12, peach, accent, 1)
        let hourly = SalaryCalculator.hourlyRate(cfg)
        let now = Date()
        let cal = Calendar.current
        let mod = Double((cal.component(.hour, from: now) * 60) + cal.component(.minute, from: now)) + Double(cal.component(.second, from: now)) / 60.0
        let earned = SalaryCalculator.earnedToday(cfg, minuteOfDay: mod)
        write(g, (zh ? "时薪  " : "Hourly  ") + moneyText(hourly) + (zh ? " / 小时" : " / hour"),
              Self.r(Self.rx + 16, 419, Self.rw - 32, 28), 16.5, accentInk, bold: true, left: true)
        write(g, String(format: "%@ %@ · %@ %.1fh · %@ %@",
                        zh ? "日薪" : "Daily", moneyText(SalaryCalculator.dailySalary(cfg)),
                        zh ? "计薪" : "Paid", SalaryCalculator.dailyPaidHours(cfg),
                        zh ? "此刻已赚" : "Now", moneyText(earned)),
              Self.r(Self.rx + 16, 450, Self.rw - 32, 24), 11.8, ink, left: true)

        flagW(g, Self.rx, 494, 270, zh ? "整点弹牌播报" : "Hourly bubble", "salaryEnabled", current.salaryEnabled)
        flagW(g, Self.rx + 281, 494, 268, zh ? "语音播报工资" : "Voice salary", "speechSalary", current.speechSalary)

        btn(g, Self.r(Self.rx, 542, 270, 36), zh ? "立即试算并播报一次" : "Preview & speak now", "salaryTest", 0, on: true, size: 12.5)
        let testStr = current.salaryTestText.isEmpty ? (zh ? "点左侧按钮立即试算" : "Tap to preview") : current.salaryTestText
        write(g, testStr, Self.r(Self.rx + 280, 542, 269, 36), 11.5, accentInk, bold: true, left: true)

        write(g, zh ? "说明：整点后第 1 分钟内播报一次；非出勤日或下班时间后不触发。" : "Note: reports once per work-hour on workdays.",
              Self.r(Self.rx, 584, Self.rw, 20), 11, muted, left: true)
    }

    func voicePage(_ g: CGContext) {
        let zh = langIsZh()
        write(g, zh ? "语言播报设置" : "Voice & speech", Self.r(Self.rx, 132, Self.rw, 22), 14.5, ink, bold: true, left: true)
        write(g, zh ? "气泡语音播报（中英文自动匹配系统本地音色）" : "Bubble speech (auto Chinese/English voices)",
              Self.r(Self.rx, 153, Self.rw, 18), 11, muted, left: true)

        flagW(g, Self.rx, 178, 270, zh ? "播报语录文字" : "Speak quips", "speechQuips", current.speechQuips)
        flagW(g, Self.rx + 281, 178, 268, zh ? "语音播报工资" : "Speak salary", "speechSalary", current.speechSalary)

        payLabel(g, 223, zh ? "语速" : "Rate", width: 64)
        bar(g, Self.r(Self.rx + 64, 220, 340, 34),
            zh ? ["偏慢", "标准", "稍快"] : ["Slow", "Normal", "Fast"],
            max(0, min(2, current.speechRate)), "speechRate", 12.5)
        btn(g, Self.r(Self.rx + 414, 222, 135, 32), zh ? "试听工资语音" : "Test voice", "speechPreview", 0, on: false, size: 11.5)

        Self.fillRound(g, Self.r(Self.rx, 265, Self.rw, 1), 0, line, .clear, 0)

        write(g, zh ? "每日随机单词" : "Daily vocabulary", Self.r(Self.rx, 275, 200, 24), 13.5, ink, bold: true, left: true)
        write(g, current.vocabProgressText, Self.r(Self.rx + 200, 275, Self.rw - 200, 24), 11, muted, left: false)

        payLabel(g, 306, zh ? "每天词数" : "Per day", width: 80)
        let cntLabels = Vocab.dailyCountChoices.map { String($0) + (zh ? "个" : "") }
        bar(g, Self.r(Self.rx + 80, 303, Self.rw - 80, 34), cntLabels,
            max(0, min(4, current.vocabDailyCountIndex)), "vocabDailyCount", 12)

        payLabel(g, 346, zh ? "词库" : "Bank", width: 80)
        let banks = zh ? Vocab.bankNames : ["IELTS", "Daily", "Workplace"]
        bar(g, Self.r(Self.rx + 80, 343, Self.rw - 80, 34), banks,
            max(0, min(2, current.vocabBankIndex)), "vocabBank", 12.5)

        payLabel(g, 386, zh ? "随机间隔" : "Interval", width: 80)
        bar(g, Self.r(Self.rx + 80, 383, Self.rw - 80, 34),
            zh ? ["5–9分钟", "10–18分钟", "25–45分钟"] : ["5–9 min", "10–18 min", "25–45 min"],
            max(0, min(2, current.vocabIntervalIndex)), "vocabInterval", 12)

        flagW(g, Self.rx, 426, 270, zh ? "开启每日单词" : "Enable vocab", "vocabEnabled", current.vocabEnabled)
        btn(g, Self.r(Self.rx + 281, 428, 268, 36), zh ? "立即出一个单词" : "Show a word now", "vocabNow", 0, on: true, size: 12.5)

        // Word card preview (mirrors desktop bubble: English + phonetic on line 1, Chinese on line 2)
        Self.fillRound(g, Self.r(Self.rx, 478, Self.rw, 102), 12, peach, accent, 1)
        let w = current.vocabPreviewWord
        write(g, zh ? "词卡预览 · 弹出时先朗读英文，再朗读中文翻译" : "Word preview · speaks English then Chinese",
              Self.r(Self.rx + 14, 486, Self.rw - 28, 20), 11, accentInk, left: true)
        write(g, "\(w.en)   \(w.phonetic)", Self.r(Self.rx + 14, 510, Self.rw - 28, 28), 16.5, ink, bold: true, left: true)
        write(g, w.zh, Self.r(Self.rx + 14, 544, Self.rw - 28, 26), 13.5, ink, left: true)
    }
}
