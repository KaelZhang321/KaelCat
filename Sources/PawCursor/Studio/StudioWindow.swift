import Foundation
import AppKit
import CoreGraphics

// PawCursor Studio — modern frameless control panel with a live 60fps 3D kitten stage.
// Ported 1:1 from StudioWindow.cs to native macOS AppKit + CoreGraphics.
final class StudioWindow: NSObject, NSWindowDelegate {
    static let logicalW: CGFloat = 984
    static let logicalH: CGFloat = 650
    static let titleH: CGFloat = 62
    static let leftW: CGFloat = 362
    static let rx: CGFloat = 411
    static let rw: CGFloat = 549

    var stage: CGRect {
        family == 0 ? Self.r(25, 101, 360, 267) : Self.r(25, 120, 360, 248)
    }

    struct State {
        var book: Roster? = nil
        var legacy: Bool = false
        var hasKey: Bool = true
        var saved: Bool = true
        var artReady: Bool = true
        var privacyReady: Bool = true
        var coat: Int = 0
        var size: Int = 1
        var volumeIndex: Int = 2
        var lang: Int = 0
        var cursorToy: Int = 0
        var yarn: Bool = true
        var hideFromCapture: Bool = false
        var paused: Bool = false
        var laserTrail: Bool = true
        var toyReaction: Bool = true
        var customCursorPath: String = ""
        var dpi: Float = 1.0
        var quipsEnabled: Bool = true
        var quipCount: Int = Quips.defaultLines.count
        var typingCompanion: Bool = true
        var typingDistance: Int = 2
        var reduceMotion: Bool = false
        var bodyOutline: Bool = true
        var smartSpace: Bool = false
        var yarnString: Bool = true
        var reminderEnabled: Bool = true
        var reminderIntervalIndex: Int = 1
        var reminderPreview: String = ""
        var yarnPace: Int = 1
        var yarnRestChoice: Int = 1
        var quipPreset: Int = 0
        var quipTrigger: Int = 0
        var quipCooldown: Int = 1
        var moodEnabled: Bool = true
        var moodLabel: String = ""
        var keyPermIssue: Int = 0 // 0 ok, 1 not granted, 2 granted but monitor inactive (stale entry after re-sign)
        var tsundereEnabled: Bool = true
        var salaryEnabled: Bool = false
        var salary: SalaryConfig = SalaryConfig()
        var salaryTestText: String = ""
        var speechSalary: Bool = true
        var speechQuips: Bool = false
        var speechRate: Int = 1
        var vocabEnabled: Bool = false
        var vocabDailyCountIndex: Int = 1
        var vocabBankIndex: Int = 0
        var vocabIntervalIndex: Int = 1
        var vocabPreviewWord: WordItem = WordItem(en: "perseverance", zh: "坚持不懈，毅力", phonetic: "/ˌpɜːsəˈvɪərəns/")
        var vocabProgressText: String = ""
    }

    // Callbacks (closures matching C# events)
    var onChosen: ((Partner) -> Void)?
    var onPreviousRequested: (() -> Void)?
    var onHandoverRequested: (() -> Void)?
    var onMuteRequested: (() -> Void)?
    var onRolePreviewed: ((Int) -> Void)?
    var onPreviewSound: ((Kitten, Int) -> Void)?
    var onFigureSound: ((Pocket.Cue) -> Void)?
    var onCursorPicked: ((Int) -> Void)?
    var onCustomCursorRequested: (() -> Void)?
    var onLaserTrailToggled: (() -> Void)?
    var onToyReactionToggled: (() -> Void)?
    var onQuipsToggled: (() -> Void)?
    var onEditQuipsRequested: (() -> Void)?
    var onVolumePicked: ((Int) -> Void)?
    var onYarnToggled: (() -> Void)?
    var onYarnStringToggled: (() -> Void)?
    var onReminderToggled: (() -> Void)?
    var onReminderIntervalPicked: ((Int) -> Void)?
    var onEditRemindersRequested: (() -> Void)?
    var onRemindNowRequested: (() -> Void)?
    var onYarnPacePicked: ((Int) -> Void)?
    var onYarnRestPicked: ((Int) -> Void)?
    var onQuipPresetPicked: ((Int) -> Void)?
    var onQuipTriggerPicked: ((Int) -> Void)?
    var onQuipCooldownPicked: ((Int) -> Void)?
    var onMoodToggled: (() -> Void)?
    var onTsundereToggled: (() -> Void)?
    var onDesktopDemoRequested: ((String) -> Void)?
    var onSalaryEnabledToggled: (() -> Void)?
    var onSalaryAmountEditRequested: (() -> Void)?
    var onSalaryStartEditRequested: (() -> Void)?
    var onSalaryEndEditRequested: (() -> Void)?
    var onSalaryLunchPicked: ((Int) -> Void)?
    var onSalaryDaysPicked: ((Int) -> Void)?
    var onSalarySchedulePicked: ((Int) -> Void)?
    var onSalaryTestRequested: (() -> Void)?
    var onSpeechSalaryToggled: (() -> Void)?
    var onSpeechQuipsToggled: (() -> Void)?
    var onSpeechRatePicked: ((Int) -> Void)?
    var onSpeechPreviewRequested: (() -> Void)?
    var onVocabEnabledToggled: (() -> Void)?
    var onVocabDailyCountPicked: ((Int) -> Void)?
    var onVocabBankPicked: ((Int) -> Void)?
    var onVocabIntervalPicked: ((Int) -> Void)?
    var onVocabNowRequested: (() -> Void)?
    var onOpenInputMonitoringRequested: (() -> Void)?
    var onStudioLiveTick: ((Double) -> Void)?
    var onLooksChanged: (() -> Void)?
    var onTypingCompanionToggled: (() -> Void)?
    var onTypingDistancePicked: ((Int) -> Void)?
    var onReduceMotionToggled: (() -> Void)?
    var onBodyOutlineToggled: (() -> Void)?
    var onSmartSpaceToggled: (() -> Void)?
    var onCaptureHideToggled: (() -> Void)?
    var onLangPicked: ((Int) -> Void)?
    var onPauseToggled: (() -> Void)?
    var onQuitRequested: (() -> Void)?
    var onVisibilityChanged: ((Bool) -> Void)?

