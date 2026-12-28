import Foundation
import AppKit
import QuartzCore

/// A click-through thought balloon that floats above the kitten's head and shows
/// one randomly chosen quip line at a time. Drawn with CoreGraphics so it stays
/// crisp on Retina displays and matches the hand-drawn "MEOW!" balloon style.
final class QuipBubble {
    private final class ClickThroughPanel: NSPanel {
        override var canBecomeKey: Bool { false }
        override var canBecomeMain: Bool { false }
    }

    private final class BalloonView: NSView {
        struct Model {
            var text: String = ""
            var badge: String = ""
            var badgeAttributed = NSAttributedString()
            var badgePillRect: CGRect = .zero
            var attributed = NSAttributedString()
            var textRect: CGRect = .zero
            var balloonHeight: CGFloat = 0
            var totalSize: CGSize = CGSize(width: 1, height: 1)
        }

        var model = Model() {
            didSet { needsDisplay = true }
        }

        override var isFlipped: Bool { true }
        override var isOpaque: Bool { false }

        override func draw(_ dirtyRect: NSRect) {
            guard let ctx = NSGraphicsContext.current?.cgContext else { return }
            let base = model.totalSize
            guard base.width > 1, base.height > 1, bounds.width > 0, bounds.height > 0 else { return }
            ctx.saveGState()
            // The window is briefly scaled while popping in; scale the whole card uniformly.
            ctx.scaleBy(x: bounds.width / base.width, y: bounds.height / base.height)

            let w = base.width
            let ink = CGColor(srgbRed: 34.0 / 255.0, green: 28.0 / 255.0, blue: 34.0 / 255.0, alpha: 1)
            let paper = CGColor(srgbRed: 255.0 / 255.0, green: 253.0 / 255.0, blue: 250.0 / 255.0, alpha: 1)

            let balloon = CGRect(x: 1.5, y: 1.2, width: w - 3.0, height: model.balloonHeight)
            let path = CGPath(roundedRect: balloon, cornerWidth: 13, cornerHeight: 13, transform: nil)

            // Soft drop shadow under the card.
            ctx.saveGState()
            ctx.setShadow(offset: CGSize(width: 0, height: 2.0), blur: 4.5, color: CGColor(srgbRed: 0.13, green: 0.10, blue: 0.12, alpha: 0.22))
            ctx.setFillColor(paper)
            ctx.addPath(path)
            ctx.fillPath()
            ctx.restoreGState()

            // Trailing thought dots that lead toward the cat's head.
            let dotY = model.balloonHeight + 1.2
            let dot1 = CGRect(x: w * 0.5 - 8.0, y: dotY, width: 7.2, height: 5.6)
            let dot2 = CGRect(x: w * 0.5 - 3.2, y: dotY + 5.6, width: 4.4, height: 3.8)
            ctx.setLineWidth(1.8)
            ctx.setFillColor(paper)
            ctx.setStrokeColor(ink)
            ctx.fillEllipse(in: dot1)
            ctx.strokeEllipse(in: dot1)
            ctx.fillEllipse(in: dot2)
            ctx.strokeEllipse(in: dot2)

            // Balloon outline.
            ctx.setStrokeColor(ink)
            ctx.setLineWidth(2.15)
            ctx.setLineJoin(.round)
            ctx.addPath(path)
            ctx.strokePath()

            if !model.badge.isEmpty {
                let pillPath = CGPath(roundedRect: model.badgePillRect, cornerWidth: 9, cornerHeight: 9, transform: nil)
                ctx.setFillColor(CGColor(srgbRed: 1.0, green: 0.925, blue: 0.855, alpha: 1))
                ctx.setStrokeColor(CGColor(srgbRed: 0.93, green: 0.62, blue: 0.36, alpha: 1))
                ctx.setLineWidth(1.0)
                ctx.addPath(pillPath)
                ctx.fillPath()
                ctx.strokePath()
                model.badgeAttributed.draw(with: model.badgePillRect, options: [.usesLineFragmentOrigin, .usesFontLeading])
            }

            // Phrase text.
            model.attributed.draw(with: model.textRect, options: [.usesLineFragmentOrigin, .usesFontLeading])
            ctx.restoreGState()
        }
    }

    private let panel: ClickThroughPanel
    private let view: BalloonView
    private var visible = false
    private var currentText = ""
    private var currentBadge = ""
    private var currentSize = CGSize(width: 1, height: 1)
    private var lastFrame: NSRect = .zero

