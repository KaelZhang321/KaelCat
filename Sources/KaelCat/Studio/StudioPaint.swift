import Foundation
import AppKit
import CoreGraphics

extension StudioWindow {
    static func c(_ rgb: Int) -> ARGBColor {
        Pocket.PenKit.c(rgb)
    }

    static func r(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> CGRect {
        CGRect(x: x, y: y, width: w, height: h)
    }

    static func setQuality(_ g: CGContext) {
        Pocket.PenKit.quality(g)
        g.setAllowsFontSmoothing(true)
        g.setShouldSmoothFonts(true)
        g.setAllowsFontSubpixelPositioning(true)
        g.setShouldSubpixelPositionFonts(true)
    }

    func colors(_ d: Bool) {
        dark = d
        paper = Self.c(d ? 0x1c1f26 : 0xf4f5f8)
        panel = Self.c(d ? 0x2c313c : 0xeceef3)
        muted = Self.c(d ? 0xa8b0be : 0x68707e)
        line = Self.c(d ? 0x3a404d : 0xe2e5eb)
        ink = Self.c(d ? 0xf4f6fa : 0x1f2733)
        soft = Self.c(d ? 0x252932 : 0xffffff)
        peach = Self.c(d ? 0x432e22 : 0xfff1e7)
        accent = Self.c(d ? 0xf47b3f : 0xe95a24)
        accentInk = Self.c(d ? 0xffb48a : 0xc2400b)
        green = Self.c(d ? 0x4ade80 : 0x16a34a)
        warning = Self.c(d ? 0xf87171 : 0xdc2626)
    }

    func write(
        _ g: CGContext,
        _ str: String,
        _ rect: CGRect,
        _ size: CGFloat,
        _ color: ARGBColor,
        bold: Bool = false,
        left: Bool = false
    ) {
        if str.isEmpty { return }
        let weight: NSFont.Weight = bold ? .bold : .regular
        var fontSize = size
        if str.count > 3 {
            let measuredWidth = g.measureText(str, fontSize: fontSize, weight: weight, maxWidth: 1000).width
            if measuredWidth > rect.width && fontSize > 10 {
                fontSize = max(10, floor(fontSize * 2 * rect.width / measuredWidth) / 2)
            }
        }
        g.drawTextTopLeft(
            str,
            in: rect,
            fontSize: fontSize,
            weight: weight,
            color: color,
            align: left ? .left : .center,
            vCenter: true,
            lineBreak: .byTruncatingTail
        )
    }

    func disposeArt() {
        for i in 0..<heads.count {
            heads[i] = nil
        }
        for i in 0..<headBuffers.count {
            headBuffers[i] = nil
        }
    }

    func portrait(_ g: CGContext, _ coat: Int, _ box: CGRect) {
        guard coat >= 0 && coat < heads.count else { return }
        if heads[coat] == nil {
            if coat > Cat.cameo, let buf = Cat.portraitBuffer(coat) {
                headBuffers[coat] = buf
                heads[coat] = buf.makeCGImage()
            } else {
                let url = ResourceLoader.assetURL("cat\(coat).png")
                if let buf = PixelBuffer.fromPNG(url: url) {
                    headBuffers[coat] = buf
                    heads[coat] = buf.makeCGImage()
                }
            }
        }
        if let img = heads[coat] {
            g.drawImageTopLeft(img, in: box)
        }
    }

    static func fillRound(
        _ g: CGContext,
        _ rect: CGRect,
        _ radius: CGFloat,
        _ fill: ARGBColor,
        _ border: ARGBColor,
        _ penW: CGFloat
    ) {
        if fill.a > 0 {
            g.fillRoundedRect(rect, radius: radius, color: fill)
        }
        if border.a > 0 && penW > 0 {
            g.strokeRoundedRect(rect, radius: radius, color: border, lineWidth: penW)
        }
    }

    static func drawPawIcon(_ g: CGContext, _ x: CGFloat, _ y: CGFloat, _ ink: ARGBColor, _ scale: CGFloat) {
        g.setFillColor(ink.cgColor)
        g.fillEllipse(in: CGRect(x: x - 4.8 * scale, y: y - 0.6 * scale, width: 9.6 * scale, height: 7.0 * scale))
        g.fillEllipse(in: CGRect(x: x - 6.8 * scale, y: y - 5.6 * scale, width: 3.4 * scale, height: 4.0 * scale))
        g.fillEllipse(in: CGRect(x: x - 1.8 * scale, y: y - 7.6 * scale, width: 3.6 * scale, height: 4.2 * scale))
        g.fillEllipse(in: CGRect(x: x + 3.2 * scale, y: y - 5.6 * scale, width: 3.4 * scale, height: 4.0 * scale))
    }

    func addZone(_ rect: CGRect, _ tag: String, _ index: Int) {
        if recording {
            zones.append(HitZone(rect: rect, tag: tag, index: index))
        }
    }

    func isHover(_ tag: String, _ index: Int) -> Bool {
        hoverTag == tag && hoverIndex == index
    }

    func divider(_ g: CGContext, _ x1: CGFloat, _ y: CGFloat, _ x2: CGFloat) {
        g.saveGState()
        g.setStrokeColor(line.cgColor)
        g.setLineWidth(1.0)
        g.beginPath()
        g.move(to: CGPoint(x: x1, y: y))
        g.addLine(to: CGPoint(x: x2, y: y))
        g.strokePath()
        g.restoreGState()
    }

    static func dot(_ g: CGContext, _ cx: CGFloat, _ cy: CGFloat, _ radius: CGFloat, _ color: ARGBColor) {
        g.setFillColor(color.cgColor)
        g.fillEllipse(in: CGRect(x: cx - radius, y: cy - radius, width: 2 * radius, height: 2 * radius))
    }

    func check(_ g: CGContext, _ x: CGFloat, _ y: CGFloat) {
        Self.dot(g, x, y, 8, accent)
        g.saveGState()
        g.setStrokeColor(ARGBColor.white.cgColor)
        g.setLineWidth(1.75)
        g.setLineCap(.round)
        g.setLineJoin(.round)
        g.beginPath()
        g.move(to: CGPoint(x: x - 3.4, y: y))
        g.addLine(to: CGPoint(x: x - 0.6, y: y + 2.6))
        g.addLine(to: CGPoint(x: x + 3.6, y: y - 3.1))
        g.strokePath()
        g.restoreGState()
    }

    func btn(
        _ g: CGContext,
        _ rect: CGRect,
        _ label: String,
        _ tag: String,
        _ id: Int,
        on: Bool = false,
        size: CGFloat = 13,
        flat: Bool = false,
        enabled: Bool = true
    ) {
        let hover = enabled && isHover(tag, id)
        if !enabled {
            Self.fillRound(g, rect, 10, panel, line, 1.0)
            write(g, label, rect, size, muted)
            return
        }
        if on {
            Self.fillRound(g, rect, 10, peach, accent, 1.3)
            write(g, label, rect, size, accentInk, bold: true)
        } else if hover {
            Self.fillRound(g, rect, 10, peach, accent, 1.0)
            write(g, label, rect, size, accentInk, bold: true)
        } else if flat {
            write(g, label, rect, size, ink, bold: false)
        } else {
            Self.fillRound(g, rect, 10, soft, line, 1.0)
            write(g, label, rect, size, ink, bold: false)
        }
        addZone(rect, tag, id)
    }

    func bar(_ g: CGContext, _ rect: CGRect, _ labels: [String], _ active: Int, _ tag: String, _ fs: CGFloat) {
        guard !labels.isEmpty else { return }
        Self.fillRound(g, rect, 12, panel, .clear, 0)
        let w = (rect.width - 6) / CGFloat(labels.count)
        for i in 0..<labels.count {
            let chip = Self.r(rect.minX + 3 + CGFloat(i) * w, rect.minY + 3, w, rect.height - 6)
            if i == active {
                let shadow = chip.offsetBy(dx: 0, dy: 1.2)
                Self.fillRound(g, shadow, 9, ARGBColor(a: 22, r: 0, g: 0, b: 0), .clear, 0)
                Self.fillRound(g, chip, 9, soft, line, 1)
            } else if isHover(tag, i) {
                Self.fillRound(g, chip, 9, peach, .clear, 0)
            }
            write(g, labels[i], chip, fs, i == active ? accentInk : ink, bold: i == active)
            addZone(chip, tag, i)
        }
    }

    func header(_ g: CGContext) {
        // Crisp top navigation surface distinct from the light-gray workspace.
        g.saveGState()
        g.setFillColor(soft.cgColor)
        g.fill(CGRect(x: 0, y: 0, width: Self.logicalW, height: Self.titleH))
        g.restoreGState()
        divider(g, 0, Self.titleH, Self.logicalW)

        Self.fillRound(g, Self.r(24, 14, 34, 34), 10, accent, .clear, 0)
        Self.drawPawIcon(g, 41, 31, .white, 1.5)
        write(g, "KaelCat Studio", Self.r(67, 8, 170, 28), 17.5, ink, bold: true, left: true)
        write(g, t("桌面伙伴控制台", "Desktop companion"), Self.r(67, 34, 170, 18), 10.5, muted, left: true)

        let key = Self.r(244, 19, 58, 24)
        Self.fillRound(g, key, 7, panel, line, 1)
        write(g, "⌥ + P", key, 11, muted, bold: true)

        if current.legacy {
            btn(g, Self.r(332, 14, 275, 34), words.oldLive, "legacy", 0, on: true, size: 12)
        } else {
            Self.dot(g, 320, 31, 4, current.paused ? accent : green)
            write(
                g,
                (current.paused ? words.paused : words.live) + "   " + words.name(book.current),
                Self.r(331, 10, 266, 42),
                12.5,
                ink,
                bold: true,
                left: true
            )
        }
        if book.hasPrevious && book.previous.kind == Partner.cat {
            btn(g, Self.r(611, 14, 199, 34), words.switchBack + "  " + words.name(book.previous), "previous", 0, on: false, size: 12)
        }
        btn(g, Self.r(823, 14, 91, 34), current.paused ? words.resume : words.pause, "pause", 0, on: current.paused, size: 12.5)
        let close = Self.r(928, 14, 34, 34)
        let closeHover = isHover("hide", 0)
        Self.fillRound(g, close, 10, closeHover ? peach : panel, .clear, 0)
        g.saveGState()
        g.setStrokeColor((closeHover ? warning : muted).cgColor)
        g.setLineWidth(1.75)
        g.setLineCap(.round)
        g.beginPath()
        g.move(to: CGPoint(x: 939, y: 25))
        g.addLine(to: CGPoint(x: 951, y: 37))
        g.move(to: CGPoint(x: 939, y: 37))
        g.addLine(to: CGPoint(x: 951, y: 25))
        g.strokePath()
        g.restoreGState()
        addZone(close, "hide", 0)
    }

    var kittenZoom: CGFloat {
        let s: CGFloat = selection.size == 0 ? 1.16 : (selection.size == 1 ? 1.38 : 1.56)
        return family == 0 ? s * CGFloat(AnimalBook.scale(selection.id)) : s
    }

    func paintActors(_ g: CGContext) {
        if previewCat == nil {
            previewCat = Cat(density: 3)
        }
        if family == 0 {
            let u = kittenZoom
            // Keep true ground motion on the stage. Compress the very last
            // few pixels of travel at the edges, never translate a seated pose.
            let x = stage.width * 0.5 + CGFloat(64.0 * tanh((previewKitten.x - Double(stage.width) * 0.5) / 64.0))
            let y = stage.height * 0.791 + CGFloat(8.0 * tanh((previewKitten.y - Double(stage.height) * 0.791) / 8.0))
            g.translateBy(x: x, y: y)
            g.scaleBy(x: u, y: u)
            previewCat?.draw(g, selection.id, previewKitten.pose, now)
        } else {
            cast.draw(g, previewCat)
        }
    }

    func paintStage(_ g: CGContext, full: Bool) {
        let shape = Self.r(24, 82, Self.leftW, 377)
        g.saveGState()
        g.addPath(CGContext.roundedRectPath(shape, radius: 20))
        g.clip()

        let cool = family == Partner.balls
        let c0 = Self.c(dark ? 0x373238 : (cool ? 0xf2f8ff : 0xfff6e9))
        let c1 = Self.c(dark ? 0x3e3028 : (cool ? 0xe4ecff : 0xffeace))
        if let grad = CGGradient(
            colorsSpace: PixelBuffer.colorSpace,
            colors: [c0.cgColor, c1.cgColor] as CFArray,
            locations: [0.0, 1.0]
        ) {
            let rad: CGFloat = 55.0 * .pi / 180.0
            let dx = cos(rad)
            let dy = sin(rad)
            let halfExtent = 0.5 * (shape.width * abs(dx) + shape.height * abs(dy))
            let cx = shape.midX
            let cy = shape.midY
            g.drawLinearGradient(
                grad,
                start: CGPoint(x: cx - dx * halfExtent, y: cy - dy * halfExtent),
                end: CGPoint(x: cx + dx * halfExtent, y: cy + dy * halfExtent),
                options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
            )
        }

        let dotBase = dark ? ARGBColor.white : (cool ? Self.c(0x7693b6) : Self.c(0xc68146))
        for y in 0..<12 {
            let alpha = Int(32.0 * sin(Double(y) * .pi / 12.0))
            if alpha <= 0 { continue }
            g.setFillColor(dotBase.withAlpha(alpha).cgColor)
            let py = CGFloat(244 + y * 17)
            for x in 0..<22 {
                g.fillEllipse(in: CGRect(x: CGFloat(32 + 17 * x), y: py, width: 2, height: 2))
            }
        }

        g.saveGState()
        g.clip(to: stage)
        g.translateBy(x: stage.minX, y: stage.minY)
        g.saveGState()
        paintActors(g)
        g.restoreGState()
        if current.yarnString {
            YarnStringRenderer.draw(g, physics: stageYarn)
        }
        g.restoreGState()

        if full {
            addZone(stage, "stage", 0)
        }
        Self.dot(g, 45, 105, 3, accentInk)
        write(g, !currentActionLabel.isEmpty ? currentActionLabel : words.preview, Self.r(54, 91, 162, 26), 12, accentInk, bold: true, left: true)

        let sound = Self.r(266, 91, 106, 27)
        let level = Self.volLevels[book.levels[family]]
        let off = book.muted || current.paused || level == 0
        Self.fillRound(
            g,
            sound,
            13,
            isHover("audio", 0) ? soft : ARGBColor.white.withAlpha(dark ? 32 : 170),
            .clear,
            0
        )
        let sx: CGFloat = 281
        g.saveGState()
        g.setStrokeColor((off ? muted : green).cgColor)
        g.setLineWidth(1.8)
        g.setLineCap(.round)
        g.beginPath()
        for i in 0..<5 {
            let h: CGFloat = off ? 1 : (i == 2 ? 6 : (abs(i - 2) == 1 ? 3 : 1))
            let px = sx + CGFloat(i) * 3.35
            g.move(to: CGPoint(x: px, y: 104.5 - h))
            g.addLine(to: CGPoint(x: px, y: 104.5 + h))
        }
        if off {
            g.move(to: CGPoint(x: sx, y: 111))
            g.addLine(to: CGPoint(x: sx + 14, y: 98))
        }
        g.strokePath()
        g.restoreGState()
        write(g, off ? loc.mute : "\(level)%", Self.r(301, 91, 62, 27), 12, off ? muted : ink, bold: true)
        if full {
            addZone(sound, "audio", 0)
        }
        if !full {
            g.restoreGState()
            return
        }

        write(g, words.name(selection), Self.r(39, 370, 332, 36), 21, ink, bold: true)
        if family == 1 && selection.id == 0 {
            let text = [words.normal, words.moves[6], words.moves[7]]
            for i in 0..<3 {
                let idx = i == 0 ? 10 : (5 + i)
                let expr = Self.r(CGFloat(77 + 86 * i), 413, 84, 30)
                let on = activeExpression == idx
                if isHover("move", idx) || on {
                    Self.fillRound(g, expr, 15, soft, .clear, 0)
                }
                write(g, text[i], expr, 12, on ? ink : muted, bold: on)
                addZone(expr, "move", idx)
            }
        } else {
            let label = family == 0 ? words.catHint : (family == 3 ? words.pairTip : (selection.isGroup ? words.groupTip : words.help))
            write(g, label, Self.r(36, 409, 338, 31), 12.5, muted)
        }

        g.restoreGState()
    }

    func leftColumn(_ g: CGContext) {
        paintStage(g, full: true)
        for i in 0..<3 {
            let id = family == 0 ? (i == 2 ? 12 : i) : (i == 2 ? (selection.isGroup ? 4 : 3) : i)
            let tag = family == 0 ? "cat" : "move"
            let box = Self.r(CGFloat(24 + i * 122), 473, 118, 59)
            let hover = isHover(tag, id)
            if hover {
                Self.fillRound(g, box, 12, peach, .clear, 0)
            }
            if i > 0 {
                g.saveGState()
                g.setStrokeColor(line.cgColor)
                g.setLineWidth(1.0)
                g.beginPath()
                g.move(to: CGPoint(x: box.minX - 2, y: 484))
                g.addLine(to: CGPoint(x: box.minX - 2, y: 521))
                g.strokePath()
                g.restoreGState()
            }
            write(g, family == 0 ? "\(words.quick)\(i + 1)" : words.keys[i], Self.r(box.minX, 476, box.width, 20), 11.5, muted)
            write(g, family == 0 ? loc.quickChips[i] : words.moves[id], Self.r(box.minX, 496, box.width, 30), 14, hover ? accentInk : ink, bold: true)
            addZone(box, tag, id)
        }

        let pending = book.current != selection
        let apply = Self.r(24, 548, Self.leftW, 50)
        Self.fillRound(g, apply, 14, isHover("apply", 0) ? Self.c(0xc5490d) : Self.c(0xdf5813), .clear, 0)
        write(g, pending ? words.select : words.close, apply, 15, .white, bold: true)
        g.saveGState()
        g.setStrokeColor(ARGBColor.white.cgColor)
        g.setLineWidth(1.8)
        g.setLineCap(.round)
        g.setLineJoin(.round)
        g.beginPath()
        g.move(to: CGPoint(x: 346, y: 573))
        g.addLine(to: CGPoint(x: 362, y: 573))
        g.move(to: CGPoint(x: 356, y: 567))
        g.addLine(to: CGPoint(x: 362, y: 573))
        g.addLine(to: CGPoint(x: 356, y: 579))
        g.strokePath()
        g.restoreGState()
        addZone(apply, "apply", 0)

        let note: String
        if !current.saved {
            note = words.saveError
        } else if !current.artReady {
            note = words.missing
        } else if current.legacy {
            note = words.oldHint
        } else if !current.hasKey {
            note = words.lostKey
        } else if current.paused {
            note = words.paused
        } else if pending {
            note = words.pending
        } else {
            note = words.applied
        }
        write(g, note, Self.r(24, 604, Self.leftW, 31), 12, (!current.saved || !current.artReady) ? warning : muted)
    }

    func renderTo(context g: CGContext, darkMode: Bool, recordZones: Bool) {
        recording = recordZones
        if recording {
            zones.removeAll(keepingCapacity: true)
        }
        if stageReset {
            stepPreview(0.016)
        }
        colors(darkMode)
        Self.setQuality(g)
        g.setFillColor(paper.cgColor)
        g.fill(CGRect(x: 0, y: 0, width: Self.logicalW, height: Self.logicalH))
        header(g)
        // Left preview console container card
        Self.fillRound(g, Self.r(12, 72, 378, 568), 18, soft, line, 1)
        leftColumn(g)
        bar(
            g,
            Self.r(Self.rx, 82, Self.rw, 43),
            [words.partners, words.pointer, words.actions, t("陪伴", "Care"), t("薪资", "Pay"), t("语音", "Voice"), words.settings],
            activeTab,
            "tab",
            13
        )
        switch activeTab {
        case 0: gallery(g)
        case 1: toys(g)
        case 2: actions(g)
        case 3: companionPage(g)
        case 4: salaryPage(g)
        case 5: voicePage(g)
        case 6: options(g)
        default: break
        }
        permissionBanner(g)
    }
}