    struct HitZone {
        var rect: CGRect
        var tag: String
        var index: Int
    }

    static let actionKeys: [String] = [
        "wash", "knead", "pounce", "meow",
        "pawLeft", "pawRight", "pawBoth", "roll",
        "purr360", "spinFall", "sleep", "wake"
    ]
    static let volLevels: [Int] = [0, 15, 35, 65, 100]

    // Theme palette (updated by StudioPaint.colors)
    var paper = ARGBColor.white
    var panel = ARGBColor.white
    var muted = ARGBColor.white
    var line = ARGBColor.white
    var peach = ARGBColor.white
    var accent = ARGBColor.white
    var accentInk = ARGBColor.white
    var ink = ARGBColor.white
    var soft = ARGBColor.white
    var green = ARGBColor.white
    var warning = ARGBColor.white

    // Cached portrait assets
    var heads: [CGImage?] = Array(repeating: nil, count: AnimalBook.idCount)
    var headBuffers: [PixelBuffer?] = Array(repeating: nil, count: AnimalBook.idCount)
    var recording: Bool = false

    // Simulation & UI state
    let cast = Companions()
    var drafts: [Partner] = [
        Partner.make(Partner.cat, 0),
        Partner.make(Partner.bubu, 0),
        Partner.make(Partner.balls, Partner.allFive),
        Partner.make(Partner.pair, 0)
    ]
    var family: Int = 0 // Always 0: only animal partners are offered (卜卜/五球/双宠 removed).
    var page: Int = 0
    var pressedId: Int = -1
    var places: Bool = false
    var groupFilter: Int = -1
    var editingLook: Bool = false
    var lookTab: Int = 0
    var colorPart: Int = 0
    var inside: Bool = false
    var pressedTag: String = ""
    var now: Double = 0
    var actionEnd: Double = 0
    var activeExpression: Int = 10

    var selection: Partner { drafts[max(0, min(drafts.count - 1, family))] }
    var book: Roster {
        if let b = current.book { return b }
        let b = Roster()
        b.importLegacy(coat: current.coat, size: current.size, volume: current.volumeIndex)
        current.book = b
        return b
    }
    var loc: AppLocale { AppLocale.get(current.lang) }
    var words = Words(0)

    let previewKitten = Kitten()
    var zones: [HitZone] = []
    var previewCat: Cat?
    var customThumb: PixelBuffer?
    var customThumbPath: String = ""
    var current = State()

    var dpi: CGFloat = 1.0
    var dark: Bool = false
    static let tabCount = 7
    var activeTab: Int = 0 // 0 = Partners, 1 = Cursor, 2 = Actions, 3 = Companion, 4 = Settings
    var hoverTag: String = ""
    var hoverIndex: Int = -1
    var lastTick: Double = 0
    var queuedPreviewDemo: String = ""
    var stagePointer = CGPoint(x: 184, y: 181)
    var stageReset: Bool = true
    var currentActionLabel: String = ""
    var stageYarn = YarnStringPhysics()
    var previewPlay = YarnPlayController()

    // Native AppKit window/view & stage timer
    private var _window: StudioPanelWindow?
    private var contentView: StudioContentView?
    private var stageTimer: Timer?
    private var currentTimerIntervalMs: Int = 0
    private var lastWheelCatTime: Double = -10
    private var cachedToyCursorId: Int = -1
    private var cachedToyCursorPath: String = ""
    private var cachedToyCursor: NSCursor?

    var isVisible: Bool {
        _window?.isVisible ?? false
    }

    var nsWindow: NSWindow {
        ensureWindow()
    }

    var windowFrameTopLeft: CGRect {
        guard let w = _window else { return .zero }
        let f = w.frame
        let h = CursorToys.primaryScreenHeight()
        return CGRect(x: f.origin.x, y: h - f.origin.y - f.height, width: f.width, height: f.height)
    }

    override init() {
        super.init()
        cast.sound = { [weak self] cue in
            self?.onFigureSound?(cue)
        }
    }

    deinit {
        dispose()
    }

    @discardableResult
    private func ensureWindow() -> StudioPanelWindow {
        if let existing = _window {
            return existing
        }
        let rect = NSRect(x: 0, y: 0, width: Self.logicalW, height: Self.logicalH)
        let win = StudioPanelWindow(
            contentRect: rect,
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        win.title = "PawCursor Studio"
        win.hasShadow = true
        win.isOpaque = false
        win.backgroundColor = .clear
        win.level = .floating
        win.isMovableByWindowBackground = false
        win.isReleasedWhenClosed = false
        win.acceptsMouseMovedEvents = true
        win.collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary]
        win.delegate = self

        let view = StudioContentView(frame: NSRect(origin: .zero, size: rect.size))
        view.owner = self
        view.autoresizingMask = [.width, .height]
        win.contentView = view

        _window = win
        contentView = view
        applyWindowChrome()
        return win
    }

    static func detectDarkTheme() -> Bool {
        let appearance = NSApp?.effectiveAppearance ?? NSAppearance.currentDrawing()
        return appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
    }

    func applyWindowChrome() {
        guard let view = contentView, let layer = view.layer else { return }
        layer.cornerRadius = 16
        layer.masksToBounds = true
        layer.borderWidth = 1.0
        layer.borderColor = (dark ? Self.c(0x464050) : Self.c(0xc8beb4)).cgColor
    }