    init() {
        panel = ClickThroughPanel(
            contentRect: NSRect(x: -20000, y: -20000, width: 1, height: 1),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.title = "PawCursor Quip"
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.ignoresMouseEvents = true
        panel.hidesOnDeactivate = false
        panel.level = .statusBar
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        panel.isReleasedWhenClosed = false
        panel.sharingType = .none
        view = BalloonView(frame: NSRect(x: 0, y: 0, width: 1, height: 1))
        view.autoresizingMask = [.width, .height]
        panel.contentView = view
    }

    private static let font = NSFont.systemFont(ofSize: 13.5, weight: .semibold)
    private static let maxTextWidth: CGFloat = 280
    private static let padH: CGFloat = 12
    private static let padV: CGFloat = 7
    private static let minBalloonWidth: CGFloat = 56
    private static let dotsArea: CGFloat = 10.5
    private static let badgeFont = NSFont.systemFont(ofSize: 11, weight: .bold)
    private static let badgeRowH: CGFloat = 23

    private static func layout(_ text: String, badge: String = "") -> BalloonView.Model {
        let para = NSMutableParagraphStyle()
        para.alignment = .center
        para.lineBreakMode = .byWordWrapping
        para.lineSpacing = 1.5
        let attrs: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: NSColor(srgbRed: 34.0 / 255.0, green: 28.0 / 255.0, blue: 34.0 / 255.0, alpha: 1),
            .paragraphStyle: para
        ]
        let attr = NSAttributedString(string: text, attributes: attrs)
        let raw = attr.boundingRect(with: CGSize(width: maxTextWidth, height: 400), options: [.usesLineFragmentOrigin, .usesFontLeading])
        let measuredW = ceil(raw.width)
        let measuredH = ceil(raw.height)
        let hasBadge = !badge.isEmpty
        var badgeW: CGFloat = 0
        let bAttrs: [NSAttributedString.Key: Any] = [
            .font: badgeFont,
            .foregroundColor: NSColor(srgbRed: 0.80, green: 0.31, blue: 0.05, alpha: 1)
        ]
        let bAttr = NSAttributedString(string: badge, attributes: bAttrs)
        if hasBadge {
            let br = bAttr.boundingRect(with: CGSize(width: maxTextWidth, height: 60), options: [.usesLineFragmentOrigin, .usesFontLeading])
            badgeW = min(CGFloat(180), ceil(br.width) + 16)
        }
        let balloonW = max(minBalloonWidth, measuredW + padH * 2, badgeW + 20)
        let extraTop = hasBadge ? badgeRowH : 0
        let balloonH = measuredH + padV * 2 + extraTop
        var m = BalloonView.Model()
        m.text = text
        m.badge = badge
        m.badgeAttributed = bAttr
        m.badgePillRect = hasBadge ? CGRect(x: (balloonW - badgeW) * 0.5 + 1.5, y: 1.2 + 4.5, width: badgeW, height: 18.5) : .zero
        m.attributed = attr
        m.balloonHeight = balloonH
        m.textRect = CGRect(x: 1.5 + padH, y: 1.2 + padV + extraTop, width: balloonW - padH * 2, height: measuredH + 1)
        m.totalSize = CGSize(width: balloonW + 3.0, height: balloonH + 1.2 + dotsArea)
        return m
    }

    /// Shows `text` with its trailing dots pointing at `anchor` (top-left screen coordinates, logical points).
    /// `scale` drives the pop-in (≈0.82 → 1.0) and `alpha` the fade in/out.
    func present(text: String, badge: String = "", anchor: CGPoint, alpha: Double, scale: Double, screen: CGRect, hideFromCapture: Bool) {
        if text != currentText || badge != currentBadge {
            currentText = text
            currentBadge = badge
            let m = Self.layout(text, badge: badge)
            view.model = m
            currentSize = m.totalSize
        }
        let s = CGFloat(max(0.5, min(1.15, scale)))
        let w = (currentSize.width * s).rounded()
        let h = (currentSize.height * s).rounded()
        var x = anchor.x - w * 0.5
        var y = anchor.y - h
        x = min(max(x, screen.minX + 3), max(screen.minX + 3, screen.maxX - w - 3))
        if y < screen.minY + 3 { y = screen.minY + 3 }
        let topLeft = CGRect(x: x.rounded(), y: y.rounded(), width: w, height: h)
        let appKit = CursorToys.topLeftRectToAppKit(topLeft)
        panel.sharingType = hideFromCapture ? .none : .readOnly
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        if abs(appKit.minX - lastFrame.minX) >= 0.25 || abs(appKit.minY - lastFrame.minY) >= 0.25 ||
            abs(appKit.width - lastFrame.width) >= 0.25 || abs(appKit.height - lastFrame.height) >= 0.25 {
            panel.setFrame(appKit, display: true)
            lastFrame = appKit
        }
        panel.alphaValue = CGFloat(max(0, min(1, alpha)))
        if !visible {
            lastFrame = appKit
            panel.setFrame(appKit, display: true)
            panel.orderFrontRegardless()
            visible = true
        }
        CATransaction.commit()
    }

