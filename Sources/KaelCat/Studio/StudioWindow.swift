import Foundation
import AppKit
import CoreGraphics

// KaelCat Studio — modern frameless control panel with a live 60fps 3D companion stage.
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
        var textPolicy: Int = 0
        var pointerKeepClear: Bool = true
        var pointerDragGuard: Bool = true
        var clickMark: Bool = true
        var autoCheckUpdates: Bool = true
        var updateStatus: String = ""
        var updateAvailable: Bool = false
    }

    // Callbacks (closures matching C# events)
    var onChosen: ((Partner) -> Void)?
    var onPreviousRequested: (() -> Void)?
    var onHandoverRequested: (() -> Void)?
    var onMuteRequested: (() -> Void)?
    var onRolePreviewed: ((Int) -> Void)?
    var onPreviewSound: ((Kitten, Int) -> Void)?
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
    var onSpotPicked: ((Int, CGPoint) -> Void)?
    var onPointerPolicyPicked: ((Int) -> Void)?
    var onPointerKeepClearToggled: (() -> Void)?
    var onPointerDragGuardToggled: (() -> Void)?
    var onClickMarkToggled: (() -> Void)?
    var onAutoCheckUpdatesToggled: (() -> Void)?
    var onCheckUpdatesRequested: (() -> Void)?
    var onOpenUpdateRequested: (() -> Void)?

    // MARK: - Appearance Draft State (never touches Outfits.saved until saved)
    struct LookDraftEdit {
        var id: Int
        var before: PetLook
        var after: PetLook
    }
    var draftLooks: [PetLook] = []
    var lookUndoStack: [LookDraftEdit] = []
    var lookRedoStack: [LookDraftEdit] = []
    private var spotPickTimer: Timer? = nil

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
    var drafts: [Partner] = Array(repeating: Partner.make(Partner.cat, 0), count: 4)
    var family: Int = 0 // Animal companions only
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
    static let tabCount = 8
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
    private var stageDisplayLink: AnyObject?
    private var currentTimerIntervalMs: Int = 0
    private var previewAccumDt: Double = 0
    private var lastStageTickUptime: CFTimeInterval = 0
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
        win.title = "KaelCat Studio"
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
        layer.cornerRadius = 20
        layer.masksToBounds = true
        layer.borderWidth = 1.0
        layer.borderColor = (dark ? Self.c(0x3a404d) : Self.c(0xd6dae2)).cgColor
    }

    private(set) var fullRedrawRequestCount: Int = 0

    func invalidate() {
        fullRedrawRequestCount += 1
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
        guard current.moodLabel != moodLabel || current.keyPermIssue != keyPermIssue else { return }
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
        spotPickTimer?.invalidate()
        spotPickTimer = nil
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
        currentTimerIntervalMs = intervalMs
        if stageTimer != nil || stageDisplayLink != nil { return }
        previewAccumDt = 0
        lastStageTickUptime = ProcessInfo.processInfo.systemUptime
        if #available(macOS 14.0, *), let view = contentView {
            let dl = view.displayLink(target: self, selector: #selector(onStageDisplayLink(_:)))
            dl.add(to: .main, forMode: .common)
            stageDisplayLink = dl
            return
        }
        let timer = Timer(timeInterval: 1.0 / 60.0, repeats: true) { [weak self] _ in
            self?.onStageTick()
        }
        RunLoop.main.add(timer, forMode: .common)
        stageTimer = timer
    }

    @available(macOS 14.0, *)
    @objc private func onStageDisplayLink(_ sender: CADisplayLink) {
        onStageTick()
    }

    private func stopStageTimer() {
        stageTimer?.invalidate()
        stageTimer = nil
        if #available(macOS 14.0, *), let dl = stageDisplayLink as? CADisplayLink {
            dl.invalidate()
        }
        stageDisplayLink = nil
        currentTimerIntervalMs = 0
        previewAccumDt = 0
        lastStageTickUptime = 0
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
        resetLookDraftBuffer()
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
        // Only animal companions are selectable.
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
        stepPreview(0.016)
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
        let delta = lastStageTickUptime == 0
            ? (1.0 / 60.0)
            : max(0.001, min(0.1, time - lastStageTickUptime))
        lastStageTickUptime = time
        previewAccumDt += delta

        let calm = previewKitten.state == "idle" || previewKitten.state == "sit"
        let targetDt: Double
        if previewKitten.state == "sleep" {
            targetDt = 1.0 / 20.0
        } else if calm && !inside && currentActionLabel.isEmpty {
            targetDt = 1.0 / 30.0
        } else {
            targetDt = 1.0 / 60.0
        }
        currentTimerIntervalMs = Int((targetDt * 1000).rounded())

        // Advance only in whole multiples of the display frame period so steps are
        // uniform and never cause partial-frame speed changes or catch-up lurches.
        if previewAccumDt + 0.001 >= targetDt {
            let dt = min(0.05, previewAccumDt)
            previewAccumDt = max(0, previewAccumDt - targetDt)
            if previewAccumDt > targetDt { previewAccumDt = 0 }
            lastTick = time
            stepPreview(dt)
            invalidateStage()
        }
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


    func trySound() {
                doCat(3)
    
    }

    func chooseId(_ id: Int) {
        family = 0
        drafts[0].kind = Partner.cat
        var candidate = drafts[0]
        candidate.id = id
        guard candidate.isValid else { return }
        drafts[0].id = id
        editingLook = false
        resetLookDraftBuffer()
        colorPart = 0
        let ids = filteredIds()
        page = ids.firstIndex(of: id).map { max(0, $0 / 15) } ?? 0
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
                        if now - lastWheelCatTime > 0.25 {
                lastWheelCatTime = now
                doCat(7)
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
                        doCat(4 + i)
        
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
                                let ids = filteredIds().isEmpty ? AnimalBook.galleryIds : filteredIds()
                let total = ids.count
                guard total > 0 else { return true }
                let step = keyCode == 123 ? -1 : keyCode == 124 ? 1 : keyCode == 126 ? -5 : 5
                let cur = ids.firstIndex(of: selection.id) ?? 0
                let next = ids[max(0, min(total - 1, cur + step))]
                chooseId(next)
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
        // Draft edit only: update the stage preview without touching desktop Outfits or disk.
        if previewCat == nil { previewCat = Cat(density: 3) }
        previewCat?.lookOverride = draftLook(for: selection.id)
        invalidate()
    }

    var lookIndexValid: Bool { return selection.id >= 0 && selection.id < Outfits.saved.count }

    var hasUnsavedLookChanges: Bool {
        guard draftLooks.count == Outfits.saved.count else { return false }
        for i in 0..<draftLooks.count where draftLooks[i] != Outfits.saved[i] { return true }
        return false
    }

    func resetLookDraftBuffer() {
        Outfits.ensureSize()
        draftLooks = Outfits.saved
        lookUndoStack.removeAll()
        lookRedoStack.removeAll()
        previewCat?.lookOverride = nil
    }

    func draftLook(for id: Int) -> PetLook {
        if id >= 0 && id < draftLooks.count { return draftLooks[id] }
        return id >= 0 && id < Outfits.saved.count ? Outfits.saved[id] : PetLook.original(id)
    }

    func editDraftLook(_ id: Int, _ mutate: (inout PetLook) -> Void) {
        guard id >= 0 && id < Outfits.saved.count else { return }
        if draftLooks.count != Outfits.saved.count { resetLookDraftBuffer() }
        let before = draftLooks[id]
        var next = before
        mutate(&next)
        guard next != before else { return }
        draftLooks[id] = next
        lookUndoStack.append(LookDraftEdit(id: id, before: before, after: next))
        if lookUndoStack.count > 100 { lookUndoStack.removeFirst() }
        lookRedoStack.removeAll()
        changedLook()
    }

    func undoLookDraft() {
        guard let last = lookUndoStack.popLast() else { return }
        if last.id >= 0 && last.id < draftLooks.count {
            draftLooks[last.id] = last.before
            lookRedoStack.append(last)
            changedLook()
        }
    }

    func redoLookDraft() {
        guard let last = lookRedoStack.popLast() else { return }
        if last.id >= 0 && last.id < draftLooks.count {
            draftLooks[last.id] = last.after
            lookUndoStack.append(last)
            changedLook()
        }
    }

    func saveLookDraft() {
        Outfits.ensureSize()
        guard draftLooks.count == Outfits.saved.count else { return }
        var changed = false
        for i in 0..<draftLooks.count where draftLooks[i] != Outfits.saved[i] {
            Outfits.saved[i] = draftLooks[i]
            changed = true
        }
        lookUndoStack.removeAll()
        lookRedoStack.removeAll()
        previewCat?.lookOverride = nil
        if changed { onLooksChanged?() }
        badge(t("搭配已保存", "Look saved"), 2.0)
        invalidate()
    }

    func randomizeDraftLook() {
        guard lookIndexValid else { return }
        let id = selection.id
        let patterns = AnimalBook.patterns(id)
        let irisChoices = [2, 9, 14, 15, 16, 17]
        editDraftLook(id) { v in
            v.printType = patterns.randomElement() ?? .natural
            v[0] = 0xff000000 | Self.swatches[Int.random(in: 1..<Self.swatches.count)]
            v[1] = Bool.random() ? 0 : (0xff000000 | Self.swatches[Int.random(in: 0...1)])
            v[2] = 0xff000000 | Self.swatches[Int.random(in: 2..<9)]
            v[3] = 0xff000000 | Self.swatches[irisChoices.randomElement() ?? 14]
            v[4] = Bool.random() ? 0 : (0xff000000 | Self.swatches[Int.random(in: 2..<10)])
            v.hat = Bool.random() && Double.random(in: 0...1) < 0.45 ? HatType(rawValue: Int.random(in: 1...4)) ?? .none : .none
            v.collar = Double.random(in: 0...1) < 0.5 ? CollarType(rawValue: Int.random(in: 1...4)) ?? .none : .none
        }
    }

    func resetLook() {
        guard lookIndexValid else { return }
        let id = selection.id
        editDraftLook(id) { v in v = PetLook.original(id) }
    }


    // Pure lookup for bundled legal documents (also falls back to repo root for `swift run`).
    // idx 0 -> LICENSE (upstream MIT), idx 1 -> EULA.txt (or EULA.en.txt when preferEnglish), idx 2 -> NOTICE.txt
    static func licenseDocumentURL(index: Int, preferEnglish: Bool = false) -> URL? {
        let name: String
        switch index {
        case 0: name = "LICENSE"
        case 1: name = preferEnglish ? "EULA.en.txt" : "EULA.txt"
        case 2: name = "NOTICE.txt"
        default: return nil
        }
        let fm = FileManager.default
        if let res = Bundle.main.resourceURL {
            let u = res.appendingPathComponent(name)
            if fm.fileExists(atPath: u.path) { return u }
        }
        let cwdURL = URL(fileURLWithPath: fm.currentDirectoryPath)
        let cwd = cwdURL.appendingPathComponent(name)
        if fm.fileExists(atPath: cwd.path) { return cwd }
        let legalSub = cwdURL.appendingPathComponent("legal").appendingPathComponent(name)
        if fm.fileExists(atPath: legalSub.path) { return legalSub }
        // Graceful fallback if a build only bundled Chinese EULA.txt.
        if preferEnglish && index == 1 { return Self.licenseDocumentURL(index: 1, preferEnglish: false) }
        return nil
    }

    func openLicenseDocument(index: Int) {
        guard let url = Self.licenseDocumentURL(index: index, preferEnglish: current.lang >= 2) else { return }
        // Never spawn external viewers during automated checks or screenshot export runs.
        if CommandLine.arguments.contains("--test") || ProcessInfo.processInfo.environment["KAELCAT_PORTRAIT_DIR"] != nil {
            return
        }
        NSWorkspace.shared.open(url)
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
        case "openLicense":
            openLicenseDocument(index: idx)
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
                drafts[0].id = first
                resetStage()
            }
            invalidate()
        case "role":
            chooseId(idx)
        case "lookEdit":
            resetLookDraftBuffer()
            editingLook = true
            lookTab = 0
            colorPart = 0
            invalidate()
        case "lookBack":
            editingLook = false
            resetLookDraftBuffer()
            invalidate()
        case "lookTab":
            guard idx >= 0 && idx < 3 else { return }
            lookTab = idx
            invalidate()
        case "lookPrint":
            if let p = PrintType(rawValue: idx), lookIndexValid,
               AnimalBook.patterns(selection.id).contains(p) {
                editDraftLook(selection.id) { $0.printType = p }
            }
        case "lookPart":
            guard idx >= 0 && idx < 9 else { return }
            colorPart = idx
            invalidate()
        case "lookPaint":
            if lookIndexValid, colorPart >= 0 && colorPart < 9, idx >= 0, idx < Self.swatches.count {
                let col = colorPart
                editDraftLook(selection.id) { $0[col] = 0xff000000 | Self.swatches[idx] }
            }
        case "lookDefault":
            if lookIndexValid, colorPart >= 0 && (colorPart < 6 || colorPart == 8) {
                let col = colorPart
                editDraftLook(selection.id) { $0[col] = 0 }
            }
        case "lookHat":
            if lookIndexValid, let h = HatType(rawValue: idx) {
                editDraftLook(selection.id) { $0.hat = h }
            }
        case "lookNeck":
            if lookIndexValid, let c = CollarType(rawValue: idx) {
                editDraftLook(selection.id) { $0.collar = c }
            }
        case "lookLong":
            if lookIndexValid {
                editDraftLook(selection.id) { $0.long = idx == 1 }
            }
        case "lookUndo":
            undoLookDraft()
        case "lookRedo":
            redoLookDraft()
        case "lookRandom":
            randomizeDraftLook()
        case "lookSave":
            saveLookDraft()
        case "resetLook", "lookResetDraft":
            resetLook()
        case "random":
            let ids = filteredIds()
            let total = ids.count
            var k = Int.random(in: 0..<total)
            if ids[k] == selection.id { k = (k + 1) % total }
            chooseId(ids[k])
        case "size":
            guard idx >= 0 && idx < loc.sizes.count else { return }
            drafts[0].size = idx
            resetStage()
        case "place":
            applySpotSelection(drafts[0].spot == Partner.spotCustom ? Partner.spotSmart : Partner.spotCustom)
        case "spot":
            applySpotSelection(idx >= -3 && idx <= 4 ? idx : Partner.spotSmart)
        case "spotMode":
            let map = [Partner.spotClassic, Partner.spotPlayful, Partner.spotSmart, Partner.spotCustom]
            guard idx >= 0 && idx < map.count else { return }
            applySpotSelection(map[idx])
        case "spotCorner":
            guard idx >= 0 && idx <= 3 else { return }
            applySpotSelection(idx)
        case "spotPick":
            beginTimedSpotPick()
        case "textPolicy":
            guard idx >= 0 && idx <= 2 else { return }
            current.textPolicy = idx
            onPointerPolicyPicked?(idx)
            invalidate()
        case "pointerKeepClear":
            current.pointerKeepClear.toggle()
            onPointerKeepClearToggled?()
            invalidate()
        case "pointerDragGuard":
            current.pointerDragGuard.toggle()
            onPointerDragGuardToggled?()
            invalidate()
        case "clickMark":
            current.clickMark.toggle()
            onClickMarkToggled?()
            invalidate()
        case "autoUpdate":
            current.autoCheckUpdates.toggle()
            onAutoCheckUpdatesToggled?()
            invalidate()
        case "checkUpdate":
            onCheckUpdatesRequested?()
            invalidate()
        case "openUpdate":
            onOpenUpdateRequested?()
            invalidate()
        case "cat":
            doCat(idx)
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

    func applySpotSelection(_ spot: Int, pin: CGPoint? = nil) {
        let clampedSpot = max(Partner.spotClassic, min(Partner.spotCustom, spot))
        drafts[0].spot = clampedSpot
        if clampedSpot == Partner.spotCustom {
            drafts[0].pin = pin ?? (drafts[0].pin == .zero ? GlobalInput.cursorTopLeft() : drafts[0].pin)
        } else {
            drafts[0].pin = .zero
        }
        onSpotPicked?(clampedSpot, drafts[0].pin)
        badge(drafts[0].modeLabel(lang: current.lang), 2.2)
        invalidate()
    }

    private func beginTimedSpotPick() {
        spotPickTimer?.invalidate()
        badge(t("3 秒后将鼠标停放到目标位置…", "Move mouse to target within 3s…"), 3.4)
        if CommandLine.arguments.contains("--test") || ProcessInfo.processInfo.environment["KAELCAT_PORTRAIT_DIR"] != nil {
            let pt = GlobalInput.cursorTopLeft()
            applySpotSelection(Partner.spotCustom, pin: pt)
            return
        }
        spotPickTimer = Timer.scheduledTimer(withTimeInterval: 3.0, repeats: false) { [weak self] _ in
            guard let self else { return }
            let pt = GlobalInput.cursorTopLeft()
            self.applySpotSelection(Partner.spotCustom, pin: pt)
        }
        if let timer = spotPickTimer {
            RunLoop.main.add(timer, forMode: .common)
        }
    }

    func handleDraw(_ ctx: CGContext, dirtyRect: CGRect) {
        ctx.saveGState()
        ctx.scaleBy(x: dpi, y: dpi)
        colors(dark)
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