    func invalidate() {
        contentView?.needsDisplay = true
    }

    func invalidateStage() {
        guard let view = contentView else { return }
        let rect = CGRect(
            x: floor(24 * dpi),
            y: floor(stage.minY * dpi),
            width: ceil(Self.leftW * dpi),
            height: ceil((stage.height + 1) * dpi)
        )
        view.setNeedsDisplay(rect)
    }

    func refreshCustomThumb() {
        let p = current.customCursorPath
        if p.caseInsensitiveCompare(customThumbPath) == .orderedSame { return }
        customThumbPath = p
        customThumb = nil
        if !p.isEmpty {
            customThumb = CursorToys.loadCustomBitmap(path: p, size: 48)
        }
        invalidateToyCursorCache()
    }

    private func invalidateToyCursorCache() {
        cachedToyCursorId = -1
        cachedToyCursorPath = ""
        cachedToyCursor = nil
    }

    func desiredCursor() -> NSCursor {
        if inside {
            if family == 0 && current.cursorToy > CursorToys.defaultId {
                if cachedToyCursorId != current.cursorToy || cachedToyCursorPath != current.customCursorPath {
                    cachedToyCursorId = current.cursorToy
                    cachedToyCursorPath = current.customCursorPath
                    cachedToyCursor = CursorToys.makeNSCursor(
                        toyId: current.cursorToy,
                        customPath: current.customCursorPath
                    )
                }
                return cachedToyCursor ?? .arrow
            }
            return .arrow
        }
        if !hoverTag.isEmpty && hoverTag != "none" {
            return .pointingHand
        }
        return .arrow
    }

    func applyHoverCursor() {
        guard isVisible else { return }
        desiredCursor().set()
    }

    func updateLiveTelemetry(moodLabel: String, keyPermIssue: Int) {
        current.moodLabel = moodLabel
        current.keyPermIssue = keyPermIssue
        invalidate()
    }

    func syncState(_ s: State) {
        var next = s
        if next.book == nil {
            let b = Roster()
            b.importLegacy(coat: next.coat, size: next.size, volume: next.volumeIndex)
            next.book = b
        }
        let toyChanged = next.cursorToy != current.cursorToy || next.customCursorPath != current.customCursorPath
        current = next
        words = Words(next.lang)
        refreshCustomThumb()
        if family != 0 {
            selectFamily(0)
        }
        if toyChanged && inside {
            applyHoverCursor()
        }
        if isVisible {
            invalidate()
        }
    }

    func openNear(cursorScreenTopLeft: CGPoint, workAreaTopLeft: CGRect, state s: State) {
        beginDraft(s)
        let win = ensureWindow()
        let wasVisible = win.isVisible

        dark = Self.detectDarkTheme()
        let maxScaleW = (workAreaTopLeft.width - 24) / Self.logicalW
        let maxScaleH = (workAreaTopLeft.height - 24) / Self.logicalH
        dpi = max(0.5, min(max(1.0, CGFloat(s.dpi)), min(maxScaleW, maxScaleH)))

        let w = ceil(Self.logicalW * dpi)
        let h = ceil(Self.logicalH * dpi)
        if previewCat == nil {
            previewCat = Cat(density: 3)
        }

        let centerX = workAreaTopLeft.minX + (workAreaTopLeft.width - w) * 0.5
        let centerY = workAreaTopLeft.minY + (workAreaTopLeft.height - h) * 0.5
        let cx = cursorScreenTopLeft.x - w * 0.5
        let cy = cursorScreenTopLeft.y - h * 0.5
        let pad = round(16 * dpi)
        let x = max(workAreaTopLeft.minX + pad, min(workAreaTopLeft.maxX - w - pad, (centerX + cx * 2) / 3))
        let y = max(workAreaTopLeft.minY + pad, min(workAreaTopLeft.maxY - h - pad, (centerY + cy * 2) / 3))

        let appKitFrame = CursorToys.topLeftRectToAppKit(CGRect(x: round(x), y: round(y), width: w, height: h))
        win.setFrame(appKitFrame, display: false)
        contentView?.frame = NSRect(origin: .zero, size: appKitFrame.size)

        hoverTag = ""
        hoverIndex = -1
        stageReset = true
        stepPreview(0.016)
        lastTick = ProcessInfo.processInfo.systemUptime
        applyWindowChrome()

        win.makeKeyAndOrderFront(nil)
        win.makeFirstResponder(contentView)
        NSApp?.activate(ignoringOtherApps: true)
        startStageTimer(intervalMs: 16)
        invalidate()
        if !wasVisible {
            onVisibilityChanged?(true)
        }
    }

    func activateWindow() {
        guard let win = _window else { return }
        NSApp?.activate(ignoringOtherApps: true)
        win.makeKeyAndOrderFront(nil)
        win.makeFirstResponder(contentView)
    }

    func hidePanel() {
        stopStageTimer()
        inside = false
        hoverTag = ""
        hoverIndex = -1
        pressedTag = ""
        pressedId = -1
        let wasVisible = _window?.isVisible ?? false
        if wasVisible {
            _window?.orderOut(nil)
            NSCursor.arrow.set()
            onVisibilityChanged?(false)
        }
    }

    func windowShouldClose(_ sender: NSWindow) -> Bool {
        hidePanel()
        return false
    }

    func dispose() {
        stopStageTimer()
        disposeArt()
        previewCat = nil
        customThumb = nil
        cachedToyCursor = nil
        if let w = _window {
            w.delegate = nil
            w.orderOut(nil)
            w.close()
        }
        contentView?.owner = nil
        contentView = nil
        _window = nil
    }