    func hide() {
        guard visible else { return }
        panel.orderOut(nil)
        visible = false
    }

    func dispose() {
        panel.orderOut(nil)
        panel.close()
        visible = false
    }

    // MARK: - Studio editor

    /// Presents a native modal editor: one phrase per line (Return separates phrases).
    /// Returns the normalized phrase list, or nil when cancelled.
    static func presentEditor(lines: [String], lang: Int) -> [String]? {
        let labels = Quips.labels(lang)
        return presentTextEditor(
            title: labels.dialogTitle,
            hint: labels.dialogHint,
            saveTitle: labels.save,
            cancelTitle: labels.cancel,
            resetTitle: labels.reset,
            lines: lines,
            defaults: Quips.defaultLines
        )
    }

    static func presentTextEditor(
        title: String, hint: String,
        saveTitle: String, cancelTitle: String, resetTitle: String,
        lines: [String], defaults: [String]
    ) -> [String]? {
        NSApp.activate(ignoringOtherApps: true)
        var seed = lines.isEmpty ? defaults : lines
        while true {
            let alert = NSAlert()
            alert.messageText = title
            alert.informativeText = hint
            alert.alertStyle = .informational

            let boxW: CGFloat = 460
            let boxH: CGFloat = 270
            let scroll = NSScrollView(frame: NSRect(x: 0, y: 0, width: boxW, height: boxH))
            scroll.hasVerticalScroller = true
            scroll.autohidesScrollers = true
            scroll.borderType = .bezelBorder
            scroll.drawsBackground = true

            let tv = NSTextView(frame: NSRect(x: 0, y: 0, width: boxW, height: boxH))
            tv.isEditable = true
            tv.isSelectable = true
            tv.isRichText = false
            tv.importsGraphics = false
            tv.allowsUndo = true
            tv.font = NSFont.systemFont(ofSize: 13.5)
            tv.textColor = NSColor.labelColor
            tv.backgroundColor = NSColor.textBackgroundColor
            tv.isAutomaticQuoteSubstitutionEnabled = false
            tv.isAutomaticDashSubstitutionEnabled = false
            tv.isAutomaticTextReplacementEnabled = false
            tv.isAutomaticSpellingCorrectionEnabled = false
            tv.isContinuousSpellCheckingEnabled = false
            tv.textContainerInset = NSSize(width: 6, height: 8)
            tv.isVerticallyResizable = true
            tv.isHorizontallyResizable = false
            tv.autoresizingMask = [.width]
            tv.minSize = NSSize(width: 0, height: 0)
            tv.maxSize = NSSize(width: boxW, height: CGFloat.greatestFiniteMagnitude)
            tv.textContainer?.widthTracksTextView = true
            tv.textContainer?.containerSize = NSSize(width: boxW, height: CGFloat.greatestFiniteMagnitude)
            tv.string = seed.joined(separator: "\n")
            scroll.documentView = tv
            alert.accessoryView = scroll

            alert.addButton(withTitle: saveTitle)
            alert.addButton(withTitle: cancelTitle)
            alert.addButton(withTitle: resetTitle)
            alert.window.initialFirstResponder = tv

            let response = alert.runModal()
            if response == .alertFirstButtonReturn {
                let parsed = Quips.normalize(tv.string)
                return parsed.isEmpty ? defaults : parsed
            }
            if response == .alertThirdButtonReturn {
                seed = defaults
                continue
            }
            return nil
        }
    }
}