    private func startStageTimer(intervalMs: Int) {
        if stageTimer != nil && currentTimerIntervalMs == intervalMs {
            return
        }
        stopStageTimer()
        currentTimerIntervalMs = intervalMs
        let timer = Timer(timeInterval: Double(intervalMs) / 1000.0, repeats: true) { [weak self] _ in
            self?.onStageTick()
        }
        RunLoop.main.add(timer, forMode: .common)
        stageTimer = timer
    }

    private func stopStageTimer() {
        stageTimer?.invalidate()
        stageTimer = nil
        currentTimerIntervalMs = 0
    }

    func beginDraft(_ s: State) {
        var next = s
        if next.book == nil {
            let b = Roster()
            b.importLegacy(coat: next.coat, size: next.size, volume: next.volumeIndex)
            next.book = b
        }
        current = next
        words = Words(next.lang)
        refreshCustomThumb()
        drafts = book.slots
        activeTab = 0
        hoverTag = ""
        pressedTag = ""
        hoverIndex = -1
        pressedId = -1
        drafts[0].kind = Partner.cat
        selectFamily(0)
        stageYarn.reset(pointer: CGPoint(x: stage.width * 0.5, y: 64))
    }

    func selectFamily(_ id: Int) {
        // Partner families 卜卜/五球/双宠 are removed: every family request resolves to animals.
        family = 0
        drafts[0].kind = Partner.cat
        editingLook = false
        lookTab = 0
        colorPart = 0
        page = filteredIds().firstIndex(of: selection.id).map { $0 / 15 } ?? 0
        resetStage()
    }

    func resetStage() {
        stageReset = true
        currentActionLabel = ""
        queuedPreviewDemo = ""
        activeExpression = 10
        places = false
        inside = false
        stagePointer = CGPoint(x: 181, y: 178)
        onRolePreviewed?(family)
        invalidate()
    }

    private var lastStudioLiveFire: Double = 0

    private func onStageTick() {
        guard isVisible else { return }
        let time = ProcessInfo.processInfo.systemUptime
        if time - lastStudioLiveFire >= 1.5 {
            let elapsed = lastStudioLiveFire == 0 ? 1.5 : time - lastStudioLiveFire
            lastStudioLiveFire = time
            onStudioLiveTick?(elapsed)
        }
        let dt = max(0.004, min(0.06, time - lastTick))
        lastTick = time
        stepPreview(dt)

        let calm = previewKitten.state == "idle" || previewKitten.state == "sit"
        let nextIntervalMs: Int
        if family == 0 {
            if previewKitten.state == "sleep" {
                nextIntervalMs = 45
            } else if calm && !inside && currentActionLabel.isEmpty {
                nextIntervalMs = 28
            } else {
                nextIntervalMs = 16
            }
        } else {
            if cast.actors.sleeping {
                nextIntervalMs = 50
            } else if cast.calm {
                nextIntervalMs = 30
            } else {
                nextIntervalMs = 16
            }
        }
        if nextIntervalMs != currentTimerIntervalMs {
            startStageTimer(intervalMs: nextIntervalMs)
        }
        invalidateStage()
    }

    func stepPreview(_ dt: Double) {
        guard dt.isFinite && dt > 0 else { return }
        let dt = min(dt, 0.1)
        now += dt
        if now > actionEnd && (!currentActionLabel.isEmpty || activeExpression != 10) {
            currentActionLabel = ""
            activeExpression = 10
            invalidate()
        }
        let yarnAnchor = inside ? stagePointer : CGPoint(x: stage.width * 0.5, y: 64)
        stageYarn.step(dt: dt, pointer: yarnAnchor, time: now)
        if family == 0 {
            let u = Double(kittenZoom)
            stageYarn.ballScale = CGFloat(kittenZoom / 1.16)
            let ballStage = CGPoint(x: min(277, max(83, stageYarn.ballCenter.x)), y: min(225, max(165, stageYarn.ballCenter.y)))
            previewPlay.pace = max(0, min(3, current.yarnPace))
            let rc = max(0, min(YarnPlayController.restMinutesChoices.count - 1, current.yarnRestChoice))
            previewPlay.customRestMinutes = YarnPlayController.restMinutesChoices[rc]
            var playDec: YarnPlayController.Decision? = nil
            var stagePlayActive = false
            if current.yarnString && inside {
                let pd = previewPlay.step(dt: dt, catGround: CGPoint(x: previewKitten.x, y: previewKitten.y), ball: ballStage, catState: previewKitten.state)
                if pd.engaged {
                    playDec = pd
                    stagePlayActive = true
                }
            }
            let chasePoint = playDec?.target ?? (current.yarnString ? stageYarn.ballCenter : stagePointer)
            let f = FrameInput(
                time: now,
                dt: dt,
                x: inside ? max(83.0, min(277.0, Double(chasePoint.x))) : Double(stage.width) * 0.5 - 29.55 * u,
                y: inside ? max(171.0, min(235.0, Double(chasePoint.y))) : Double(stage.height) * 0.791 + 11.07 * u,
                width: Double(stage.width),
                height: Double(stage.height),
                unit: u,
                toy: playDec?.toy ?? current.cursorToy,
                reset: stageReset,
                toyReaction: playDec != nil ? true : current.toyReaction,
                demo: queuedPreviewDemo
            )
            queuedPreviewDemo = ""
            var vf = f
            vf.resident = selection.id
            if let pd = playDec, pd.triggerPounce, previewKitten.state != "pounce", queuedPreviewDemo.isEmpty {
                previewKitten.triggerPlayPounce(pixelsX: vf.x, pixelsY: vf.y, unit: vf.unit)
            }
            if let pd = playDec {
                vf.press = pd.press
            }
            previewKitten.step(vf)
            if stagePlayActive {
                let ballNow = stageYarn.ballCenter
                let dxB = Double(ballNow.x - CGFloat(previewKitten.x)), dyB = Double(ballNow.y - CGFloat(previewKitten.y))
                let distB = hypot(dxB, dyB)
                if previewKitten.hit != 0 && distB < 165 {
                    let dirX = distB > 1 ? CGFloat(dxB / distB) : CGFloat(1)
                    stageYarn.applyStrike(velocityX: dirX * 520, velocityY: -390)
                }
            }
            onPreviewSound?(previewKitten, selection.id)
        } else {
            let point = Pocket.Vec(Double(stagePointer.x), Double(stagePointer.y))
            if stageReset {
                cast.start(
                    selection,
                    bounds: CGRect(x: 0, y: 0, width: stage.width, height: stage.height),
                    dpi: 1.0,
                    pointer: point,
                    stage: true
                )
            }
            cast.step(dt, point, inside)
        }
        stageReset = false
    }

    func petAction(_ key: Int) -> String {
        let actions = loc.studioActions
        return key == 3 && selection.id == Cat.redPanda ? words.chirp : (actions.indices.contains(key) ? actions[key] : "")
    }

    func badge(_ name: String, _ seconds: Double) {
        currentActionLabel = name
        actionEnd = now + seconds
        invalidate()
    }

    func doCat(_ i: Int) {
        guard i >= 0 && i <= 12 else { return }
        queuedPreviewDemo = i == 12 ? "swats3" : Self.actionKeys[i]
        let label = i == 12 ? loc.quickChips[2] : petAction(i)
        let dur: Double = i == 10 ? 4.1 : ((i == 0 || i == 1 || (i >= 8 && i < 12)) ? 2.55 : 1.2)
        badge(label, dur)
    }

    func doFigure(_ key: Int) {
        guard key >= 0 && key < words.moves.count else { return }
        if stageReset { stepPreview(0.016) }
        if family == 0 { return }
        let direction = Double(stagePointer.x) < Double(stage.width) * 0.5 ? -1 : 1
        cast.demo(key, direction)
        activeExpression = (key == 6 || key == 7) ? key : 10
        let label = key == 10 ? "" : (key >= 0 && key < words.moves.count ? words.moves[key] : "")
        let dur: Double = key == 8 ? 6.25 : (key == 4 ? 1.9 : (key == 5 ? 2.75 : 1.18))
        badge(label, dur)
    }

    func trySound() {
        if family == 0 {
            doCat(3)
        } else {
            doFigure(0)
        }
    }

    func chooseId(_ id: Int) {
        family = 0
        var candidate = drafts[0]
        candidate.kind = Partner.cat
        candidate.id = id
        guard candidate.isValid else { return }
        drafts[0].id = id
        editingLook = false
        colorPart = 0
        if family == 0 {
            let ids = filteredIds()
            page = ids.firstIndex(of: id).map { max(0, $0 / 15) } ?? 0
        } else if family == 1 {
            page = max(0, min(1, Pocket.Shelf.indexOf(id) / 12))
        }
        resetStage()
    }

    func confirm() {
        var role = selection
        role.kind = Partner.cat
        guard role.isValid else { return }
        if book.current == role {
            hidePanel()
        } else {
            onChosen?(role)
        }
    }

    func locate(_ position: CGPoint) {
        if !selection.isFigure { return }
        drafts[family].pin = position
        drafts[family].spot = 4
        places = false
        invalidate()
    }

    func findZone(_ clientPt: CGPoint) -> (tag: String, index: Int)? {
        let lx = clientPt.x / dpi
        let ly = clientPt.y / dpi
        let pt = CGPoint(x: lx, y: ly)
        for i in stride(from: zones.count - 1, through: 0, by: -1) {
            if zones[i].rect.contains(pt) {
                return (zones[i].tag, zones[i].index)
            }
        }
        return nil
    }

    // MARK: - Event Handlers (invoked by StudioContentView)

    func handleAppearanceChange() {
        let newDark = Self.detectDarkTheme()
        if newDark != dark {
            dark = newDark
            applyWindowChrome()
            invalidate()
        }
    }

    func handleMouseMove(_ pt: CGPoint) {
        let found = findZone(pt)
        let tag = found?.tag ?? ""
        let index = found?.index ?? -1
        let wasInside = inside
        inside = tag == "stage"
        if inside {
            stagePointer = CGPoint(x: pt.x / dpi - stage.minX, y: pt.y / dpi - stage.minY)
        }
        if hoverTag != tag || hoverIndex != index || wasInside != inside {
            hoverTag = tag
            hoverIndex = index
            applyHoverCursor()
            invalidate()
        }
    }

    func handleMouseExited() {
        inside = false
        hoverTag = ""
        hoverIndex = -1
        NSCursor.arrow.set()
        invalidate()
    }

    func handleScrollWheel(_ pt: CGPoint, event: NSEvent) {
        let rawDelta = event.hasPreciseScrollingDeltas ? event.scrollingDeltaY : event.scrollingDeltaY * 120.0
        if abs(rawDelta) < 0.5 { return }
        let delta = rawDelta > 0 ? max(1, Int(rawDelta.rounded())) : min(-1, Int(rawDelta.rounded()))

        let found = findZone(pt)
        let tag = found?.tag ?? ""
        if tag == "stage" {
            if family == 0 {
                if now - lastWheelCatTime > 0.25 {
                    lastWheelCatTime = now
                    doCat(7)
                }
            } else {
                if stageReset { stepPreview(0.016) }
                cast.react(0, -delta, Pocket.Vec(Double(stagePointer.x), Double(stagePointer.y)))
                badge(words.moves[2], 1.1)
            }
            return
        }
        if family == 1 && activeTab == 0 && pt.x / dpi > Self.rx {
            let nextPage = rawDelta < 0 ? 1 : 0
            if page != nextPage {
                page = nextPage
                invalidate()
            }
        }
    }

    func handleMouseDown(_ pt: CGPoint, button: Int, event: NSEvent) {
        let found = findZone(pt)
        let tag = found?.tag ?? ""
        let index = found?.index ?? -1

        if button == 0 {
            pressedTag = tag
            pressedId = index
        }

        if places && tag != "spot" && tag != "place" {
            places = false
            pressedTag = ""
            invalidate()
            return
        }

        if tag == "stage" {
            if event.modifierFlags.contains(.option) && button == 2 {
                return
            }
            let i = button == 2 ? 2 : (button == 1 ? 1 : 0)
            if family == 0 {
                doCat(4 + i)
            } else {
                doFigure(i == 2 ? (selection.isGroup ? 4 : 3) : i)
            }
            return
        }

        if tag.isEmpty && button == 0 && pt.y / dpi <= Self.titleH {
            _window?.performDrag(with: event)
        }
    }

    func handleMouseUp(_ pt: CGPoint, button: Int) {
        guard button == 0 else { return }
        guard let found = findZone(pt), found.tag == pressedTag, found.index == pressedId else {
            pressedTag = ""
            return
        }
        pressedTag = ""
        dispatch(found.tag, found.index)
    }

    func handleKeyDown(_ event: NSEvent) -> Bool {
        let keyCode = event.keyCode
        let shift = event.modifierFlags.contains(.shift)

        // Escape
        if keyCode == 53 {
            if places {
                places = false
                invalidate()
            } else {
                hidePanel()
            }
            return true
        }
        // F2
        if keyCode == 120 && selection.isFigure {
            let ml = NSEvent.mouseLocation
            let h = CursorToys.primaryScreenHeight()
            locate(CGPoint(x: round(ml.x), y: round(h - ml.y)))
            return true
        }
        // Return / Keypad Enter
        if keyCode == 36 || keyCode == 76 {
            confirm()
            return true
        }
        // Tab / Shift+Tab
        if keyCode == 48 {
            activeTab = (activeTab + (shift ? Self.tabCount - 1 : 1)) % Self.tabCount
            places = false
            invalidate()
            return true
        }
        if activeTab == 0 {
            // PageUp (116) / PageDown (121)
            if keyCode == 116 || keyCode == 121 {
                dispatch(keyCode == 116 ? "pagePrev" : "pageNext", 0)
                return true
            }
            // Left (123), Right (124), Down (125), Up (126)
            if keyCode == 123 || keyCode == 124 || keyCode == 125 || keyCode == 126 {
                family = 0
                drafts[0].kind = Partner.cat
                if family == 0 {
                    let ids = filteredIds().isEmpty ? AnimalBook.galleryIds : filteredIds()
                    let total = ids.count
                    guard total > 0 else { return true }
                    let step = keyCode == 123 ? -1 : keyCode == 124 ? 1 : keyCode == 126 ? -5 : 5
                    let cur = ids.firstIndex(of: selection.id) ?? 0
                    let next = ids[max(0, min(total - 1, cur + step))]
                    chooseId(next)
                    return true
                }
                let columns = family == 1 ? 4 : 5
                let total = family == 1 ? 23 : 16
                let offset: Int
                switch keyCode {
                case 123: offset = -1
                case 124: offset = 1
                case 126: offset = -columns
                default: offset = columns
                }
                let currentIndex = Pocket.Shelf.indexOf(selection.id)
                let next = (currentIndex + total + offset) % total
                chooseId(Pocket.Shelf.idAt(balls: family == 2, position: next))
                return true
            }
        }
        return false
    }

    func filteredIds() -> [Int] {
        let gs = AnimalBook.companionGroups
        if groupFilter >= 0 && groupFilter < gs.count { return gs[groupFilter].ids }
        return AnimalBook.galleryIds
    }

    func changedLook() {
        previewCat = nil
        onLooksChanged?()
        invalidate()
    }

    var lookIndexValid: Bool { return selection.id >= 0 && selection.id < Outfits.saved.count }

    func resetLook() {
        guard lookIndexValid else { return }
        Outfits.saved[selection.id] = PetLook.original(selection.id)
        changedLook()
    }

    func dispatch(_ tag: String, _ idx: Int) {
        StudioBreadcrumb.record("\(tag):\(idx) family=\(family) page=\(page) tab=\(activeTab)")
        switch tag {
        case "stage", "none":
            return
        case "audio":
            activeTab = 6
            invalidate()
        case "apply":
            confirm()
        case "previous":
            onPreviousRequested?()
        case "legacy":
            onHandoverRequested?()
        case "mute":
            onMuteRequested?()
        case "hide":
            hidePanel()
        case "pause":
            onPauseToggled?()
        case "quit":
            onQuitRequested?()
        case "tab":
            guard idx >= 0 && idx < Self.tabCount else { return }
            activeTab = idx
            places = false
            invalidate()
        case "family":
            selectFamily(idx)
        case "page":
            family = 0
            let pages = max(1, (filteredIds().count + 14) / 15)
            page = max(0, min(pages - 1, idx))
            invalidate()
        case "pagePrev":
            family = 0
            page = max(0, page - 1)
            invalidate()
        case "pageNext":
            family = 0
            let pages = max(1, (filteredIds().count + 14) / 15)
            page = min(pages - 1, max(0, page) + 1)
            invalidate()
        case "groupPick":
            guard family == 0, idx >= 0 && idx <= AnimalBook.companionGroups.count else { return }
            groupFilter = idx == 0 ? -1 : idx - 1
            page = 0
            let ids = filteredIds()
            if let first = ids.first, !ids.contains(selection.id) {
                drafts[family].id = first
                resetStage()
            }
            invalidate()
        case "role":
            chooseId(idx)
        case "lookEdit":
            editingLook = true
            lookTab = 0
            colorPart = 0
            previewCat = nil
            invalidate()
        case "lookBack":
            editingLook = false
            previewCat = nil
            invalidate()
        case "lookTab":
            guard idx >= 0 && idx < 3 else { return }
            lookTab = idx
            if lookTab == 2 { resetLook() }
            invalidate()
        case "lookPrint":
            if let p = PrintType(rawValue: idx), lookIndexValid,
               AnimalBook.patterns(selection.id).contains(p) {
                Outfits.saved[selection.id].printType = p
                changedLook()
            }
        case "lookPart":
            guard idx >= 0 && idx < 9 else { return }
            colorPart = idx
            invalidate()
        case "lookPaint":
            if lookIndexValid, colorPart >= 0 && colorPart < 9, idx >= 0, idx < Self.swatches.count {
                Outfits.saved[selection.id][colorPart] = 0xff000000 | Self.swatches[idx]
                changedLook()
            }
        case "lookDefault":
            if lookIndexValid, colorPart >= 0 && (colorPart < 6 || colorPart == 8) {
                Outfits.saved[selection.id][colorPart] = 0
                changedLook()
            }
        case "lookHat":
            if lookIndexValid, let h = HatType(rawValue: idx) {
                Outfits.saved[selection.id].hat = h
                changedLook()
            }
        case "lookNeck":
            if lookIndexValid, let c = CollarType(rawValue: idx) {
                Outfits.saved[selection.id].collar = c
                changedLook()
            }
        case "lookLong":
            if lookIndexValid {
                Outfits.saved[selection.id].long = idx == 1
                changedLook()
            }
        case "random":
            let ids = filteredIds()
            let total = ids.count
            var k = Int.random(in: 0..<total)
            if ids[k] == selection.id { k = (k + 1) % total }
            chooseId(ids[k])
        case "size":
            guard idx >= 0 && idx < loc.sizes.count else { return }
            drafts[family].size = idx
            resetStage()
        case "place":
            places.toggle()
            invalidate()
        case "spot":
            guard idx >= -1 && idx <= 4 else { return }
            if idx != 4 {
                drafts[family].spot = idx
                if idx >= 0 {
                    let wf = windowFrameTopLeft
                    drafts[family].pin = CGPoint(x: round(wf.midX), y: round(wf.midY))
                }
                places = false
            }
            invalidate()
        case "cat":
            doCat(idx)
        case "move":
            doFigure(idx)
        case "cursor":
            guard idx >= 0 else { return }
            if idx == CursorToys.custom && current.customCursorPath.isEmpty {
                onCustomCursorRequested?()
            } else {
                onCursorPicked?(idx)
            }
        case "cursorImport":
            onCustomCursorRequested?()
        case "smartSpace":
            onSmartSpaceToggled?()
        case "bodyOutline":
            onBodyOutlineToggled?()
        case "typingCompanion":
            onTypingCompanionToggled?()
        case "typingDistance":
            onTypingDistancePicked?(idx)
        case "reduceMotion":
            onReduceMotionToggled?()
        case "laserTrail":
            onLaserTrailToggled?()
        case "toyReaction":
            onToyReactionToggled?()
        case "quips":
            onQuipsToggled?()
        case "editQuips":
            onEditQuipsRequested?()
        case "vol":
            guard idx >= 0 && idx < Self.volLevels.count else { return }
            onVolumePicked?(idx)
        case "yarn":
            onYarnToggled?()
        case "yarnString":
            onYarnStringToggled?()
        case "reminderEnabled":
            onReminderToggled?()
        case "reminderInterval":
            guard idx >= 0 && idx < 4 else { return }
            onReminderIntervalPicked?(idx)
        case "editReminder":
            onEditRemindersRequested?()
        case "remindNow":
            onRemindNowRequested?()
        case "yarnPace":
            guard idx >= 0 && idx < 4 else { return }
            onYarnPacePicked?(idx)
        case "yarnRest":
            guard idx >= 0 && idx < 4 else { return }
            onYarnRestPicked?(idx)
        case "quipPreset":
            guard idx >= 0 && idx < 4 else { return }
            onQuipPresetPicked?(idx)
        case "quipTrigger":
            guard idx >= 0 && idx < 3 else { return }
            onQuipTriggerPicked?(idx)
        case "quipCooldown":
            guard idx >= 0 && idx < 4 else { return }
            onQuipCooldownPicked?(idx)
        case "tsundere":
            onTsundereToggled?()
        case "salaryEnabled":
            onSalaryEnabledToggled?()
        case "salaryAmount":
            onSalaryAmountEditRequested?()
        case "salaryStart":
            onSalaryStartEditRequested?()
        case "salaryEnd":
            onSalaryEndEditRequested?()
        case "salaryLunch":
            if idx >= 0, idx < SalaryCalculator.lunchChoices.count { onSalaryLunchPicked?(idx) }
        case "salaryDays":
            if idx >= 0, idx < SalaryCalculator.workDaysChoices.count { onSalaryDaysPicked?(idx) }
        case "salarySchedule":
            if idx >= 0, idx <= 2 { onSalarySchedulePicked?(idx) }
        case "salaryTest":
            onSalaryTestRequested?()
        case "speechSalary":
            onSpeechSalaryToggled?()
        case "speechQuips":
            onSpeechQuipsToggled?()
        case "speechRate":
            if idx >= 0, idx < 3 { onSpeechRatePicked?(idx) }
        case "speechPreview":
            onSpeechPreviewRequested?()
        case "vocabEnabled":
            onVocabEnabledToggled?()
        case "vocabDailyCount":
            if idx >= 0, idx < Vocab.dailyCountChoices.count { onVocabDailyCountPicked?(idx) }
        case "vocabBank":
            if idx >= 0, idx < Vocab.bankNames.count { onVocabBankPicked?(idx) }
        case "vocabInterval":
            if idx >= 0, idx < Vocab.intervalChoices.count { onVocabIntervalPicked?(idx) }
        case "vocabNow":
            onVocabNowRequested?()
        case "previewDizzy":
            queuedPreviewDemo = "dizzyFaint"
            badge(current.lang <= 1 ? "转圈晕倒" : "Dizzy faint", 3.8)
            onDesktopDemoRequested?("dizzyFaint")
        case "previewHumph":
            queuedPreviewDemo = "humph"
            badge(current.lang <= 1 ? "傲娇扭头" : "Tsundere humph", 2.4)
            onDesktopDemoRequested?("humph")
        case "moodEnabled":
            onMoodToggled?()
        case "keyPermFix":
            onOpenInputMonitoringRequested?()
        case "captureHide":
            onCaptureHideToggled?()
        case "lang":
            guard idx >= 0 && idx < AppLocale.count else { return }
            onLangPicked?(idx)
        default:
            break
        }
    }

    func handleDraw(_ ctx: CGContext, dirtyRect: CGRect) {
        ctx.saveGState()
        ctx.scaleBy(x: dpi, y: dpi)
        if !stageReset
            && dirtyRect.maxX <= (Self.rx - 6) * dpi
            && dirtyRect.minY > 94 * dpi
            && dirtyRect.maxY < 382 * dpi {
            recording = false
            Self.setQuality(ctx)
            ctx.setFillColor(paper.cgColor)
            ctx.fill(CGRect(
                x: dirtyRect.minX / dpi,
                y: dirtyRect.minY / dpi,
                width: dirtyRect.width / dpi,
                height: dirtyRect.height / dpi
            ))
            paintStage(ctx, full: false)
            ctx.restoreGState()
            return
        }
        renderTo(context: ctx, darkMode: dark, recordZones: true)
        ctx.restoreGState()
    }

    // MARK: - Headless Snapshot (for --test visual & layout verification)

    func snapshot(state s: State, tab: Int, darkMode: Bool) -> PixelBuffer {
        beginDraft(s)
        activeTab = tab
        now = 1.0
        stepPreview(0.016)
        return frame(scale: max(1.0, CGFloat(s.dpi)), darkMode: darkMode)
    }

    func frame(scale sc: CGFloat, darkMode: Bool) -> PixelBuffer {
        let w = Int(ceil(Self.logicalW * sc))
        let h = Int(ceil(Self.logicalH * sc))
        let buf = PixelBuffer(width: w, height: h)
        let ctx = buf.context
        ctx.saveGState()
        ctx.scaleBy(x: sc, y: sc)
        renderTo(context: ctx, darkMode: darkMode, recordZones: true)
        ctx.restoreGState()
        return buf
    }
}

// MARK: - Borderless Keyable Panel Window

private final class StudioPanelWindow: NSWindow {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
}

// MARK: - Flipped CoreGraphics Studio View

private final class StudioContentView: NSView {
    weak var owner: StudioWindow?
    private var trackingArea: NSTrackingArea?

    override var isFlipped: Bool { true }
    override var acceptsFirstResponder: Bool { true }
    override var mouseDownCanMoveWindow: Bool { false }

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        wantsLayer = true
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let existing = trackingArea {
            removeTrackingArea(existing)
        }
        let area = NSTrackingArea(
            rect: bounds,
            options: [.mouseMoved, .mouseEnteredAndExited, .cursorUpdate, .activeAlways, .inVisibleRect],
            owner: self,
            userInfo: nil
        )
        addTrackingArea(area)
        trackingArea = area
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        owner?.handleAppearanceChange()
    }

    override func draw(_ dirtyRect: NSRect) {
        guard let ctx = NSGraphicsContext.current?.cgContext, let owner else { return }
        owner.handleDraw(ctx, dirtyRect: dirtyRect)
    }

    override func cursorUpdate(with event: NSEvent) {
        owner?.applyHoverCursor()
    }

    override func mouseMoved(with event: NSEvent) {
        let pt = convert(event.locationInWindow, from: nil)
        owner?.handleMouseMove(pt)
    }

    override func mouseDragged(with event: NSEvent) {
        let pt = convert(event.locationInWindow, from: nil)
        owner?.handleMouseMove(pt)
    }

    override func mouseExited(with event: NSEvent) {
        owner?.handleMouseExited()
    }

    override func mouseDown(with event: NSEvent) {
        let pt = convert(event.locationInWindow, from: nil)
        owner?.handleMouseDown(pt, button: 0, event: event)
    }

    override func mouseUp(with event: NSEvent) {
        let pt = convert(event.locationInWindow, from: nil)
        owner?.handleMouseUp(pt, button: 0)
    }

    override func rightMouseDown(with event: NSEvent) {
        let pt = convert(event.locationInWindow, from: nil)
        owner?.handleMouseDown(pt, button: 1, event: event)
    }

    override func otherMouseDown(with event: NSEvent) {
        let pt = convert(event.locationInWindow, from: nil)
        if event.buttonNumber == 2 {
            owner?.handleMouseDown(pt, button: 2, event: event)
        }
    }

    override func scrollWheel(with event: NSEvent) {
        let pt = convert(event.locationInWindow, from: nil)
        owner?.handleScrollWheel(pt, event: event)
    }

    override func keyDown(with event: NSEvent) {
        if owner?.handleKeyDown(event) == true {
            return
        }
        super.keyDown(with: event)
    }
}
