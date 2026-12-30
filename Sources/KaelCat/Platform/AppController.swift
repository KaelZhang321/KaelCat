import Foundation
import AppKit
import CryptoKit
import UniformTypeIdentifiers

/// Native macOS application controller — 1:1 port of `Desktop.cs`, `Integration.cs` & `Renderer.cs`.
final class AppController: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private static let coats = AppLocale.all[0].coats
    private static let actions = [
        "idle", "walk", "run", "pawLeft", "pawRight", "pawBoth", "stretch",
        "loading", "roll", "meow", "purr360", "spinFall", "sit", "lieDown", "sleep", "wake"
    ]
    private static let levels = [0, 15, 35, 65, 100]
    private static let testFrames = 512 + 24 * AnimalBook.galleryIds.count // dynamic
    private var testCoats: [Int] { AnimalBook.galleryIds }

    private struct FrameSample {
        var pointer: CGPoint = .zero
        var press: Int = 0
        var raw: Int = 0
        var scroll: Int = 0
        var volume: Int = 0
        var toy: Int = 0
        var grab: Bool = false
        var busy: Bool = false
        var reset: Bool = false
        var toyReaction: Bool = true
        var demo: String = ""
        var time: Double = 0
        var dt: Double = 0.016
        var buttons: Int = 0
        var goalX: Double? = nil
        var goalY: Double? = nil
        var tether: Bool = false
        var reach: Double = Pursuit.radius
        var stationary: Bool = false
    }

    private struct RenderPose {
        var origin: CGPoint = .zero
        var state: String = "idle"
        var hit: Int = 0
        var voice: Bool = false
        var motionCue: String? = nil
        var ball: CGPoint? = nil
    }

    // Core engines
    private let kitten = Kitten()
    private var catModel: Cat?
    private var catDensity: Int = 0
    private let roster = Roster()
    private let effects: Effects
    private let globalInput = GlobalInput()

    // Windows & UI
    private var catOverlay: DesktopOverlayWindow?
    private var catBuffers: [PixelBuffer?] = [nil, nil]
    private var catBufferIdx: Int = 0
    private var catBuffer: PixelBuffer? { catBuffers[catBufferIdx] }
    private var side: Int = 0
    private lazy var studio = StudioWindow()
    private var laserOverlay: LaserOverlay?
    private var yarnStringOverlay: YarnStringOverlay?
    private let yarnStringPhysics = YarnStringPhysics()
    private let yarnPlay = YarnPlayController()
    private var yarnPounceKickArmed = true
    private var yarnStrikeSeed: UInt64 = 0x51ed270b8a7d9c3b
    private var statusItem: NSStatusItem?
    private var statusMenu = NSMenu()

    // State & preferences
    private let testMode: Bool
    private let openOnLaunch: Bool
    private let startOnDesktop: Bool
    private let startTime = CFAbsoluteTimeGetCurrent()
    private var timer: Timer?
    private var currentIntervalMs: Double = 10

    private var area: CGRect = CGRect(x: 0, y: 0, width: 1440, height: 900)
    private var pocketArea: CGRect = .zero
    private var currentScreenID: CGDirectDisplayID = 0
    private var scale: Double = 1.16
    private var dpi: CGFloat = 1.0

    private var coat: Int = 0
    private var selected: Int = 1
    private var lang: Int = 0
    private var cursorToy: Int = 0
    private var customCursorPath: String = ""
    private var yarn: Bool = true
    private var hideFromCapture: Bool = true
    private var laserTrail: Bool = true
    private var yarnStringEnabled: Bool = true
    private var toyReaction: Bool = true
    private var quipsEnabled: Bool = true
    private var typingCompanion: Bool = true
    private var typingDistance: Int = 2
    private var reduceMotion: Bool = false
    private var bodyOutline: Bool = true
    private var smartSpace: Bool = false
    private var keepOutRects: [CGRect] = []
    private var keepOutScanAt: Double = -10
    private var quipLines: [String] = Quips.defaultLines
    private var quipQueue: [String] = []
    private var lastQuipShownAt: Double = -1000
    private var quipTriggeredByReturn = false
    private var currentQuip: String? = nil
    private var lastQuip: String? = nil
    private var quipStart: Double = 0
    private var quipDuration: Double = 4.2
    private var nextQuipAt: Double = 0
    private var quipBubble: QuipBubble?
    // Health reminders (sedentary / hydration)
    private var reminderEnabled: Bool = true
    private var reminderIntervalIndex: Int = 1
    private var reminderLines: [String] = HealthReminders.defaultLines
    private let reminderScheduler = ReminderScheduler()
    private var reminderBubble: QuipBubble?
    private var featureBubble: QuipBubble?
    private var featureText: String? = nil
    private var featureBadge: String = ""
    private var featureStart: Double = 0
    private var featureDuration: Double = 0
    private var featurePriority: Int = 0
    private var tsundereEnabled: Bool = true
    private var salaryEnabled: Bool = false
    private var salaryConfig = SalaryConfig()
    private var salaryTestText: String = ""
    private var speechSalaryEnabled: Bool = true
    private var speechQuipsEnabled: Bool = false
    private var speechRateIndex: Int = 1
    private lazy var speech = SpeechManager()
    private var vocabEnabled: Bool = false
    private var vocabDailyCountIndex: Int = 1
    private var vocabBankIndex: Int = 0
    private var vocabIntervalIndex: Int = 1
    private var vocabProgress = VocabProgress()
    private var tsundereTracker = MouseGestureTracker()
    private var lastTsundereAt: Double = -1000
    private var pokeTimes: [Double] = []
    private var currentReminder: String? = nil
    private var reminderStart: Double = 0
    private var reminderDuration: Double = 6.0
    private var pendingReminderDemo: String? = nil
    // Reserved shared settings for companion features (persisted indices 16-23)
    private var yarnPace: Int = 1
    private var yarnRestChoice: Int = 1
    private var quipPreset: Int = 0
    private var quipTriggerMode: Int = 0
    private var quipCooldownIndex: Int = 1
    private var moodEnabled: Bool = true
    private let mood = MoodModel()
    private var nextMoodActionAt: Double = 0
    private var moodNapArmed = true
    private var lastPointerForMood: CGPoint = .zero
    private var lastPointerMoveTime: Double = -1e9
    // CPU-saving poll caches (avoid 100Hz SkyLight cursor IPC & 100Hz Calendar lookups)
    private var cachedCursorKind: PointerCursorKind = .normal
    private var lastCursorKindPollAt: Double = -1
    private var lastCursorKindPt: CGPoint = CGPoint(x: -99999, y: -99999)
    private var lastSalaryPollAt: Double = -1
    private var lastTsunderePt: CGPoint = CGPoint(x: -99999, y: -99999)
    private var prevYarnPlayEngaged = false

    private var paused: Bool = false
    private var ready: Bool = false
    private var drawing: Bool = false
    private var started: Bool = false
    private var shuttingDown: Bool = false
    private var menuOpen: Bool = false
    private var firstRun: Bool = false
    private var saved: Bool = true
    private var artReady: Bool = true
    private var privacyReady: Bool = true

    private var count: Int = 0
    private var priorButtons: Int = 0
    private var lastTime: Double = 0
    private var raiseTime: Double = 0
    private var ignoreThrough: Double = 0
    private var anchor: CGPoint = .zero
    private var dragging: Bool = false
    private var demo: String = ""

    // Typing companion mode: while the keyboard is being used, the kitten moves up
    // and plays on its own a fixed distance above the mouse cursor, so it never
    // covers the text line being typed. Only keystroke timing is observed.
    private static let typingLingerSeconds: Double = 2.5
    private static let typingHoldDistance: Double = 88.0 // logical points above the cursor
    private static let typingDistances: [Double] = [56.0, 72.0, 88.0]
    private static let typingMinClearance: Double = 72.0
    private static let typingTopMargin: Double = 56.0
    private static let typingSelfPlayActions = [
        "wash", "knead", "earScratch", "peekBug", "stretch", "purr360", "pounce", "meow"
    ]
    private var lastKeystrokeTime: Double = -1e9
    private var typingPlayTimer: Double = 0
    private var typingPlayIndex: Int = -1

    // Companion modes, pointer anti-distraction and self-update settings (persisted indices 33-38)
    private var pointerGuardState = PointerGuard()
    private var pointerTextPolicy: Int = 0
    private var pointerKeepClear: Bool = true
    private var pointerDragGuard: Bool = true
    private var clickMarkEnabled: Bool = true
    private var autoCheckUpdates: Bool = true
    private var lastUpdateCheckEpoch: Double = 0
    private var updateStatusText: String = ""
    private var updateAvailable: Bool = false
    private var updatePageURL: URL? = nil
    private var updateCheckInFlight: Bool = false
    private var classicSide: Double = 1
    private var markOverlay: DesktopOverlayWindow? = nil
    private var markBuffer: PixelBuffer? = nil
    private var markSide: Int = 0

    private var seenActions = Set<String>()

    private var configDir: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Library/Application Support")
        // Keep legacy Application Support folder name so existing user settings/quips/looks survive the KaelCat rename.
        return base.appendingPathComponent("PawCursorFusion", isDirectory: true)
    }
    private var configFile: URL { configDir.appendingPathComponent("settings.txt") }
    private var partnerFile: URL { configDir.appendingPathComponent("partners.txt") }
    private var quipFile: URL { configDir.appendingPathComponent("quips.txt") }
    private var reminderFile: URL { configDir.appendingPathComponent("reminders.txt") }
    private var salaryFile: URL { configDir.appendingPathComponent("salary.json") }
    private var vocabFile: URL { configDir.appendingPathComponent("vocab-state.json") }

    init(testMode: Bool = false, openOnLaunch: Bool = false, startOnDesktop: Bool = false) {
        self.testMode = testMode
        self.openOnLaunch = openOnLaunch
        self.startOnDesktop = startOnDesktop
        self.effects = Effects(testing: testMode)
        super.init()
    }

    private func elapsed() -> Double {
        return CFAbsoluteTimeGetCurrent() - startTime
    }

    // MARK: - Artwork Integrity Verification

    static func sha256Hex(of data: Data) -> String {
        let digest = SHA256.hash(data: data)
        return digest.map { String(format: "%02X", $0) }.joined()
    }

    static func hasArtwork() -> Bool {
        return ResourceLoader.loadAssetData("cat1.png") != nil
    }


    // MARK: - Application Lifecycle

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        catOverlay = DesktopOverlayWindow(title: "KaelCat")
        markOverlay = DesktopOverlayWindow(title: "KaelCat Click")
        laserOverlay = LaserOverlay()
        yarnStringOverlay = YarnStringOverlay()
        quipBubble = QuipBubble()
        reminderBubble = QuipBubble()
        featureBubble = QuipBubble()

        connectPartners()
        loadOptions()
        salaryConfig = SalaryCalculator.load(from: salaryFile)
        applySpeechRate()
        vocabProgress = Vocab.loadProgress(from: vocabFile)
        applyYarnPace()
        setupStatusItem()
        setupGlobalInput()
        NSLog("KaelCat: keyboard rhythm monitor ready=%d, inputMonitoringGranted=%d",
              globalInput.keyMonitorReady ? 1 : 0, GlobalInput.inputMonitoringGranted ? 1 : 0)
        applyCaptureAffinity()
        applyCursorToy()

        started = true
        if firstRun { saveOptions() }
        scheduleTimer(intervalMs: 16.6)

        if openOnLaunch || (firstRun && !startOnDesktop) {
            toggleStudio()
        }

        // Listen for second-instance IPC notifications (open studio / exit / desktop)
        let dnc = DistributedNotificationCenter.default()
        dnc.addObserver(self, selector: #selector(onExternalOpen), name: Notification.Name("com.pawcursor.macos.open"), object: nil)
        dnc.addObserver(self, selector: #selector(onExternalDesktop), name: Notification.Name("com.pawcursor.macos.desktop"), object: nil)
        dnc.addObserver(self, selector: #selector(onExternalExit), name: Notification.Name("com.pawcursor.macos.exit"), object: nil)
    }

    func applicationWillTerminate(_ notification: Notification) {
        cleanup()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        return false
    }

    @objc private func onExternalOpen() {
        if studio.isVisible { studio.activateWindow() } else { toggleStudio() }
    }

    @objc private func onExternalDesktop() {
        if studio.isVisible { studio.hidePanel() }
    }

    @objc private func onExternalExit() {
        quitApp()
    }

    func quitApp() {
        if shuttingDown { return }
        shuttingDown = true
        cleanup()
        NSApp.terminate(nil)
    }

    private func cleanup() {
        timer?.invalidate()
        timer = nil
        globalInput.stop()
        CursorToys.restore()
        laserOverlay?.hideOverlay()
        laserOverlay?.dispose()
        yarnStringOverlay?.hideOverlay()
        yarnStringOverlay?.dispose()
        catOverlay?.dispose()
        quipBubble?.dispose()
        quipBubble = nil
        reminderBubble?.dispose()
        reminderBubble = nil
        featureBubble?.dispose()
        featureBubble = nil
        studio.dispose()
        effects.dispose()
        catModel = nil
        catBuffers = [nil, nil]
        catBufferIdx = 0
        if let item = statusItem {
            NSStatusBar.system.removeStatusItem(item)
            statusItem = nil
        }
    }

    // MARK: - Menu Bar Status Item

    private func setupStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let button = item.button {
            button.image = makeMenuBarIcon()
            button.image?.isTemplate = true
            button.toolTip = "KaelCat · \(Words(lang).name(roster.current))  ⌥P"
            button.target = self
            button.action = #selector(onStatusBarClicked(_:))
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        }
        statusMenu.delegate = self
        statusItem = item
    }

    private func makeMenuBarIcon() -> NSImage {
        let size = NSSize(width: 18, height: 18)
        let img = NSImage(size: size)
        img.lockFocus()
        NSColor.black.setFill()
        // Crisp minimalist cat paw silhouette matching Studio's DrawPawIcon
        let cx: CGFloat = 9.0, cy: CGFloat = 10.2, s: CGFloat = 0.92
        NSBezierPath(ovalIn: NSRect(x: cx - 4.8 * s, y: 18 - (cy + 6.4 * s), width: 9.6 * s, height: 7.0 * s)).fill()
        NSBezierPath(ovalIn: NSRect(x: cx - 6.8 * s, y: 18 - (cy - 1.6 * s), width: 3.4 * s, height: 4.0 * s)).fill()
        NSBezierPath(ovalIn: NSRect(x: cx - 1.8 * s, y: 18 - (cy - 3.4 * s), width: 3.6 * s, height: 4.2 * s)).fill()
        NSBezierPath(ovalIn: NSRect(x: cx + 3.2 * s, y: 18 - (cy - 1.6 * s), width: 3.4 * s, height: 4.0 * s)).fill()
        img.unlockFocus()
        img.isTemplate = true
        return img
    }

    @objc private func onStatusBarClicked(_ sender: Any?) {
        guard let event = NSApp.currentEvent else {
            toggleStudio()
            return
        }
        if event.type == .rightMouseUp || event.modifierFlags.contains(.control) {
            rebuildStatusMenu()
            statusItem?.menu = statusMenu
            statusItem?.button?.performClick(nil)
            statusItem?.menu = nil
        } else {
            toggleStudio()
        }
    }

    private func rebuildStatusMenu() {
        statusMenu.removeAllItems()
        let words = Words(lang)
        let loc = AppLocale.get(lang)

        let openItem = NSMenuItem(title: words.show, action: #selector(menuOpenStudio), keyEquivalent: "p")
        openItem.keyEquivalentModifierMask = [.option]
        openItem.target = self
        statusMenu.addItem(openItem)

        if roster.hasPrevious && roster.previous.kind == Partner.cat {
            let prevItem = NSMenuItem(
                title: "\(words.switchBack)  \(words.name(roster.previous))",
                action: #selector(menuReturnPrevious),
                keyEquivalent: ""
            )
            prevItem.target = self
            statusMenu.addItem(prevItem)
        }

        statusMenu.addItem(.separator())

        let pauseItem = NSMenuItem(
            title: paused ? words.resume : words.pause,
            action: #selector(menuTogglePause),
            keyEquivalent: ""
        )
        pauseItem.target = self
        statusMenu.addItem(pauseItem)

        let muteItem = NSMenuItem(
            title: roster.muted ? words.soundOn : words.muteAll,
            action: #selector(menuToggleMute),
            keyEquivalent: ""
        )
        muteItem.target = self
        statusMenu.addItem(muteItem)

        statusMenu.addItem(.separator())

        let quitItem = NSMenuItem(title: loc.quit, action: #selector(menuQuit), keyEquivalent: "q")
        quitItem.target = self
        statusMenu.addItem(quitItem)
    }

    func menuWillOpen(_ menu: NSMenu) {
        menuOpen = true
        flushInput()
    }

    func menuDidClose(_ menu: NSMenu) {
        menuOpen = false
        if !shuttingDown { flushInput() }
    }

    @objc private func menuOpenStudio() {
        if studio.isVisible { studio.activateWindow() } else { toggleStudio() }
    }
    @objc private func menuReturnPrevious() { returnToPrevious() }
    @objc private func menuTogglePause() { togglePause() }
    @objc private func menuToggleMute() { toggleMute() }
    @objc private func menuQuit() { quitApp() }

    // MARK: - Global Input & Hotkey

    private func setupGlobalInput() {
        globalInput.onHotkeyToggleStudio = { [weak self] in
            self?.toggleStudio()
        }
        globalInput.onAltMiddleClick = { [weak self] in
            guard let self, !self.menuOpen else { return }
            self.toggleStudio()
        }
        globalInput.onKeystroke = { [weak self] in
            guard let self else { return }
            let now = self.elapsed()
            if Thread.isMainThread {
                self.noteKeystroke(at: now)
            } else {
                DispatchQueue.main.async { [weak self] in self?.noteKeystroke(at: now) }
            }
        }
        globalInput.onReturnKey = { [weak self] in
            guard let self, Thread.isMainThread else { return }
            self.triggerReturnQuip()
        }
        globalInput.start()
        globalInput.registerOptionPHotkey()
    }

    // MARK: - Typing Companion Mode

    /// Records keyboard activity (keystroke rhythm only — never key content).
    private func noteKeystroke(at now: Double) {
        let wasTyping = isTypingMode(now: now)
        lastKeystrokeTime = now
        if !wasTyping {
            typingPlayTimer = 0
            typingPlayIndex = -1
        }
    }

    private func isTypingMode(now: Double) -> Bool {
        if !typingCompanion { return false }
        let since = now - lastKeystrokeTime
        return since >= 0 && since <= AppController.typingLingerSeconds
    }

    private func currentWorkArea(_ pt: CGPoint) -> CGRect {
        return GlobalInput.workAreaTopLeft(forTopLeft: pt)
    }

    /// Scans on-screen floating overlays (menus, notifications, HUD panels) as keep-out zones.
    /// Uses CGWindowList bounds metadata only — no screen capture or recording permission needed.
    private func refreshKeepOut(now: Double, pointer: CGPoint) {
        if testMode { keepOutRects = []; return }
        if now - keepOutScanAt < 0.5 { return }
        keepOutScanAt = now
        let myPid = Int(ProcessInfo.processInfo.processIdentifier)
        guard let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], 0) as? [[String: Any]] else {
            keepOutRects = []
            return
        }
        var out: [CGRect] = []
        for info in list {
            if let pid = info[kCGWindowOwnerPID as String] as? Int, pid == myPid { continue }
            let layer = info[kCGWindowLayer as String] as? Int ?? 0
            let alpha = info[kCGWindowAlpha as String] as? Double ?? 1
            if alpha < 0.2 { continue }
            guard let b = info[kCGWindowBounds as String] as? [String: Any],
                  let x = b["X"] as? Double, let y = b["Y"] as? Double,
                  let w = b["Width"] as? Double, let h = b["Height"] as? Double else { continue }
            // Floating popovers, notification banners, toolbars (not full app documents).
            let isFloating = (layer != 0 && w < 1400 && h < 420) || (layer == 0 && w < 520 && h < 160)
            if !isFloating || w < 24 || h < 16 { continue }
            let rect = CGRect(x: x - 8, y: y - 8, width: w + 16, height: h + 16)
            if rect.width > 1800 || rect.height > 1200 { continue }
            if hypot(rect.midX - pointer.x, rect.midY - pointer.y) < 700 { out.append(rect) }
        }
        keepOutRects = out
    }

    private func typingDistanceOffset() -> Double {
        let d = max(0, min(2, typingDistance))
        return AppController.typingDistances[d]
    }

    private func resetTypingMode() {
        lastKeystrokeTime = -1e9
        typingPlayTimer = 0
        typingPlayIndex = -1
    }

    /// Where the kitten should hang out while the user is typing: a fixed distance
    /// straight above the mouse cursor, kept inside the visible work area and always
    /// above the cursor line so the text being typed stays visible.
    static func typingAnchor(for pointer: CGPoint, distance: Double = AppController.typingHoldDistance) -> CGPoint {
        let work = GlobalInput.workAreaTopLeft(forTopLeft: pointer)
        let desired = pointer.y - CGFloat(distance)
        let keepAbove = pointer.y - CGFloat(typingMinClearance)
        let topLimit = work.minY + CGFloat(typingTopMargin)
        var y = desired
        if y < topLimit {
            // Near the top edge: hug the visible top, but never drop below the cursor line.
            y = max(work.minY + 6.0, min(topLimit, keepAbove))
        }
        let minX = work.minX + 60.0
        let maxX = max(minX, work.maxX - 60.0)
        let x = min(max(pointer.x, minX), maxX)
        return CGPoint(x: x, y: y)
    }

    /// Target the kitten chases: the trailing yarn ball when yarn string mode is on
    /// (and the user is not typing), otherwise the real cursor (or typing anchor via typingAdjusted).
    static func catChasePointer(realPointer: CGPoint, yarnActive: Bool, yarnBall: CGPoint, typingActive: Bool) -> CGPoint {
        if yarnActive && !typingActive { return yarnBall }
        return realPointer
    }

    /// Applies typing companion mode to a frame sample. Returns the sample unchanged
    /// when the keyboard is idle.
    private func typingAdjusted(_ input: FrameSample, dt: Double) -> FrameSample {
        guard isTypingMode(now: input.time) else { return input }
        var adjusted = input
        refreshKeepOut(now: input.time, pointer: input.pointer)
        let base = AppController.typingAnchor(for: input.pointer, distance: typingDistanceOffset())
        if smartSpace {
            adjusted.pointer = SmartSpace.bestAnchor(pointer: input.pointer, workArea: currentWorkArea(input.pointer),
                                                     keepOut: keepOutRects, preferredDistance: CGFloat(typingDistanceOffset()))
        } else {
            adjusted.pointer = base
        }
        if !reduceMotion, let play = nextTypingSelfPlay(dt: dt) {
            adjusted.demo = play
        }
        return adjusted
    }

    /// Periodically queues a playful solo action while the kitten is settled above the cursor.
    /// Resting, napping and already-playing states all count as settled so the kitten keeps
    /// itself entertained for the whole typing session (a sleeping kitten is gently woken to play).
    private func nextTypingSelfPlay(dt: Double) -> String? {
        let calm = kitten.action == "idle" || kitten.action == "sit" ||
            kitten.action == "lieDown" || kitten.action == "sleep"
        guard calm, kitten.path.screenSpeed < 25.0 else { return nil }
        typingPlayTimer -= dt
        guard typingPlayTimer <= 0 else { return nil }
        typingPlayTimer = Double.random(in: 3.4...6.2)
        let pool = AppController.typingSelfPlayActions
        var idx = Int.random(in: 0..<pool.count)
        if idx == typingPlayIndex && pool.count > 1 {
            idx = (idx + 1) % pool.count
        }
        typingPlayIndex = idx
        return pool[idx]
    }

    // MARK: - Wiring Studio

    private func connectPartners() {
        studio.onVisibilityChanged = { [weak self] _ in
            guard let self, self.started else { return }
            self.markOverlay?.hide()
            self.rearm()
        }
        studio.onChosen = { [weak self] role in
            self?.selectRole(role)
        }
        studio.onPreviousRequested = { [weak self] in
            self?.returnToPrevious()
        }
        studio.onMuteRequested = { [weak self] in
            self?.toggleMute()
        }
        studio.onRolePreviewed = { [weak self] kind in
            guard let self, !self.testMode else { return }
            self.useSound(kind)
        }
        studio.onVolumePicked = { [weak self] id in
            guard let self else { return }
            let kind = self.studio.selection.kind
            self.roster.levels[kind] = id
            self.useSound(kind)
            self.saveOptions()
            self.syncStudio()
            if !self.paused && !self.roster.muted && id > 0 {
                self.studio.trySound()
            }
        }
        studio.onPreviewSound = { [weak self] cat, id in
            guard let self, self.studio.isVisible && !self.testMode && !self.paused else { return }
            self.effects.partnerStep(id: id, state: cat.state, now: self.elapsed(), orange: Cat.usesChirp(id), hit: cat.hit, voice: cat.voice, motionCue: cat.motionCue)
        }
        studio.onCursorPicked = { [weak self] id in
            guard let self else { return }
            self.cursorToy = id
            self.applyCursorToy()
            self.saveOptions()
            self.syncStudio()
        }
        studio.onCustomCursorRequested = { [weak self] in
            self?.pickCustomCursor()
        }
        studio.onLaserTrailToggled = { [weak self] in
            guard let self else { return }
            self.laserTrail.toggle()
            if !self.laserTrail { self.laserOverlay?.hideOverlay() }
            self.saveOptions()
            self.syncStudio()
        }
        studio.onToyReactionToggled = { [weak self] in
            guard let self else { return }
            self.toyReaction.toggle()
            self.saveOptions()
            self.syncStudio()
        }
        studio.onLooksChanged = { [weak self] in
            Outfits.save()
            self?.refreshAfterLooks()
        }
        studio.onQuipsToggled = { [weak self] in
            guard let self else { return }
            self.quipsEnabled.toggle()
            if !self.quipsEnabled {
                self.currentQuip = nil
                self.quipBubble?.hide()
            }
            self.saveOptions()
            self.syncStudio()
        }
        studio.onSmartSpaceToggled = { [weak self] in
            guard let self else { return }
            self.smartSpace.toggle()
            if !self.smartSpace { self.keepOutRects = [] }
            self.saveOptions()
            self.syncStudio()
        }
        studio.onBodyOutlineToggled = { [weak self] in
            guard let self else { return }
            self.bodyOutline.toggle()
            Cat.bodyOutline = self.bodyOutline
            self.saveOptions()
            self.syncStudio()
        }
        studio.onTypingCompanionToggled = { [weak self] in
            guard let self else { return }
            self.typingCompanion.toggle()
            if !self.typingCompanion { self.resetTypingMode() }
            self.saveOptions()
            self.syncStudio()
        }
        studio.onTypingDistancePicked = { [weak self] idx in
            guard let self else { return }
            self.typingDistance = max(0, min(2, idx))
            self.saveOptions()
            self.syncStudio()
        }
        studio.onReduceMotionToggled = { [weak self] in
            guard let self else { return }
            self.reduceMotion.toggle()
            if self.reduceMotion {
                self.currentQuip = nil
                self.quipBubble?.hide()
            }
            self.saveOptions()
            self.syncStudio()
        }
        studio.onEditQuipsRequested = { [weak self] in
            self?.editQuips()
        }
        studio.onReminderToggled = { [weak self] in
            guard let self else { return }
            self.reminderEnabled.toggle()
            if !self.reminderEnabled { self.clearReminder() }
            self.reminderScheduler.reset(now: self.elapsed(), intervalSeconds: self.currentReminderIntervalSeconds)
            self.saveOptions()
            self.syncStudio()
        }
        studio.onReminderIntervalPicked = { [weak self] idx in
            guard let self, idx >= 0, idx < HealthReminders.intervalMinutesOptions.count else { return }
            self.reminderIntervalIndex = idx
            self.reminderScheduler.reset(now: self.elapsed(), intervalSeconds: self.currentReminderIntervalSeconds)
            self.saveOptions()
            self.syncStudio()
        }
        studio.onEditRemindersRequested = { [weak self] in
            self?.editReminders()
        }
        studio.onRemindNowRequested = { [weak self] in
            guard let self else { return }
            self.reminderScheduler.requestNow(now: self.elapsed())
            self.syncStudio()
        }
        studio.onYarnPacePicked = { [weak self] idx in
            guard let self, idx >= 0, idx < 4 else { return }
            self.yarnPace = idx
            self.applyYarnPace()
            self.saveOptions()
            self.syncStudio()
        }
        studio.onYarnRestPicked = { [weak self] idx in
            guard let self, idx >= 0, idx < YarnPlayController.restMinutesChoices.count else { return }
            self.yarnRestChoice = idx
            self.yarnPace = 3 // choosing explicit rest minutes implies Custom pace
            self.applyYarnPace()
            self.saveOptions()
            self.syncStudio()
        }
        studio.onQuipPresetPicked = { [weak self] idx in
            guard let self, idx >= 0, idx < 4 else { return }
            self.quipPreset = idx
            self.resetQuipCycle(delay: 4.0)
            self.saveOptions()
            self.syncStudio()
        }
        studio.onQuipTriggerPicked = { [weak self] idx in
            guard let self, idx >= 0, idx < 3 else { return }
            self.quipTriggerMode = idx
            self.resetQuipCycle(delay: 5.0)
            self.saveOptions()
            self.syncStudio()
        }
        studio.onQuipCooldownPicked = { [weak self] idx in
            guard let self, idx >= 0, idx < Quips.cooldownSeconds.count else { return }
            self.quipCooldownIndex = idx
            self.saveOptions()
            self.syncStudio()
        }
        studio.onTsundereToggled = { [weak self] in
            guard let self else { return }
            self.tsundereEnabled.toggle()
            self.saveOptions()
            self.syncStudio()
        }
        studio.onDesktopDemoRequested = { [weak self] action in
            guard let self, !action.isEmpty else { return }
            self.demo = action
        }
        studio.onSalaryEnabledToggled = { [weak self] in
            guard let self else { return }
            self.salaryEnabled.toggle()
            self.saveOptions()
            self.syncStudio()
        }
        studio.onSalaryAmountEditRequested = { [weak self] in
            guard let self else { return }
            self.presentSalaryAmountDialog()
        }
        studio.onSalaryStartEditRequested = { [weak self] in
            guard let self else { return }
            self.presentSalaryTimeDialog(isStart: true)
        }
        studio.onSalaryEndEditRequested = { [weak self] in
            guard let self else { return }
            self.presentSalaryTimeDialog(isStart: false)
        }
        studio.onSalaryLunchPicked = { [weak self] idx in
            guard let self, idx >= 0, idx < SalaryCalculator.lunchChoices.count else { return }
            self.salaryConfig.lunchMinutes = SalaryCalculator.lunchChoices[idx]
            SalaryCalculator.save(self.salaryConfig, to: self.salaryFile)
            self.syncStudio()
        }
        studio.onSalaryDaysPicked = { [weak self] idx in
            guard let self, idx >= 0, idx < SalaryCalculator.workDaysChoices.count else { return }
            self.salaryConfig.workDaysPerMonth = SalaryCalculator.workDaysChoices[idx]
            SalaryCalculator.save(self.salaryConfig, to: self.salaryFile)
            self.syncStudio()
        }
        studio.onSalarySchedulePicked = { [weak self] idx in
            guard let self, idx >= 0, idx <= 2 else { return }
            self.salaryConfig.scheduleMode = idx
            SalaryCalculator.save(self.salaryConfig, to: self.salaryFile)
            self.syncStudio()
        }
        studio.onSalaryTestRequested = { [weak self] in
            guard let self else { return }
            self.runSalaryReport(nowWall: Date().timeIntervalSince1970, testOnly: true)
        }
        studio.onSpeechSalaryToggled = { [weak self] in
            guard let self else { return }
            self.speechSalaryEnabled.toggle()
            self.saveOptions()
            self.syncStudio()
        }
        studio.onSpeechQuipsToggled = { [weak self] in
            guard let self else { return }
            self.speechQuipsEnabled.toggle()
            if !self.speechQuipsEnabled && !self.testMode { self.speech.stopAll() }
            self.saveOptions()
            self.syncStudio()
        }
        studio.onSpeechRatePicked = { [weak self] idx in
            guard let self, idx >= 0, idx < 3 else { return }
            self.speechRateIndex = idx
            self.applySpeechRate()
            self.saveOptions()
            self.syncStudio()
        }
        studio.onSpeechPreviewRequested = { [weak self] in
            guard let self else { return }
            self.previewSalarySpeech()
        }
        studio.onVocabEnabledToggled = { [weak self] in
            guard let self else { return }
            self.vocabEnabled.toggle()
            if self.vocabEnabled { self.vocabProgress.nextAt = Date().timeIntervalSince1970 + 25 }
            if !self.testMode { Vocab.saveProgress(self.vocabProgress, to: self.vocabFile) }
            self.saveOptions()
            self.syncStudio()
        }
        studio.onVocabDailyCountPicked = { [weak self] idx in
            guard let self, idx >= 0, idx < Vocab.dailyCountChoices.count else { return }
            self.vocabDailyCountIndex = idx
            self.vocabProgress.lastWord = nil
            if !self.testMode { Vocab.saveProgress(self.vocabProgress, to: self.vocabFile) }
            self.saveOptions()
            self.syncStudio()
        }
        studio.onVocabBankPicked = { [weak self] idx in
            guard let self, idx >= 0, idx < Vocab.bankNames.count else { return }
            self.vocabBankIndex = idx
            self.vocabProgress.dayKey = ""
            self.vocabProgress.lastWord = nil
            if !self.testMode { Vocab.saveProgress(self.vocabProgress, to: self.vocabFile) }
            self.saveOptions()
            self.syncStudio()
        }
        studio.onVocabIntervalPicked = { [weak self] idx in
            guard let self, idx >= 0, idx < Vocab.intervalChoices.count else { return }
            self.vocabIntervalIndex = idx
            self.saveOptions()
            self.syncStudio()
        }
        studio.onVocabNowRequested = { [weak self] in
            guard let self else { return }
            let nowWall = Date().timeIntervalSince1970
            let n = Vocab.dailyCountChoices[max(0, min(4, self.vocabDailyCountIndex))]
            let picked = Vocab.nextWord(bankIndex: self.vocabBankIndex, count: n, intervalIndex: self.vocabIntervalIndex,
                                       nowWall: nowWall, dayKey: Vocab.dayKey(), state: &self.vocabProgress)
            if !self.testMode {
                Vocab.saveProgress(self.vocabProgress, to: self.vocabFile)
                self.presentFeatureCard(text: "\(picked.word.en)  \(picked.word.phonetic)\n\(picked.word.zh)",
                                        badge: self.lang <= 1 ? "每日单词 \(picked.pos)/\(picked.total)" : "Word \(picked.pos)/\(picked.total)",
                                        duration: 8.5, priority: 2, now: self.elapsed())
                self.speech.speakPair(en: picked.word.en, zh: picked.word.zh)
            }
            self.studio.queuedPreviewDemo = "meow"
            self.syncStudio()
        }
        studio.onOpenInputMonitoringRequested = { [weak self] in
            guard let self else { return }
            if self.currentKeyPermissionIssue() != 0 {
                _ = CGRequestListenEventAccess()
            }
            if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ListenEvent") {
                NSWorkspace.shared.open(url)
            }
            // Retry listeners periodically over the next 20s while the user toggles the switch.
            for delay in [1.5, 4.0, 8.0, 13.0, 19.0] {
                DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
                    guard let self else { return }
                    self.globalInput.forceRefreshKeyMonitors()
                    if self.studio.isVisible { self.syncStudio() }
                }
            }
        }
        studio.onMoodToggled = { [weak self] in
            guard let self else { return }
            self.moodEnabled.toggle()
            self.saveOptions()
            self.syncStudio()
        }
        studio.onStudioLiveTick = { [weak self] dt in
            guard let self else { return }
            self.mood.tick(dt: dt, enabled: self.moodEnabled)
            self.globalInput.refreshKeyMonitorIfNeeded()
            self.studio.updateLiveTelemetry(
                moodLabel: self.moodEnabled ? self.mood.label(lang: self.lang) : self.tStr("心情陪伴已关闭", "Mood mode off"),
                keyPermIssue: self.currentKeyPermissionIssue()
            )
        }
        studio.onYarnToggled = { [weak self] in
            guard let self else { return }
            self.yarn.toggle()
            self.saveOptions()
            self.syncStudio()
        }
        studio.onYarnStringToggled = { [weak self] in
            guard let self else { return }
            self.yarnStringEnabled.toggle()
            if !self.yarnStringEnabled { self.yarnStringOverlay?.hideOverlay() }
            self.saveOptions()
            self.syncStudio()
        }
        studio.onCaptureHideToggled = { [weak self] in
            guard let self else { return }
            self.hideFromCapture.toggle()
            self.applyCaptureAffinity()
            self.saveOptions()
            self.syncStudio()
        }
        studio.onLangPicked = { [weak self] id in
            guard let self else { return }
            self.lang = id
            self.saveOptions()
            self.syncStudio()
        }
        studio.onPauseToggled = { [weak self] in
            self?.togglePause()
        }
        studio.onQuitRequested = { [weak self] in
            self?.quitApp()
        }
        studio.onSpotPicked = { [weak self] spot, pin in
            guard let self else { return }
            let clamped = max(Partner.spotClassic, min(Partner.spotCustom, spot))
            self.roster.slots[0].spot = clamped
            self.roster.slots[0].pin = (clamped == Partner.spotCustom) ? pin : .zero
            self.studio.drafts[0].spot = clamped
            self.studio.drafts[0].pin = self.roster.slots[0].pin
            // Keep current follow position so the kitten walks smoothly instead of teleporting.
            if clamped != Partner.spotClassic { self.pointerGuardState.reset() }
            self.saveOptions()
            self.syncStudio()
        }
        studio.onPointerPolicyPicked = { [weak self] policy in
            guard let self else { return }
            self.pointerTextPolicy = max(0, min(2, policy))
            self.pointerGuardState.reset()
            self.saveOptions()
            self.syncStudio()
        }
        studio.onPointerKeepClearToggled = { [weak self] in
            guard let self else { return }
            self.pointerKeepClear.toggle()
            self.saveOptions()
            self.syncStudio()
        }
        studio.onPointerDragGuardToggled = { [weak self] in
            guard let self else { return }
            self.pointerDragGuard.toggle()
            self.saveOptions()
            self.syncStudio()
        }
        studio.onClickMarkToggled = { [weak self] in
            guard let self else { return }
            self.clickMarkEnabled.toggle()
            if !self.clickMarkEnabled { self.markOverlay?.hide() }
            self.saveOptions()
            self.syncStudio()
        }
        studio.onAutoCheckUpdatesToggled = { [weak self] in
            guard let self else { return }
            self.autoCheckUpdates.toggle()
            self.saveOptions()
            self.syncStudio()
        }
        studio.onCheckUpdatesRequested = { [weak self] in
            self?.runUpdateCheck(manual: true)
        }
        studio.onOpenUpdateRequested = { [weak self] in
            guard let self, !self.testMode, !CommandLine.arguments.contains("--test") else { return }
            NSWorkspace.shared.open(self.updatePageURL ?? AppUpdate.releasesPageURL)
        }
    }

    // MARK: - Self-update check (only KaelZhang321/KaelCat Releases; never auto-downloads)

    private func runUpdateCheck(manual: Bool) {
        guard !updateCheckInFlight, !testMode, !CommandLine.arguments.contains("--test") else { return }
        updateCheckInFlight = true
        if manual {
            updateStatusText = tStr("正在检查…", "Checking…")
            syncStudio()
        }
        AppUpdate.fetchLatest { [weak self] result in
            guard let self else { return }
            self.updateCheckInFlight = false
            self.lastUpdateCheckEpoch = Date().timeIntervalSince1970
            switch result {
            case .success(let info):
                let cur = AppUpdate.currentVersionString()
                if AppUpdate.isNewer(remote: info.tag, than: cur) {
                    self.updateAvailable = true
                    self.updatePageURL = info.pageURL
                    self.updateStatusText = tStr("新版 \(info.tag)", "New \(info.tag)")
                    if !manual {
                        self.presentFeatureCard(text: self.tStr("发现新版本 \(info.tag)，可在设置中下载", "KaelCat \(info.tag) is available"), badge: self.tStr("更新", "Update"), duration: 5.0, priority: 1, now: self.elapsed())
                    }
                } else {
                    self.updateAvailable = false
                    self.updateStatusText = tStr("已是最新", "Up to date")
                    if manual {
                        self.presentFeatureCard(text: self.tStr("当前已是最新版本 v\(cur)", "KaelCat v\(cur) is up to date"), badge: self.tStr("更新", "Update"), duration: 3.2, priority: 1, now: self.elapsed())
                    }
                }
            case .failure:
                self.updateStatusText = tStr("检查失败", "Check failed")
                if manual {
                    self.presentFeatureCard(text: self.tStr("暂时连不上更新服务器，可点「更新页面」查看", "Could not reach GitHub. Try the Releases page."), badge: self.tStr("更新", "Update"), duration: 4.2, priority: 1, now: self.elapsed())
                }
            }
            self.saveOptions()
            self.syncStudio()
        }
    }

    private func maybeAutoCheckUpdates() {
        guard autoCheckUpdates, !updateCheckInFlight, !testMode, !CommandLine.arguments.contains("--test") else { return }
        let nowWall = Date().timeIntervalSince1970
        guard nowWall - lastUpdateCheckEpoch > 86400 else { return }
        runUpdateCheck(manual: false)
    }

    private func drawClickRingOverlay(_ decision: PointerGuardDecision) {
        guard !testMode, let overlay = markOverlay else { return }
        guard clickMarkEnabled, !paused, decision.clickRingAge >= 0, decision.clickRingAge < 0.12 else {
            overlay.hide()
            return
        }
        let px = max(32, Int((36.0 * dpi).rounded()))
        if markBuffer == nil || markSide != px {
            markBuffer = PixelBuffer(width: px, height: px)
            markSide = px
        }
        guard let buf = markBuffer else { return }
        buf.clear()
        let ctx = buf.context
        let u = CGFloat(px) / 36.0
        let k = CGFloat(decision.clickRingAge / 0.12)
        let fade = Double(1.0 - k)
        let cx = 18 * u, cy = 18 * u
        // Outer dark + white inner double-ring (visible on both light and dark backgrounds).
        ctx.setLineWidth(4.2 * u)
        ctx.setStrokeColor(red: 0.09, green: 0.11, blue: 0.16, alpha: CGFloat(fade * 0.85))
        let r1 = (9.5 + 5.5 * k) * u
        ctx.strokeEllipse(in: CGRect(x: cx - r1, y: cy - r1, width: r1 * 2, height: r1 * 2))
        ctx.setLineWidth(1.9 * u)
        ctx.setStrokeColor(red: 1, green: 1, blue: 1, alpha: CGFloat(fade * 0.95))
        ctx.strokeEllipse(in: CGRect(x: cx - r1, y: cy - r1, width: r1 * 2, height: r1 * 2))
        // Inner expanding ring for the double-ring click cue.
        let r2 = (4.5 + 3.5 * k) * u
        ctx.setLineWidth(2.4 * u)
        ctx.setStrokeColor(red: 0.09, green: 0.11, blue: 0.16, alpha: CGFloat(fade * 0.65))
        ctx.strokeEllipse(in: CGRect(x: cx - r2, y: cy - r2, width: r2 * 2, height: r2 * 2))
        overlay.present(
            buffer: buf,
            topLeftOrigin: CGPoint(x: decision.clickPoint.x - 18, y: decision.clickPoint.y - 18),
            logicalSize: CGSize(width: 36, height: 36),
            opacity: 255
        )
    }

    private var activeQuipLines: [String] { Quips.lines(forPreset: quipPreset, custom: quipLines) }
    private var activeQuipCount: Int { activeQuipLines.count }
    private var quipCooldownSeconds: Double {
        let c = Quips.cooldownSeconds
        return c[max(0, min(c.count - 1, quipCooldownIndex))]
    }
    private func tStr(_ zh: String, _ en: String) -> String { lang <= 1 ? zh : en }

    /// Current permission status code (0 = ok, 1 = Input Monitoring not granted, 2 = granted but monitor inactive).
private func currentKeyPermissionIssue() -> Int {
        let cgGranted = GlobalInput.inputMonitoringGranted
        let hidGranted = IOHIDCheckAccess(kIOHIDRequestTypeListenEvent) == kIOHIDAccessTypeGranted
        return KeyPermissionPolicy.issue(
            inputMonitoringGranted: cgGranted,
            hidGranted: hidGranted,
            keyMonitorReady: globalInput.keyMonitorReady
        )
    }

    private func buildStudioState(monitorDpi: Float) -> StudioWindow.State {
        let state = StudioWindow.State(
            book: roster,
            legacy: false,
            hasKey: globalInput.hotkeyRegistered,
            saved: saved,
            artReady: artReady,
            privacyReady: privacyReady,
            coat: coat,
            size: selected,
            volumeIndex: roster.levels[roster.active],
            lang: lang,
            cursorToy: cursorToy,
            yarn: yarn,
            hideFromCapture: hideFromCapture,
            paused: paused,
            laserTrail: laserTrail,
            toyReaction: toyReaction,
            customCursorPath: customCursorPath,
            dpi: monitorDpi,
            quipsEnabled: quipsEnabled,
            quipCount: activeQuipCount,
            typingCompanion: typingCompanion,
            typingDistance: typingDistance,
            reduceMotion: reduceMotion,
            bodyOutline: bodyOutline,
            smartSpace: smartSpace,
            yarnString: yarnStringEnabled,
            reminderEnabled: reminderEnabled,
            reminderIntervalIndex: reminderIntervalIndex,
            reminderPreview: reminderLines.first ?? HealthReminders.defaultLines[0],
            yarnPace: yarnPace,
            yarnRestChoice: yarnRestChoice,
            quipPreset: quipPreset,
            quipTrigger: quipTriggerMode,
            quipCooldown: quipCooldownIndex,
            moodEnabled: moodEnabled,
            moodLabel: moodEnabled ? mood.label(lang: lang) : tStr("心情陪伴已关闭", "Mood mode off"),
            keyPermIssue: currentKeyPermissionIssue(),
            tsundereEnabled: tsundereEnabled,
            salaryEnabled: salaryEnabled,
            salary: salaryConfig,
            salaryTestText: salaryTestText,
            speechSalary: speechSalaryEnabled,
            speechQuips: speechQuipsEnabled,
            speechRate: speechRateIndex,
            vocabEnabled: vocabEnabled,
            vocabDailyCountIndex: vocabDailyCountIndex,
            vocabBankIndex: vocabBankIndex,
            vocabIntervalIndex: vocabIntervalIndex,
            vocabPreviewWord: vocabPreviewWordDisplay(),
            vocabProgressText: vocabProgressSummary()
        )
        var st = state
        st.textPolicy = pointerTextPolicy
        st.pointerKeepClear = pointerKeepClear
        st.pointerDragGuard = pointerDragGuard
        st.clickMark = clickMarkEnabled
        st.autoCheckUpdates = autoCheckUpdates
        st.updateStatus = updateStatusText
        st.updateAvailable = updateAvailable
        return st
    }

    private func applyCaptureAffinity() {
        if testMode { return }
        catOverlay?.setCapture(hideFromCapture)
        laserOverlay?.setCaptureHide(hideFromCapture)
        yarnStringOverlay?.setCaptureHide(hideFromCapture)
        markOverlay?.setCapture(hideFromCapture)
        privacyReady = true
    }

    private func applyCursorToy() {
        if testMode { return }
        if paused || studio.isVisible || roster.active != Partner.cat || cursorToy == CursorToys.defaultId {
            CursorToys.restore()
            laserOverlay?.hideOverlay()
            return
        }
        if !CursorToys.apply(toyId: cursorToy, customPath: customCursorPath, testMode: testMode, hideFromCapture: hideFromCapture) {
            cursorToy = CursorToys.defaultId
            CursorToys.restore()
            laserOverlay?.hideOverlay()
        } else if cursorToy != CursorToys.laser || !laserTrail {
            laserOverlay?.hideOverlay()
        }
    }

    private func pickCustomCursor() {
        if testMode { return }
        let panel = NSOpenPanel()
        panel.title = AppLocale.get(lang).cursorDialogTitle
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        panel.canChooseFiles = true
        var types: [UTType] = [.png, .ico, .icns]
        if let cur = UTType(filenameExtension: "cur") { types.append(cur) }
        panel.allowedContentTypes = types
        if !customCursorPath.isEmpty {
            let dir = URL(fileURLWithPath: customCursorPath).deletingLastPathComponent()
            if FileManager.default.fileExists(atPath: dir.path) {
                panel.directoryURL = dir
            }
        }
        NSApp.activate(ignoringOtherApps: true)
        if panel.runModal() == .OK, let url = panel.url {
            customCursorPath = url.path
            cursorToy = CursorToys.custom
            applyCursorToy()
            saveOptions()
            syncStudio()
        }
    }

    private func syncStudio() {
        statusItem?.button?.toolTip = "KaelCat · \(Words(lang).name(roster.current))  ⌥P"
        studio.syncState(buildStudioState(monitorDpi: Float(dpi)))
    }

    func toggleStudio() {
        if testMode || shuttingDown { return }
        if studio.isVisible {
            studio.hidePanel()
            return
        }
        let pt = GlobalInput.cursorTopLeft()
        let work = GlobalInput.workAreaTopLeft(forTopLeft: pt)
        let monDpi: Float = 1.0 // macOS points are already DPI-independent; Retina handled by backingScaleFactor!
        studio.openNear(cursorScreenTopLeft: pt, workAreaTopLeft: work, state: buildStudioState(monitorDpi: monDpi))
    }

    // MARK: - Persistence

    private func refreshAfterLooks() {
        // Live appearance is read from Outfits on every frame; the preview
        // model is cached per coat, so drop it to pick the new colours up.
        // The live desktop cat re-reads Outfits on every tick; nothing to cache here.
    }

    private func saveOptions() {
        if testMode { return }
        do {
            saved = false
            let line1 = [
                String(coat),
                String(selected),
                String(AppController.levels[roster.levels[0]]),
                yarn ? "1" : "0",
                String(lang),
                hideFromCapture ? "1" : "0",
                String(cursorToy),
                laserTrail ? "1" : "0",
                toyReaction ? "1" : "0",
                quipsEnabled ? "1" : "0",
                typingCompanion ? "1" : "0",
                String(typingDistance),
                reduceMotion ? "1" : "0",
                bodyOutline ? "1" : "0",
                smartSpace ? "1" : "0",
                yarnStringEnabled ? "1" : "0",
                String(yarnPace),
                String(yarnRestChoice),
                String(quipPreset),
                String(quipTriggerMode),
                String(quipCooldownIndex),
                reminderEnabled ? "1" : "0",
                String(reminderIntervalIndex),
                moodEnabled ? "1" : "0",
                tsundereEnabled ? "1" : "0",
                salaryEnabled ? "1" : "0",
                speechSalaryEnabled ? "1" : "0",
                speechQuipsEnabled ? "1" : "0",
                String(speechRateIndex),
                vocabEnabled ? "1" : "0",
                String(vocabDailyCountIndex),
                String(vocabBankIndex),
                String(vocabIntervalIndex),
                String(pointerTextPolicy),
                pointerKeepClear ? "1" : "0",
                pointerDragGuard ? "1" : "0",
                clickMarkEnabled ? "1" : "0",
                autoCheckUpdates ? "1" : "0",
                String(Int(lastUpdateCheckEpoch))
            ].joined(separator: ",")
            let body = customCursorPath.isEmpty ? line1 : (line1 + "\n" + customCursorPath)
            try Roster.atomicWrite(file: configFile, text: body)
            try Roster.atomicWrite(file: partnerFile, text: roster.serialize())
            saved = true
        } catch {
            saved = false
        }
    }

    private func loadOptions() {
        defer { Cat.bodyOutline = bodyOutline }
        var volume = 35
        lang = AppLocale.detect()
        firstRun = !testMode && !FileManager.default.fileExists(atPath: configFile.path)
        if !testMode { Outfits.load() }
        if !testMode, let content = try? String(contentsOf: configFile, encoding: .utf8) {
            let lines = content.replacingOccurrences(of: "\r", with: "").split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
            if let first = lines.first {
                let vals = first.split(separator: ",").compactMap { Int($0.trimmingCharacters(in: .whitespaces)) }
                if vals.count >= 4,
                   vals[0] >= 0, vals[0] < AnimalBook.idCount, AnimalBook.isEnabled(vals[0]),
                   vals[1] >= 0, vals[1] < 3,
                   AppController.levels.contains(vals[2]) {
                    coat = vals[0]
                    selected = vals[1]
                    volume = vals[2]
                    yarn = vals[3] != 0
                    if vals.count >= 5, vals[4] >= 0, vals[4] < AppLocale.count { lang = vals[4] }
                    if vals.count >= 6 { hideFromCapture = vals[5] != 0 }
                    if vals.count >= 7, vals[6] >= 0, vals[6] < CursorToys.count { cursorToy = vals[6] }
                    if vals.count >= 8 { laserTrail = vals[7] != 0 }
                    if vals.count >= 9 { toyReaction = vals[8] != 0 }
                    if vals.count >= 10 { quipsEnabled = vals[9] != 0 }
                    if vals.count >= 11 { typingCompanion = vals[10] != 0 }
                    if vals.count >= 12, vals[11] >= 0, vals[11] <= 2 { typingDistance = vals[11] }
                    if vals.count >= 13 { reduceMotion = vals[12] != 0 }
                    if vals.count >= 14 { bodyOutline = vals[13] != 0 }
                    if vals.count >= 15 { smartSpace = vals[14] != 0 }
                    if vals.count >= 16 { yarnStringEnabled = vals[15] != 0 }
                    if vals.count >= 17, vals[16] >= 0, vals[16] <= 3 { yarnPace = vals[16] }
                    if vals.count >= 18, vals[17] >= 0, vals[17] <= 3 { yarnRestChoice = vals[17] }
                    if vals.count >= 19, vals[18] >= 0, vals[18] <= 3 { quipPreset = vals[18] }
                    if vals.count >= 20, vals[19] >= 0, vals[19] <= 2 { quipTriggerMode = vals[19] }
                    if vals.count >= 21, vals[20] >= 0, vals[20] <= 3 { quipCooldownIndex = vals[20] }
                    if vals.count >= 22 { reminderEnabled = vals[21] != 0 }
                    if vals.count >= 23, vals[22] >= 0, vals[22] <= 3 { reminderIntervalIndex = vals[22] }
                    if vals.count >= 24 { moodEnabled = vals[23] != 0 }
                    if vals.count >= 25 { tsundereEnabled = vals[24] != 0 }
                    if vals.count >= 26 { salaryEnabled = vals[25] != 0 }
                    if vals.count >= 27 { speechSalaryEnabled = vals[26] != 0 }
                    if vals.count >= 28 { speechQuipsEnabled = vals[27] != 0 }
                    if vals.count >= 29 { speechRateIndex = max(0, min(2, vals[28])) }
                    if vals.count >= 30 { vocabEnabled = vals[29] != 0 }
                    if vals.count >= 31, vals[30] >= 0, vals[30] < Vocab.dailyCountChoices.count { vocabDailyCountIndex = vals[30] }
                    if vals.count >= 32, vals[31] >= 0, vals[31] < Vocab.bankNames.count { vocabBankIndex = vals[31] }
                    if vals.count >= 33, vals[32] >= 0, vals[32] < Vocab.intervalChoices.count { vocabIntervalIndex = vals[32] }
                    if vals.count >= 34, vals[33] >= 0, vals[33] <= 2 { pointerTextPolicy = vals[33] }
                    if vals.count >= 35 { pointerKeepClear = vals[34] != 0 }
                    if vals.count >= 36 { pointerDragGuard = vals[35] != 0 }
                    if vals.count >= 37 { clickMarkEnabled = vals[36] != 0 }
                    if vals.count >= 38 { autoCheckUpdates = vals[37] != 0 }
                    if vals.count >= 39, vals[38] >= 0 { lastUpdateCheckEpoch = Double(vals[38]) }
                }
                if lines.count >= 2 {
                    let p = lines[1].trimmingCharacters(in: .whitespacesAndNewlines)
                    if FileManager.default.fileExists(atPath: p) {
                        customCursorPath = p
                    } else if cursorToy == CursorToys.custom {
                        cursorToy = CursorToys.defaultId
                    }
                } else if cursorToy == CursorToys.custom {
                    cursorToy = CursorToys.defaultId
                }
            }
        }
        quipLines = Quips.load(from: quipFile)
        reminderLines = HealthReminders.load(from: reminderFile)
        loadPartners(volume: volume)
        useSound(roster.active)
    }

    private func loadPartners(volume: Int) {
        var loaded = false
        if !testMode, let text = try? String(contentsOf: partnerFile, encoding: .utf8), text.utf8.count <= 2048 {
            loaded = roster.parse(text)
        }
        if !loaded {
            let volIdx = AppController.levels.firstIndex(of: volume) ?? 2
            roster.importLegacy(coat: coat, size: selected, volume: volIdx)
        }
        syncCoat()
        artReady = AppController.hasArtwork()
        if roster.active != Partner.cat || roster.current.kind != Partner.cat || !validateRole(roster.current) {
            roster.active = Partner.cat
            if !roster.slots[0].isValid { roster.slots[0] = Partner.make(Partner.cat, 0) }
        }
    }

    private func syncCoat() {
        coat = roster.slots[0].id
        selected = roster.slots[0].size
    }

    private func validateRole(_ role: Partner) -> Bool {
        return role.kind == Partner.cat && role.isValid
    }


    private func flushInput() {
        lastTime = elapsed()
        ignoreThrough = lastTime + 0.125
        globalInput.flush()
        priorButtons = GlobalInput.currentButtonMask()
        dragging = false
        demo = ""
        anchor = GlobalInput.cursorTopLeft()
        resetTypingMode()
    }

    private func withdraw() {
        ready = false
        currentQuip = nil
        quipBubble?.hide()
        catOverlay?.hide()
        laserOverlay?.hideOverlay()
        yarnStringOverlay?.hideOverlay()
        effects.resetScene()
        flushInput()
    }

    private func rearm() {
        if testMode || shuttingDown { return }
        withdraw()
        applyCursorToy()
        useSound(studio.isVisible ? studio.selection.kind : roster.active)
        scheduleTimer(intervalMs: (studio.isVisible || paused) ? 95 : 16.6)
    }

    private func useSound(_ kind: Int) {
        effects.resetScene()
        effects.setVolume((roster.muted || paused) ? 0 : AppController.levels[roster.levels[kind]])
    }

    private func toggleMute() {
        roster.muted.toggle()
        useSound(studio.isVisible ? studio.selection.kind : roster.active)
        saveOptions()
        syncStudio()
    }

    private func togglePause() {
        paused.toggle()
        rearm()
        syncStudio()
    }

    private func selectRole(_ target: Partner) {
        guard target.kind == Partner.cat else {
            syncStudio()
            return
        }
        if !validateRole(target) {
            syncStudio()
            return
        }
        roster.select(target)
        syncCoat()
        saveOptions()
        syncStudio()
        if studio.isVisible { studio.hidePanel() }
        else { rearm() }
    }

    private func returnToPrevious() {
        if roster.hasPrevious && roster.previous.kind == Partner.cat { selectRole(roster.previous) }
    }

    // MARK: - Surface & Cat Renderer

    private func createCatSurface() {
        let baseScale = roster.current.effectiveCatScale
        scale = baseScale
        let rawN = min(960, max(16, Int(ceil(216.0 * scale * Double(dpi)))))
        let n = ((rawN + 3) / 4) * 4
        if n == side && catBuffers[0] != nil && catBuffers[1] != nil { return }
        side = n
        catBuffers[0] = PixelBuffer(ioSurfaceWidth: side, height: side)
        catBuffers[1] = PixelBuffer(ioSurfaceWidth: side, height: side)
        catBufferIdx = 0
    }

    private func paintCat(x: Double, y: Double, unit: Float, coatId: Int, posture: Posture, time: Double) -> CGPoint {
        // Real-time desktop animation uses 2x supersampled 420x420 voxel grid (2.25x faster than density=3
        // on Retina displays with near-identical sharpness; Studio close-up portraits keep density=3).
        let need = 2
        if catModel == nil || need != catDensity {
            catModel = Cat(density: need)
            catDensity = need
        }
        catBufferIdx ^= 1
        guard let buf = catBuffers[catBufferIdx], let model = catModel else { return .zero }
        let ox = Int(round(x - Double(side) * 0.5))
        let oy = Int(round(y - Double(side) * 0.7))
        let drawX = Float(x - Double(ox))
        let drawY = Float(y - Double(oy))
        buf.lockForWrite()
        buf.clear()
        model.drawDirect(
            dest: buf,
            drawX: drawX,
            drawY: drawY,
            unit: unit,
            coat: coatId,
            posture: posture,
            time: time
        )
        buf.unlockAfterWrite()
        return CGPoint(x: ox, y: oy)
    }

    private func renderCat(_ input: FrameSample, playDecision: YarnPlayController.Decision? = nil) -> RenderPose {
        let unit = Float(scale * Double(dpi))
        var frame = FrameInput()
        frame.time = input.time
        frame.dt = input.dt
        frame.x = Double(input.pointer.x - area.minX) * Double(dpi)
        frame.y = Double(input.pointer.y - area.minY) * Double(dpi)
        frame.width = Double(area.width) * Double(dpi)
        frame.height = Double(area.height) * Double(dpi)
        frame.unit = Double(unit)
        frame.press = input.press
        frame.scroll = input.scroll
        frame.volume = input.volume
        frame.toy = playDecision?.toy ?? input.toy
        frame.toyReaction = playDecision != nil ? true : input.toyReaction
        frame.grab = input.grab
        frame.busy = input.busy
        frame.reset = input.reset
        frame.fastRest = testMode
        frame.toyReaction = input.toyReaction
        frame.demo = input.demo
        frame.resident = coat
        frame.goalX = input.goalX
        frame.goalY = input.goalY
        frame.tether = input.tether
        frame.reach = input.reach
        frame.stationary = input.stationary

        if let pd = playDecision, pd.triggerPounce, kitten.state != "pounce", input.press == 0 {
            kitten.triggerPlayPounce(pixelsX: frame.x, pixelsY: frame.y, unit: frame.unit)
        }
        if let pd = playDecision, input.press == 0 {
            frame.press = pd.press
        }
        kitten.step(frame)

        let originPx = paintCat(x: kitten.x, y: kitten.y, unit: unit, coatId: coat, posture: kitten.pose, time: input.time)
        let drawX = CGFloat(kitten.x) - originPx.x
        let drawY = CGFloat(kitten.y) - originPx.y

        var pose = RenderPose()
        pose.origin = CGPoint(
            x: area.minX + originPx.x / dpi,
            y: area.minY + originPx.y / dpi
        )
        pose.state = kitten.state
        pose.hit = kitten.hit
        pose.voice = kitten.voice
        pose.motionCue = kitten.motionCue
        if kitten.ball, let model = catModel {
            let g = model.grip
            pose.ball = CGPoint(x: drawX + CGFloat(g.x) * CGFloat(unit), y: drawY + CGFloat(g.y + 6.0) * CGFloat(unit))
        }
        return pose
    }

    // MARK: - Main Tick Loop

    private func scheduleTimer(intervalMs: Double) {
        if timer != nil && abs(currentIntervalMs - intervalMs) < 0.5 { return }
        timer?.invalidate()
        currentIntervalMs = intervalMs
        let sec = intervalMs / 1000.0
        let t = Timer(timeInterval: sec, repeats: true) { [weak self] _ in
            self?.tick()
        }
        t.tolerance = sec * 0.15
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    private func sampleLiveInput() -> FrameSample {
        let now = elapsed()
        let pt = GlobalInput.cursorTopLeft()
        var sample = FrameSample()
        sample.pointer = pt
        sample.time = now
        sample.dt = max(0.001, min(now - lastTime, 0.06))
        sample.demo = demo
        sample.toy = cursorToy
        sample.toyReaction = toyReaction
        demo = ""
        lastTime = now

        let buttons = GlobalInput.currentButtonMask()
        sample.buttons = buttons
        let raw = globalInput.consumeRaw()
        var edge = globalInput.isMonitoring ? raw.press : (buttons & ~priorButtons)
        var scroll = raw.wheel
        if now < ignoreThrough {
            edge = 0; scroll = 0
        }
        priorButtons = buttons

        if (edge & 1) != 0 { anchor = pt }
        if (buttons & 1) == 0 {
            dragging = false
        } else if abs(pt.x - anchor.x) + abs(pt.y - anchor.y) > 9.0 {
            dragging = true
        }

        let overStudio = studio.isVisible && studio.windowFrameTopLeft.contains(pt)
        if !overStudio {
            sample.raw = edge
            sample.press = edge >= 3 ? 3 : edge
            sample.grab = dragging && yarn
            sample.scroll = scroll
        }
        return sample
    }

    private func tick() {
        if !started || paused || studio.isVisible || menuOpen || shuttingDown { return }
        if drawing { return }
        drawing = true
        defer { drawing = false }

        globalInput.refreshKeyMonitorIfNeeded()
        let input = sampleLiveInput()
        let role = roster.current


        let scr = GlobalInput.screen(forTopLeft: input.pointer)
        let screenID = (scr.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID) ?? 0
        let monDpi = max(1.0, scr.backingScaleFactor)
        var liveInput = input
        liveInput.reset = liveInput.reset || !ready || screenID != currentScreenID || abs(monDpi - dpi) > 0.01
        if liveInput.reset || count % 100 == 0 {
            currentScreenID = screenID
            area = GlobalInput.virtualScreenTopLeft()
            dpi = monDpi
            createCatSurface()
        }
        ready = true
        if abs(scale - role.effectiveCatScale) > 0.001 { createCatSurface() }

        // Pointer anti-distraction (text/crosshair cursors, drag-select guard, click ring).
        let workArea = GlobalInput.workAreaTopLeft(forTopLeft: liveInput.pointer)
        // While the user is typing, typing companion wins over text-hide so it never vanishes mid-sentence.
        let guardPolicy: TextCursorPolicy = isTypingMode(now: liveInput.time) ? .follow : (TextCursorPolicy(rawValue: pointerTextPolicy) ?? .hide)
        // Throttle NSCursor.currentSystem (SLSCopyRegisteredCursorImages SkyLight IPC):
        // skip when policy is .follow & keepClear is off, otherwise poll at ~7-16Hz instead of 100Hz!
        let cursorKind: PointerCursorKind
        if guardPolicy == .follow && !pointerKeepClear {
            cursorKind = .normal
        } else {
            let movedCursor = abs(liveInput.pointer.x - lastCursorKindPt.x) + abs(liveInput.pointer.y - lastCursorKindPt.y) >= 6.0
            let elapsedPoll = liveInput.time - lastCursorKindPollAt
            if lastCursorKindPollAt < 0 || elapsedPoll >= 0.14 || (movedCursor && elapsedPoll >= 0.06) {
                cachedCursorKind = GlobalInput.currentCursorKind()
                lastCursorKindPollAt = liveInput.time
                lastCursorKindPt = liveInput.pointer
            }
            cursorKind = cachedCursorKind
        }
        let guardDecision = pointerGuardState.step(
            dt: liveInput.dt,
            time: liveInput.time,
            cursor: cursorKind,
            policy: guardPolicy,
            keepClear: pointerKeepClear,
            dragGuard: pointerDragGuard,
            clickMark: clickMarkEnabled,
            reduceMotion: reduceMotion,
            leftDown: (liveInput.buttons & 1) != 0,
            leftPressedEdge: (liveInput.raw & 1) != 0,
            rightDown: (liveInput.buttons & 2) != 0,
            pointer: liveInput.pointer
        )
        liveInput.reset = liveInput.reset || guardDecision.resetOnReveal

        if quipsEnabled, !reduceMotion, !paused, quipTriggerMode == 2, (input.raw & 1) != 0,
           currentReminder == nil, guardDecision.allowGestures, guardDecision.alpha > 0.5 {
            let nowQ = elapsed()
            let catPt = CGPoint(x: area.minX + CGFloat(kitten.x) / dpi, y: area.minY + CGFloat(kitten.y) / dpi - 24 * CGFloat(scale))
            let dist = hypot(input.pointer.x - catPt.x, input.pointer.y - catPt.y)
            if dist <= 64 && Quips.cooldownAllowed(now: nowQ, lastShownAt: lastQuipShownAt, cooldown: quipCooldownSeconds) {
                popNextQuip(now: nowQ, byReturn: false)
            }
        }

        // Advance yarn string physics once from the REAL cursor before rendering the kitten.
        let yarnStringActive = !paused && yarnStringEnabled && !studio.isVisible
        if yarnStringActive {
            if liveInput.reset {
                yarnStringPhysics.reset(pointer: liveInput.pointer)
            }
            yarnStringPhysics.step(dt: liveInput.dt, pointer: liveInput.pointer, time: liveInput.time)
        }

        // While the user is typing, the kitten plays above the cursor (typingAdjusted).
        // Otherwise, when yarn string mode is enabled, the kitten chases, pounces on and bats the yarn ball.
        let typingNow = isTypingMode(now: liveInput.time)
        // Yarn ball scales proportionally with the current animal's body scale (medium cat catScale=1.16 -> 1x).
        yarnStringPhysics.ballScale = CGFloat(scale / 1.16)
        let canPlayWindow = yarnStringActive && !typingNow && guardDecision.allowGestures && guardDecision.alpha > 0.35
        var catSample = typingAdjusted(liveInput, dt: liveInput.dt)
        var playDecision: YarnPlayController.Decision? = nil
        var playEngaged = false
        if canPlayWindow {
            let catGround = CGPoint(x: area.minX + CGFloat(kitten.x) / dpi, y: area.minY + CGFloat(kitten.y) / dpi)
            let pd = yarnPlay.step(dt: liveInput.dt, catGround: catGround, ball: yarnStringPhysics.ballCenter, catState: kitten.state)
            if pd.engaged {
                playEngaged = true
                playDecision = pd
                catSample.pointer = AppController.catChasePointer(
                    realPointer: catSample.pointer,
                    yarnActive: true,
                    yarnBall: pd.target,
                    typingActive: false
                )
                catSample.grab = false
            }
        }
        // Companion placement modes & pointer away-lift on the kitten's ground target.
        if !typingNow && !playEngaged {
            if role.fixedPosition {
                let pt = ClassicGeometry.stationGoal(spot: role.spot, pin: role.pin, work: workArea, scale: scale)
                catSample.goalX = Double(pt.x - area.minX) * Double(dpi)
                catSample.goalY = Double(pt.y - area.minY) * Double(dpi)
                catSample.tether = false
                catSample.stationary = true
            } else if role.spot == Partner.spotClassic || role.spot == Partner.spotPlayful {
                classicSide = ClassicGeometry.followSide(
                    cursorX: liveInput.pointer.x,
                    catX: area.minX + CGFloat(kitten.x) / dpi,
                    work: workArea,
                    current: classicSide
                )
                var goal = ClassicGeometry.classicGoal(cursor: liveInput.pointer, work: workArea, scale: scale, side: classicSide)
                goal.y -= CGFloat(guardDecision.awayOffset) * 44 * CGFloat(scale)
                let s = CGFloat(scale)
                goal.x = min(max(goal.x, workArea.minX + 48 * s), max(workArea.minX + 48 * s, workArea.maxX - 48 * s))
                goal.y = min(max(goal.y, workArea.minY + 78 * s), max(workArea.minY + 78 * s, workArea.maxY - 20 * s))
                catSample.goalX = Double(goal.x - area.minX) * Double(dpi)
                catSample.goalY = Double(goal.y - area.minY) * Double(dpi)
                catSample.tether = true
                catSample.stationary = false
                catSample.reach = role.spot == Partner.spotPlayful ? 8.5 : 11.0
            } else if guardDecision.awayOffset > 0.005 {
                catSample.pointer.y -= CGFloat(guardDecision.awayOffset) * 54 * CGFloat(scale)
                catSample.pointer.x += CGFloat(guardDecision.awayOffset) * 24 * CGFloat(scale)
                catSample.pointer.y = max(workArea.minY + 36, min(workArea.maxY - 12, catSample.pointer.y))
                catSample.pointer.x = min(max(catSample.pointer.x, workArea.minX + 24), max(workArea.minX + 24, workArea.maxX - 24))
            }
        }
        if !guardDecision.allowGestures {
            catSample.press = 0
            catSample.grab = false
            catSample.scroll = 0
        }
        if guardDecision.resetOnReveal { catSample.reset = true }

        // Light mood model: petting, yarn play and near-cat clicks lift mood; long neglect nudges a nap.
        let catScreenForMood = CGPoint(x: area.minX + CGFloat(kitten.x) / dpi, y: area.minY + CGFloat(kitten.y) / dpi)
        if hypot(liveInput.pointer.x - lastPointerForMood.x, liveInput.pointer.y - lastPointerForMood.y) > 5 {
            lastPointerForMood = liveInput.pointer
            lastPointerMoveTime = liveInput.time
        }
        if moodEnabled {
            if kitten.state == "pet" { mood.recordPet(dt: liveInput.dt) }
            if liveInput.raw != 0 && guardDecision.allowGestures && hypot(liveInput.pointer.x - catScreenForMood.x, liveInput.pointer.y - catScreenForMood.y) < 72 {
                mood.recordClick()
            }
            if playEngaged && !prevYarnPlayEngaged { mood.recordPlay(bonus: 3.0) }
            if playEngaged { mood.recordPlay(bonus: min(0.3, liveInput.dt * 0.8)) }
        }
        prevYarnPlayEngaged = playEngaged
        mood.tick(dt: liveInput.dt, enabled: moodEnabled)
        if moodEnabled && !typingNow && !playEngaged && catSample.press == 0 && pendingReminderDemo == nil {
            if mood.value >= 80 && (kitten.state == "idle" || kitten.state == "sit") {
                if nextMoodActionAt == 0 { nextMoodActionAt = liveInput.time + 10 }
                if liveInput.time >= nextMoodActionAt {
                    catSample.demo = ["purr360", "knead", "stretch"].randomElement() ?? "purr360"
                    nextMoodActionAt = liveInput.time + Double.random(in: 28...48)
                }
            }
            if mood.isLonely && (liveInput.time - lastPointerMoveTime) > 45 && (kitten.state == "idle" || kitten.state == "sit") {
                if moodNapArmed {
                    catSample.demo = "sleep"
                    moodNapArmed = false
                }
            } else if mood.value > 50 || (liveInput.time - lastPointerMoveTime) < 15 {
                moodNapArmed = true
            }
        }

        // Tsundere / mouse-gesture interactions: spin circles then stop -> faint + stubborn quip;
        // rapid shake -> humph; rapid repeated pokes near cat -> taunt.
        var tsundereDemo: String? = nil
        if tsundereEnabled && !reduceMotion && !typingNow && !playEngaged && guardDecision.allowGestures {
            let movedForTsundere = abs(liveInput.pointer.x - lastTsunderePt.x) + abs(liveInput.pointer.y - lastTsunderePt.y) >= 0.75
            if movedForTsundere || liveInput.time - lastPointerMoveTime < 0.8 {
                lastTsunderePt = liveInput.pointer
                let ev = tsundereTracker.step(now: liveInput.time, point: liveInput.pointer)
                if liveInput.time - lastTsundereAt >= 35 {
                    switch ev {
                    case .circleSpinStop:
                        tsundereDemo = "dizzyFaint"
                        presentFeatureCard(text: TsundereLines.dizzy.randomElement() ?? "我才没晕。", badge: tsundereBadge(), duration: 5.6, priority: 1, now: liveInput.time)
                        lastTsundereAt = liveInput.time
                    case .mouseShake:
                        tsundereDemo = "humph"
                        presentFeatureCard(text: TsundereLines.shake.randomElement() ?? "别晃了。", badge: tsundereBadge(), duration: 4.8, priority: 1, now: liveInput.time)
                        lastTsundereAt = liveInput.time
                    case nil:
                        break
                    }
                }
            }
        } else {
            tsundereTracker.reset()
        }
        // Poke counter (rapid clicks near the cat).
        do {
            pokeTimes.removeAll { liveInput.time - $0 > 2.0 }
            let catPt = CGPoint(x: area.minX + CGFloat(kitten.x) / dpi, y: area.minY + CGFloat(kitten.y) / dpi - 20 * CGFloat(scale))
            if (liveInput.raw & 1) != 0 && guardDecision.allowGestures && hypot(liveInput.pointer.x - catPt.x, liveInput.pointer.y - catPt.y) <= 62 {
                pokeTimes.append(liveInput.time)
            }
            if tsundereEnabled && !reduceMotion && !typingNow && !playEngaged && guardDecision.allowGestures && pokeTimes.count >= 5 && liveInput.time - lastTsundereAt >= 35 {
                pokeTimes.removeAll()
                tsundereDemo = "taunt"
                presentFeatureCard(text: TsundereLines.poke.randomElement() ?? "哼。", badge: tsundereBadge(), duration: 4.8, priority: 1, now: liveInput.time)
                lastTsundereAt = liveInput.time
            }
        }
        if let td = tsundereDemo {
            if catSample.press == 0 && catSample.grab == false { catSample.demo = td }
        }

        if let demoAction = pendingReminderDemo {
            if catSample.press == 0 && !typingNow { catSample.demo = demoAction }
            pendingReminderDemo = nil
        }
        let pose = renderCat(catSample, playDecision: playDecision)
        if paused || !ready {
            yarnStringOverlay?.hideOverlay()
            markOverlay?.hide()
            return
        }

        // Physical two-way contact only during active random play bouts.
        if playEngaged {
            let catGroundNow = CGPoint(x: area.minX + CGFloat(kitten.x) / dpi, y: area.minY + CGFloat(kitten.y) / dpi)
            applyYarnBallContact(catGround: catGroundNow, poseHit: pose.hit, poseState: pose.state)
            if moodEnabled && pose.hit != 0 { mood.recordPlay(bonus: 1.5) }
        }

        effects.partnerStep(id: coat, state: pose.state, now: liveInput.time, orange: Cat.usesChirp(coat), hit: pose.hit, voice: pose.voice, motionCue: pose.motionCue)

        let laserActive = !paused && cursorToy == CursorToys.laser && laserTrail
        laserOverlay?.step(
            cursorPos: liveInput.pointer,
            time: liveInput.time,
            dpi: dpi,
            enabled: laserActive,
            hideFromCapture: hideFromCapture
        )
        CursorToys.updateFloatingCursor(
            at: liveInput.pointer,
            enabled: !paused && cursorToy != CursorToys.defaultId,
            hideFromCapture: hideFromCapture
        )
        if yarnStringActive {
            yarnStringOverlay?.step(
                physics: yarnStringPhysics,
                anchorPoint: liveInput.pointer,
                dt: liveInput.dt,
                time: liveInput.time,
                enabled: true,
                hideFromCapture: hideFromCapture,
                advancePhysics: false
            )
        } else {
            yarnStringOverlay?.hideOverlay()
        }

        let catAlpha: UInt8 = (!guardDecision.visible || guardDecision.alpha < 0.01)
            ? 0
            : UInt8(max(0, min(255, Int((guardDecision.alpha * 255).rounded()))))
        if catAlpha == 0 {
            catOverlay?.hide()
        } else if let buf = catBuffer {
            let logicalSide = CGFloat(side) / dpi
            catOverlay?.present(
                buffer: buf,
                topLeftOrigin: pose.origin,
                logicalSize: CGSize(width: logicalSide, height: logicalSide),
                opacity: catAlpha
            )
        }
        drawClickRingOverlay(guardDecision)
        maybeAutoCheckUpdates()
        updateQuip(now: liveInput.time, typing: isTypingMode(now: liveInput.time))
        updateReminder(now: liveInput.time, typing: isTypingMode(now: liveInput.time))
        updateFeatureCard(now: liveInput.time)
        if liveInput.time - lastSalaryPollAt >= 1.0 {
            lastSalaryPollAt = liveInput.time
            updateSalaryAndVocab(nowWall: Date().timeIntervalSince1970)
        }

        if liveInput.time > raiseTime && !studio.isVisible && catAlpha > 0 && pose.state != "roll" {
            catOverlay?.raiseToTop()
            raiseTime = liveInput.time + 3.0
        }

        // Smart adaptive frame cadence:
        //   - Active motion / actively trailing laser / swinging yarn: 60fps (16.6ms)
        //   - Calm sitting/idle with moving pointer: 30fps (33ms); stationary pointer: 20fps (50ms)
        //   - Sleeping: 10fps (100ms)
        let calm = (pose.state == "idle" || pose.state == "sit") && liveInput.press == 0 && liveInput.scroll == 0 && !liveInput.grab
        let pointerStill = (liveInput.time - lastPointerMoveTime) > 0.5
        let laserTrailing = laserActive && (laserOverlay?.isTrailActive ?? false)
        let yarnMoving = yarnStringActive && yarnStringPhysics.isSwinging
        let nextMs: Double = (laserTrailing || yarnMoving) ? 16.6 : (pose.state == "sleep" ? 100.0 : (calm ? (pointerStill ? 50.0 : 33.0) : 16.6))
        scheduleTimer(intervalMs: nextMs)
        count += 1
    }

    private func yarnRand() -> Double {
        yarnStrikeSeed = yarnStrikeSeed &* 6364136223846793005 &+ 1442695040888963407
        return Double((yarnStrikeSeed >> 11) & ((1 << 53) - 1)) / Double(1 << 53)
    }

    private func applyYarnBallContact(catGround: CGPoint, poseHit: Int, poseState: String) {
        let ball = yarnStringPhysics.ballCenter
        let dx = Double(ball.x - catGround.x)
        let dy = Double(ball.y - catGround.y)
        let dist = hypot(dx, dy)
        let dirX = dist > 1 ? CGFloat(dx / dist) : (yarnRand() < 0.5 ? -1 : 1)

        if poseState != "pounce" {
            yarnPounceKickArmed = true
        }
        // Paw strike frame: bat the ball sideways and upward away from the paw.
        if poseHit != 0 && dist < 165 {
            let power = 0.85 + yarnRand() * 0.4
            yarnStringPhysics.applyStrike(velocityX: dirX * CGFloat(540 * power), velocityY: CGFloat(-410 * power))
            return
        }
        // Pounce landing right onto the ball: knock it away with body weight.
        if poseState == "pounce" && yarnPounceKickArmed && dist < 92 {
            yarnPounceKickArmed = false
            yarnStringPhysics.applyStrike(velocityX: dirX * CGFloat(820), velocityY: CGFloat(-560))
            return
        }
        // Gentle body bump when cat walks right into the ball.
        if dist < 48 && dist > 0.01 {
            yarnStringPhysics.applyStrike(velocityX: dirX * 150, velocityY: -40)
        }
    }


    // MARK: - Random Quips (speech bubble above the kitten)

    /// Shows randomly chosen quip lines every so often, one at a time. Pauses while the
    /// user is typing (so the bubble never sits on top of the text line), while paused,
    /// or when the feature is switched off in Studio.
    private func resetQuipCycle(delay: Double) {
        quipQueue = []
        currentQuip = nil
        quipTriggeredByReturn = false
        quipBubble?.hide()
        lastQuipShownAt = -1000
        nextQuipAt = elapsed() + delay
    }

    private func triggerReturnQuip() {
        guard !testMode, quipsEnabled, !reduceMotion, !paused, currentReminder == nil else { return }
        guard quipTriggerMode == 1, !studio.isVisible, !menuOpen, !NSApp.isActive else { return }
        let now = elapsed()
        guard Quips.cooldownAllowed(now: now, lastShownAt: lastQuipShownAt, cooldown: quipCooldownSeconds) else { return }
        popNextQuip(now: now, byReturn: true)
    }

    private func popNextQuip(now: Double, byReturn: Bool) {
        let pool = activeQuipLines
        guard !pool.isEmpty else { return }
        if quipQueue.isEmpty {
            quipQueue = pool.shuffled()
            if pool.count > 1, let last = lastQuip, quipQueue.last == last {
                quipQueue.swapAt(0, quipQueue.count - 1)
            }
        }
        let line = quipQueue.removeLast()
        lastQuip = line
        currentQuip = line
        if speechQuipsEnabled && !testMode { speech.speak(text: line, interrupt: true) }
        quipStart = now
        lastQuipShownAt = now
        quipTriggeredByReturn = byReturn
        quipDuration = Ease.bound(3.6 + Double(line.count) * 0.07, 3.8, 6.2)
        let baseGap = Double.random(in: 35...80)
        nextQuipAt = now + max(baseGap, quipCooldownSeconds)
    }

    private func updateQuip(now: Double, typing: Bool) {
        guard !testMode, let bubble = quipBubble else { return }
        let pool = activeQuipLines
        // Return-triggered bubbles stay visible while the user types (kitten floats above text anyway).
        let keepWhileTyping = quipTriggerMode == 1 && quipTriggeredByReturn && currentQuip != nil
        if currentReminder != nil || featureText != nil || !quipsEnabled || reduceMotion || (typing && !keepWhileTyping) || paused || pool.isEmpty {
            if currentQuip != nil {
                currentQuip = nil
                quipTriggeredByReturn = false
                bubble.hide()
            }
            if quipsEnabled && nextQuipAt < now + 6 {
                nextQuipAt = now + max(Double.random(in: 16...34), quipCooldownSeconds)
            }
            return
        }
        if let text = currentQuip {
            let t = now - quipStart
            if t >= quipDuration {
                currentQuip = nil
                quipTriggeredByReturn = false
                bubble.hide()
                nextQuipAt = now + max(Double.random(in: 35...80), quipCooldownSeconds)
                return
            }
            let fadeIn = 0.22, fadeOut = 0.50
            var alpha = 1.0
            if t < fadeIn {
                alpha = Ease.smooth(t / fadeIn)
            } else if t > quipDuration - fadeOut {
                alpha = max(0, Ease.smooth((quipDuration - t) / fadeOut))
            }
            let grow = Ease.smooth(min(1, max(0, t / 0.26)))
            let pop = 0.80 + 0.20 * grow
            let lift = -3.0 * Ease.smooth(min(1, t / quipDuration))
            let anchorX = area.minX + CGFloat(kitten.x) / dpi
            let anchorY = area.minY + CGFloat(kitten.y) / dpi - 104 * CGFloat(scale) + CGFloat(lift)
            bubble.present(
                text: text,
                anchor: CGPoint(x: anchorX, y: anchorY),
                alpha: alpha,
                scale: pop,
                screen: area,
                hideFromCapture: hideFromCapture
            )
            return
        }
        // Only the timer mode pops automatically; Return / click modes pop from their events.
        guard quipTriggerMode == 0 else { return }
        if nextQuipAt == 0 {
            nextQuipAt = now + max(Double.random(in: 9...18), quipCooldownSeconds)
        }
        guard now >= nextQuipAt, Quips.cooldownAllowed(now: now, lastShownAt: lastQuipShownAt, cooldown: quipCooldownSeconds) else { return }
        popNextQuip(now: now, byReturn: false)
    }

    private var currentCustomRestMinutes: Double {
        let c = YarnPlayController.restMinutesChoices
        return c[max(0, min(c.count - 1, yarnRestChoice))]
    }

    private func applyYarnPace() {
        yarnPlay.pace = max(0, min(3, yarnPace))
        yarnPlay.customRestMinutes = currentCustomRestMinutes
        yarnPlay.onPaceChanged()
    }

    private var currentReminderIntervalSeconds: Double {
        let opts = HealthReminders.intervalMinutesOptions
        let idx = max(0, min(opts.count - 1, reminderIntervalIndex))
        return Double(opts[idx] * 60)
    }

    private func clearReminder() {
        currentReminder = nil
        reminderBubble?.hide()
    }

    private func currentMinuteOfDay() -> Double {
        let c = Calendar.current.dateComponents([.hour, .minute, .second], from: Date())
        return Double((c.hour ?? 0) * 60 + (c.minute ?? 0)) + Double(c.second ?? 0) / 60.0
    }

    private func moneyPlain(_ v: Double) -> String { String(format: "%.2f", v) }

    private func applySpeechRate() {
        guard !testMode else { return }
        speech.rateScale = [0.85, 1.0, 1.15][max(0, min(2, speechRateIndex))]
    }

    private func speakSalaryAmount(earned: Double, interrupt: Bool = true) {
        guard !testMode, speechSalaryEnabled else { return }
        let zh = lang <= 1
        let text = zh
            ? "截止现在，你今天已经赚了 \(moneyPlain(earned)) 元。"
            : String(format: "So far today, you have earned %.2f.", earned)
        speech.speak(text: text, lang: zh ? "zh-CN" : "en-US", interrupt: interrupt)
    }

    private func runSalaryReport(nowWall: Double, testOnly: Bool) {
        let mod = currentMinuteOfDay()
        let earned = SalaryCalculator.earnedToday(salaryConfig, minuteOfDay: mod)
        let hourly = SalaryCalculator.hourlyRate(salaryConfig)
        salaryTestText = lang <= 1 ? "此刻已赚 ¥\(moneyPlain(earned))" : "Earned now $\(moneyPlain(earned))"
        let zh = lang <= 1
        let card = zh
            ? String(format: "今天已赚 ¥%@（时薪 ¥%@/小时）", moneyPlain(earned), moneyPlain(hourly))
            : String(format: "Earned today: $%@ ($%@/hr)", moneyPlain(earned), moneyPlain(hourly))
        if testOnly {
            studio.queuedPreviewDemo = "purr360"
            demo = "purr360"
            presentFeatureCard(text: card, badge: zh ? "薪资试算" : "Pay preview", duration: 8.0, priority: 3, now: elapsed())
        } else {
            presentFeatureCard(text: card, badge: zh ? "薪资播报" : "Pay report", duration: 8.0, priority: 3, now: elapsed())
            pendingReminderDemo = "purr360"
        }
        speakSalaryAmount(earned: earned)
    }

    private func previewSalarySpeech() {
        guard !testMode else { return }
        let earned = SalaryCalculator.earnedToday(salaryConfig, minuteOfDay: currentMinuteOfDay())
        let hourly = SalaryCalculator.hourlyRate(salaryConfig)
        let zh = lang <= 1
        let text = zh
            ? String(format: "按当前设置，你的时薪是 %.1f 元，今天到现在已经赚了 %.1f 元。", hourly, earned)
            : String(format: "Your hourly rate is %.2f, and you have earned %.2f so far today.", hourly, earned)
        speech.speak(text: text, lang: zh ? "zh-CN" : "en-US", interrupt: true)
    }

    private func presentSalaryAmountDialog() {
        guard !testMode else { return }
        NSApp.activate(ignoringOtherApps: true)
        let alert = NSAlert()
        alert.messageText = lang <= 1 ? "设置税前月薪" : "Monthly Salary"
        alert.informativeText = lang <= 1 ? "输入税前月薪（元），用于计算时薪与累计已赚。" : "Enter monthly salary before tax."
        let field = NSTextField(frame: NSRect(x: 0, y: 0, width: 240, height: 26))
        field.stringValue = salaryConfig.monthlySalary.truncatingRemainder(dividingBy: 1) == 0
            ? String(Int(salaryConfig.monthlySalary))
            : String(format: "%.2f", salaryConfig.monthlySalary)
        field.placeholderString = "20000"
        alert.accessoryView = field
        alert.addButton(withTitle: lang <= 1 ? "确定" : "OK")
        alert.addButton(withTitle: lang <= 1 ? "取消" : "Cancel")
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        let cleaned = field.stringValue.replacingOccurrences(of: ",", with: "")
            .replacingOccurrences(of: "¥", with: "").replacingOccurrences(of: "$", with: "")
        guard let v = Double(cleaned.trimmingCharacters(in: .whitespaces)), v > 0, v <= 10_000_000 else {
            let warn = NSAlert()
            warn.messageText = lang <= 1 ? "请输入有效的月薪金额" : "Invalid salary"
            warn.informativeText = lang <= 1 ? "支持 0 到 10,000,000 之间的数字。" : "Enter a number between 0 and 10,000,000."
            warn.runModal()
            return
        }
        salaryConfig.monthlySalary = v
        salaryTestText = ""
        SalaryCalculator.save(salaryConfig, to: salaryFile)
        syncStudio()
    }

    private func presentSalaryTimeDialog(isStart: Bool) {
        guard !testMode else { return }
        NSApp.activate(ignoringOtherApps: true)
        let initial = isStart ? salaryConfig.startMinute : salaryConfig.endMinute
        let alert = NSAlert()
        alert.messageText = lang <= 1 ? (isStart ? "设置上班时间" : "设置下班时间") : (isStart ? "Work start time" : "Work end time")
        alert.informativeText = lang <= 1 ? "当前设置：" + SalaryCalculator.formatTime(initial) : SalaryCalculator.formatTime(initial)
        let picker = NSDatePicker(frame: NSRect(x: 0, y: 0, width: 180, height: 30))
        picker.datePickerElements = [.hourMinute]
        picker.datePickerStyle = .textFieldAndStepper
        let comps = DateComponents(calendar: Calendar.current, year: 2026, month: 1, day: 1, hour: initial / 60, minute: initial % 60)
        picker.dateValue = Calendar.current.date(from: comps) ?? Date()
        alert.accessoryView = picker
        alert.addButton(withTitle: lang <= 1 ? "确定" : "OK")
        alert.addButton(withTitle: lang <= 1 ? "取消" : "Cancel")
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        let dc = Calendar.current.dateComponents([.hour, .minute], from: picker.dateValue)
        let minute = (dc.hour ?? 0) * 60 + (dc.minute ?? 0)
        var next = salaryConfig
        if isStart { next.startMinute = minute } else { next.endMinute = minute }
        if SalaryCalculator.workSpanMinutes(next) < 30 {
            let warn = NSAlert()
            warn.messageText = lang <= 1 ? "上下班时间跨度太短" : "Invalid time span"
            warn.informativeText = lang <= 1 ? "上下班之间至少间隔 30 分钟，也支持跨午夜班次。" : "Work span must be at least 30 minutes."
            warn.runModal()
            return
        }
        salaryConfig = next
        salaryTestText = ""
        SalaryCalculator.save(salaryConfig, to: salaryFile)
        syncStudio()
    }

    private func updateSalaryAndVocab(nowWall: Double) {
        guard !testMode else { return }
        if salaryEnabled, SalaryCalculator.reportDue(nowWall: nowWall, cfg: salaryConfig) {
            salaryConfig.lastReportKey = SalaryCalculator.hourKey(nowWall: nowWall)
            SalaryCalculator.save(salaryConfig, to: salaryFile)
            runSalaryReport(nowWall: nowWall, testOnly: false)
        }
        updateVocabTick(nowWall: nowWall)
    }

    private func vocabPreviewWordDisplay() -> WordItem {
        let n = Vocab.dailyCountChoices[max(0, min(4, vocabDailyCountIndex))]
        let today = Vocab.dayKey()
        let pool = Vocab.dailyPool(bankIndex: vocabBankIndex, count: n, dayKey: today)
        if vocabProgress.bankIndex == vocabBankIndex, vocabProgress.dayKey == today,
           let lw = vocabProgress.lastWord, pool.contains(where: { $0.en == lw.en }) {
            return lw
        }
        return pool.first ?? WordItem(en: "perseverance", zh: "坚持不懈", phonetic: "")
    }

    private func vocabProgressSummary() -> String {
        let n = Vocab.dailyCountChoices[max(0, min(4, vocabDailyCountIndex))]
        if lang <= 1 { return "今日已出现 \(vocabProgress.shownToday) 次 · 每轮 \(n) 词循环" }
        return "\(vocabProgress.shownToday) shown today · cycle of \(n)"
    }

    private func nextSevenAmWall(from nowWall: Double) -> TimeInterval {
        let cal = Calendar.current
        let now = Date(timeIntervalSince1970: nowWall)
        let hour = cal.component(.hour, from: now)
        var comps = cal.dateComponents([.year, .month, .day], from: now)
        comps.hour = 7
        comps.minute = 0
        var d = cal.date(from: comps) ?? now
        if hour >= 23, let tomorrow = cal.date(byAdding: .day, value: 1, to: d) { d = tomorrow }
        return d.timeIntervalSince1970 + 5
    }

    private func updateVocabTick(nowWall: Double) {
        guard vocabEnabled else { return }
        let hour = Calendar.current.component(.hour, from: Date(timeIntervalSince1970: nowWall))
        // Daytime only: 07:00–22:59. Outside window, schedule cleanly for next 07:00.
        if hour < 7 || hour >= 23 {
            let target = nextSevenAmWall(from: nowWall)
            if abs(vocabProgress.nextAt - target) > 5 {
                vocabProgress.nextAt = target
                Vocab.saveProgress(vocabProgress, to: vocabFile)
            }
            return
        }
        if vocabProgress.nextAt == 0 {
            vocabProgress.nextAt = nowWall + 30
            Vocab.saveProgress(vocabProgress, to: vocabFile)
        }
        guard nowWall >= vocabProgress.nextAt else { return }
        // Yield politely while another bubble is on screen or cat is speaking a tsundere line.
        if featureText != nil || currentQuip != nil || currentReminder != nil {
            vocabProgress.nextAt = nowWall + 45
            Vocab.saveProgress(vocabProgress, to: vocabFile)
            return
        }
        let n = Vocab.dailyCountChoices[max(0, min(4, vocabDailyCountIndex))]
        let picked = Vocab.nextWord(bankIndex: vocabBankIndex, count: n, intervalIndex: vocabIntervalIndex,
                                   nowWall: nowWall, dayKey: Vocab.dayKey(), state: &vocabProgress)
        Vocab.saveProgress(vocabProgress, to: vocabFile)
        presentFeatureCard(text: "\(picked.word.en)  \(picked.word.phonetic)\n\(picked.word.zh)",
                           badge: lang <= 1 ? "每日单词 \(picked.pos)/\(picked.total)" : "Word \(picked.pos)/\(picked.total)",
                           duration: 8.5, priority: 2, now: elapsed())
        speech.speakPair(en: picked.word.en, zh: picked.word.zh)
        pendingReminderDemo = "meow"
    }

    private func tsundereBadge() -> String { lang <= 1 ? "嘴硬" : "Tsundere" }

    func presentFeatureCard(text: String, badge: String, duration: Double, priority: Int, now: Double) {
        guard !testMode else { return }
        if currentReminder != nil && priority < 4 { return }
        if featureText != nil && now - featureStart < featureDuration - 1.0 && priority < featurePriority { return }
        featureText = text
        featureBadge = badge
        featureStart = now
        featureDuration = duration
        featurePriority = priority
        if currentQuip != nil {
            currentQuip = nil
            quipBubble?.hide()
        }
    }

    private func clearFeatureCard() {
        featureText = nil
        featureBubble?.hide()
    }

    private func updateFeatureCard(now: Double) {
        guard !testMode, let bubble = featureBubble else { return }
        guard let text = featureText else { bubble.hide(); return }
        let t = now - featureStart
        if currentReminder != nil || t >= featureDuration || paused || studio.isVisible {
            clearFeatureCard()
            return
        }
        let fadeIn = 0.22, fadeOut = 0.5
        var alpha = 1.0
        if t < fadeIn { alpha = Ease.smooth(t / fadeIn) }
        else if t > featureDuration - fadeOut { alpha = max(0, Ease.smooth((featureDuration - t) / fadeOut)) }
        let pop = 0.84 + 0.16 * Ease.smooth(min(1, max(0, t / 0.26)))
        let anchorX = area.minX + CGFloat(kitten.x) / dpi
        let anchorY = area.minY + CGFloat(kitten.y) / dpi - 112 * CGFloat(scale)
        bubble.present(
            text: text,
            badge: featureBadge,
            anchor: CGPoint(x: anchorX, y: anchorY),
            alpha: alpha,
            scale: pop,
            screen: area,
            hideFromCapture: hideFromCapture
        )
    }

    private func updateReminder(now: Double, typing: Bool) {
        guard !testMode, let bubble = reminderBubble else { return }
        let due = reminderScheduler.tick(
            now: now,
            enabled: reminderEnabled,
            typing: typing,
            paused: paused || studio.isVisible,
            busyBubble: currentQuip != nil || currentReminder != nil
        )
        if due, let line = reminderLines.randomElement() {
            currentReminder = line
            reminderStart = now
            reminderDuration = Ease.bound(5.2 + Double(line.count) * 0.06, 5.8, 7.5)
            pendingReminderDemo = "stretch"
        }
        guard let text = currentReminder else { return }
        let t = now - reminderStart
        if t >= reminderDuration {
            clearReminder()
            return
        }
        let fadeIn = 0.24, fadeOut = 0.5
        var alpha = 1.0
        if t < fadeIn { alpha = Ease.smooth(t / fadeIn) }
        else if t > reminderDuration - fadeOut { alpha = max(0, Ease.smooth((reminderDuration - t) / fadeOut)) }
        let pop = 0.84 + 0.16 * Ease.smooth(min(1, max(0, t / 0.26)))
        let anchorX = area.minX + CGFloat(kitten.x) / dpi
        let anchorY = area.minY + CGFloat(kitten.y) / dpi - 112 * CGFloat(scale)
        bubble.present(
            text: text,
            badge: lang <= 1 ? "健康提醒" : "Reminder",
            anchor: CGPoint(x: anchorX, y: anchorY),
            alpha: alpha,
            scale: pop,
            screen: area,
            hideFromCapture: hideFromCapture
        )
    }

    private func editReminders() {
        if testMode { return }
        let labels = Quips.labels(lang)
        let edited = QuipBubble.presentTextEditor(
            title: lang <= 1 ? "自定义健康提醒文字" : "Edit reminder lines",
            hint: lang <= 1 ? "每行一句提醒（回车换行），可添加多条随机轮替。留空保存恢复默认 3 条。" : "One line per reminder. Empty restores defaults.",
            saveTitle: labels.save,
            cancelTitle: labels.cancel,
            resetTitle: labels.reset,
            lines: reminderLines,
            defaults: HealthReminders.defaultLines
        )
        guard let edited else { syncStudio(); return }
        reminderLines = edited
        do {
            try HealthReminders.save(edited, to: reminderFile)
        } catch {
            NSLog("KaelCat: failed to save reminders: %@", error.localizedDescription)
        }
        clearReminder()
        reminderScheduler.reset(now: elapsed(), intervalSeconds: currentReminderIntervalSeconds)
        // Give immediate visual feedback so the user sees their custom reminder text live.
        reminderScheduler.requestNow(now: elapsed() + 1.5)
        syncStudio()
    }

    private func editQuips() {
        if testMode { return }
        if quipPreset != 3 {
            quipPreset = 3 // built-in packs stay read-only; edits belong to the Custom pack
            saveOptions()
        }
        guard let edited = QuipBubble.presentEditor(lines: quipLines, lang: lang) else {
            syncStudio()
            return
        }
        quipLines = edited
        do {
            try Quips.save(edited, to: quipFile)
        } catch {
            NSLog("KaelCat: failed to save quips: %@", error.localizedDescription)
        }
        quipQueue = []
        currentQuip = nil
        quipBubble?.hide()
        nextQuipAt = elapsed() + 2.0
        syncStudio()
    }

    // MARK: - Complete Headless `--test` Regression Harness (1:1 Port of Desktop.cs --test)

    static func runHeadlessTests() -> Int32 {
        do {
            let t0 = CFAbsoluteTimeGetCurrent()

            // 1. Verify embedded cat artwork exists
            guard hasArtwork() else {
                throw MotionChecks.CheckError(message: "Embedded cat artwork missing")
            }

            // 2. Run 848-frame DesktopCat live simulation (14 coats, 16 actions, 3 timed paw hits, yarn, queued voice, 11 WAVs)
            let app = AppController(testMode: true)
            app.area = CGRect(x: 0, y: 0, width: 1920, height: 1080)
            app.dpi = 1.0
            app.scale = 1.16
            app.coat = 0
            app.selected = 1
            app.effects.setVolume(35)
            app.createCatSurface()

            for frameIdx in 0..<testFrames {
                app.count = frameIdx
                var input = FrameSample()
                input.time = 1.0 + Double(frameIdx) * 0.04
                input.dt = 0.04
                let tx: Int = frameIdx <= 14
                    ? (200 + frameIdx * 8)
                    : (frameIdx < 30 ? (312 + Int(round(Double(frameIdx - 14) * 21.125))) : 650)
                var px = tx
                if frameIdx >= 262 && frameIdx < 292 {
                    px = 570 + Int(round(70.0 * sin(Double(frameIdx - 262) * 1.05)))
                }
                input.pointer = CGPoint(x: px, y: 410)
                input.press = frameIdx == 65 ? 1 : (frameIdx == 84 ? 2 : (frameIdx == 105 ? 3 : 0))
                input.scroll = frameIdx == 126 ? 120 : 0
                if frameIdx == 157 { app.coat = 1 }
                if frameIdx == 330 { input.demo = "spinFall" }
                if frameIdx == 37 || frameIdx == 345 || frameIdx == 467 { input.volume = 1 }
                input.grab = frameIdx >= 437 && frameIdx < 463
                input.busy = frameIdx >= 482 && frameIdx < 502
                input.reset = (frameIdx == 0)
                if frameIdx >= 512 {
                    let index = frameIdx - 512
                    app.coat = app.testCoats[(index / 24) % app.testCoats.count]
                    input.reset = (index % 24 == 0)
                    if index % 24 == 2 { input.demo = "sit" }
                }

                let pose = app.renderCat(input)
                app.effects.step(pose.state, input.time, Cat.usesChirp(app.coat), pose.hit, pose.voice, pose.motionCue)

                let expected = frameIdx == 69 ? 1 : (frameIdx == 88 ? 2 : (frameIdx == 110 ? 3 : 0))
                if frameIdx >= 65 && frameIdx < 126 && pose.hit != expected {
                    throw MotionChecks.CheckError(message: "Unexpected paw contact at frame \(frameIdx), got \(pose.hit)")
                }
                app.seenActions.insert(pose.state)
                if pose.ball != nil { app.seenActions.insert("yarn") }
                if frameIdx > 345 && frameIdx < 437 && pose.voice { app.seenActions.insert("queued") }
                if frameIdx >= 512 && (frameIdx - 512) % 24 == 22, let buf = app.catBuffer {
                    var painted = 0
                    for x in stride(from: 0, to: buf.width, by: 3) {
                        for y in stride(from: 0, to: buf.height, by: 3) {
                            if ((buf.pixels[y * buf.width + x] >> 24) & 0xFF) > 200 { painted += 1 }
                        }
                    }
                    if painted < 90 {
                        throw MotionChecks.CheckError(message: "Empty coat \(app.coat) (painted=\(painted))")
                    }
                }
            }

            for key in actions {
                if !app.seenActions.contains(key) {
                    throw MotionChecks.CheckError(message: "Missing action \(key)")
                }
            }
            if !app.seenActions.contains("yarn") { throw MotionChecks.CheckError(message: "No yarn") }
            if !app.seenActions.contains("queued") { throw MotionChecks.CheckError(message: "Lost a volume event during a fall") }
            for name in Effects.names {
                if !app.effects.tested.contains(name) {
                    throw MotionChecks.CheckError(message: "Missing cue \(name)")
                }
            }
            for level in levels {
                try app.effects.setVolumeValidating(level)
            }
            app.effects.dispose()

            // 3. MotionChecks (30 / 60 / 120 Hz)
            try MotionChecks.verify()

            // 4. FusionChecks (animal-only gallery, legacy import, Roster storage and procedural voices)
            try FusionChecks.verify()

            // 5. Locale integrity (5 languages, 14 coats, 12 actions)
            try AppLocale.verifyAll(coatCount: coats.count, actionCount: 12)

            // 6. CursorToys procedural rendering (6 toys)
            for toyId in 0..<CursorToys.custom {
                guard let res = CursorToys.renderCursorBitmap(toyId: toyId, size: 48) else {
                    throw MotionChecks.CheckError(message: "Cursor toy bitmap nil: \(toyId)")
                }
                var alphaCount = 0
                for px in stride(from: 0, to: res.buffer.width, by: 2) {
                    for py in stride(from: 0, to: res.buffer.height, by: 2) {
                        if ((res.buffer.pixels[py * res.buffer.width + px] >> 24) & 0xFF) > 120 { alphaCount += 1 }
                    }
                }
                if alphaCount < 16 || res.hotX < 0 || res.hotX >= res.buffer.width || res.hotY < 0 || res.hotY >= res.buffer.height {
                    throw MotionChecks.CheckError(message: "Cursor toy bitmap invalid: \(toyId)")
                }
            }

            // 6.5. Typing companion mode: keyboard-active kitten plays above the cursor, clearing the text line
            let typingApp = AppController(testMode: true)
            let typingArea = GlobalInput.virtualScreenTopLeft()
            typingApp.area = typingArea
            typingApp.dpi = 1.0
            typingApp.scale = 1.16
            typingApp.coat = 1
            typingApp.selected = 1
            typingApp.createCatSurface()

            let workArea = GlobalInput.workAreaTopLeft(forTopLeft: CGPoint(x: typingArea.midX, y: typingArea.midY))
            let typingPointer = CGPoint(x: workArea.midX, y: workArea.midY + 40.0)
            let expectedAnchor = CGPoint(x: typingPointer.x, y: typingPointer.y - CGFloat(AppController.typingHoldDistance))
            let anchor = AppController.typingAnchor(for: typingPointer)
            if abs(anchor.x - expectedAnchor.x) > 0.001 || abs(anchor.y - expectedAnchor.y) > 0.001 {
                throw MotionChecks.CheckError(message: "Typing anchor should sit a fixed distance straight above the cursor, got \(anchor) for \(typingPointer)")
            }
            if anchor.y >= typingPointer.y {
                throw MotionChecks.CheckError(message: "Typing anchor must stay above the cursor")
            }
            let nearTopPointer = CGPoint(x: workArea.midX, y: workArea.minY + 110.0)
            let nearTopAnchor = AppController.typingAnchor(for: nearTopPointer)
            if nearTopAnchor.y > nearTopPointer.y - 60.0 || nearTopAnchor.y < workArea.minY {
                throw MotionChecks.CheckError(message: "Near-top typing anchor must stay visible and above the cursor, got \(nearTopAnchor)")
            }
            let edgePointer = CGPoint(x: workArea.minX + 4.0, y: typingPointer.y)
            let edgeAnchor = AppController.typingAnchor(for: edgePointer)
            if edgeAnchor.x < workArea.minX + 59.0 || edgeAnchor.x > workArea.maxX {
                throw MotionChecks.CheckError(message: "Typing anchor must stay inside the work area horizontally, got \(edgeAnchor)")
            }

            let playStates = Set(AppController.typingSelfPlayActions)
                .union(["wash", "knead", "earScratch", "peekBug", "purr360", "pounce", "meow"])
            var seenTypingPlay = Set<String>()
            var allTypingStates: [String: Int] = [:]
            var minTextClearance = Double.infinity
            var maxAnchorError = 0.0
            let typingStart = 1.0
            let frameDt = 0.04
            typingApp.noteKeystroke(at: typingStart)
            for i in 0..<500 { // 20 simulated seconds of uninterrupted typing
                let t = typingStart + Double(i) * frameDt
                if i % 25 == 0 { typingApp.noteKeystroke(at: t) }
                var sample = FrameSample()
                sample.time = t
                sample.dt = frameDt
                sample.pointer = typingPointer
                sample.reset = (i == 0)
                let catInput = typingApp.typingAdjusted(sample, dt: frameDt)
                _ = typingApp.renderCat(catInput)
                if t >= typingStart + 7.0 {
                    allTypingStates[typingApp.kitten.state, default: 0] += 1
                    if playStates.contains(typingApp.kitten.state) { seenTypingPlay.insert(typingApp.kitten.state) }
                    let anchorFrameY = Double(anchor.y - typingArea.minY)
                    maxAnchorError = max(maxAnchorError, abs(typingApp.kitten.y - anchorFrameY))
                    if let buf = typingApp.catBuffer {
                        var maxRow = -1
                        for y in stride(from: buf.height - 1, through: 0, by: -1) {
                            var opaque = false
                            for x in 0..<buf.width where ((buf.pixels[y * buf.width + x] >> 24) & 0xFF) > 24 {
                                opaque = true
                                break
                            }
                            if opaque { maxRow = y; break }
                        }
                        let bottomFrameY = (typingApp.kitten.y - Double(typingApp.side) * 0.7) + Double(maxRow)
                        let cursorFrameY = Double(typingPointer.y - typingArea.minY)
                        minTextClearance = min(minTextClearance, cursorFrameY - bottomFrameY)
                    }
                }
            }
            if maxAnchorError > 80.0 {
                throw MotionChecks.CheckError(message: "Typing kitten should settle above the cursor, got error \(maxAnchorError)")
            }
            if minTextClearance < 60.0 {
                throw MotionChecks.CheckError(message: "Typing kitten must not cover the cursor text line (clearance=\(minTextClearance))")
            }
            if seenTypingPlay.count < 2 {
                throw MotionChecks.CheckError(message: "Typing kitten should play by itself above the cursor (played \(seenTypingPlay), states \(allTypingStates))")
            }
            // Keyboard idle past the linger window: the kitten returns to the real cursor.
            let cursorFrameY = Double(typingPointer.y - typingArea.minY)
            for i in 0..<300 {
                let t = typingStart + 20.0 + Double(i) * frameDt
                var sample = FrameSample()
                sample.time = t
                sample.dt = frameDt
                sample.pointer = typingPointer
                let catInput = typingApp.typingAdjusted(sample, dt: frameDt)
                _ = typingApp.renderCat(catInput)
            }
            if abs(typingApp.kitten.y - cursorFrameY) > 90.0 {
                throw MotionChecks.CheckError(message: "Kitten should return to the cursor after typing stops (y=\(typingApp.kitten.y), cursor=\(cursorFrameY))")
            }

            // 6b. Random quips: built-in list + editor parsing (one phrase per Return)
            if Quips.defaultLines.count != 100 {
                throw MotionChecks.CheckError(message: "Expected 100 default quips, got \(Quips.defaultLines.count)")
            }
            for line in Quips.defaultLines where line.isEmpty || line.count > Quips.maxLineLength {
                throw MotionChecks.CheckError(message: "Invalid default quip: \(line)")
            }
            if Set(Quips.defaultLines).count != Quips.defaultLines.count {
                throw MotionChecks.CheckError(message: "Duplicate default quips")
            }
            let longLine = String(repeating: "长", count: 120)
            let parsedQuips = Quips.normalize(" 第一句 \n\n第二句\r\n第一句\n   \n" + longLine + "\n")
            if parsedQuips.count != 3 || parsedQuips[0] != "第一句" || parsedQuips[1] != "第二句" || parsedQuips[2].count != Quips.maxLineLength {
                throw MotionChecks.CheckError(message: "Quips.normalize failed: \(parsedQuips)")
            }
            let tmpQuip = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("kaelcat-quip-test.txt")
            try? FileManager.default.removeItem(at: tmpQuip)
            if Quips.load(from: tmpQuip) != Quips.defaultLines {
                throw MotionChecks.CheckError(message: "Missing quip file should fall back to defaults")
            }
            try Quips.save(["自定义一句", "第二句"], to: tmpQuip)
            if Quips.load(from: tmpQuip) != ["自定义一句", "第二句"] {
                throw MotionChecks.CheckError(message: "Quip file round-trip failed")
            }
            try Quips.save([], to: tmpQuip)
            if Quips.load(from: tmpQuip) != Quips.defaultLines {
                throw MotionChecks.CheckError(message: "Saving an empty list should restore defaults")
            }
            try? FileManager.default.removeItem(at: tmpQuip)

            // 7. StudioWindow headless snapshots across all 5 locales, 4 tabs, light & dark modes, 1.0x..2.0x DPI
            let testDpis: [Float] = [1.0, 1.25, 1.5, 1.75, 2.0]
            let snapDir = (ProcessInfo.processInfo.environment["KAELCAT_SNAPSHOT_DIR"] ?? ProcessInfo.processInfo.environment["PAWCURSOR_SNAPSHOT_DIR"])
            let studioProbe = StudioWindow()
            for id in 0..<AppLocale.count {
                var st = StudioWindow.State()
                st.coat = AnimalBook.galleryIds[id % AnimalBook.galleryIds.count]
                st.size = 1
                st.volumeIndex = 2
                st.lang = id
                st.cursorToy = (id + 1) % CursorToys.custom
                st.yarn = true
                st.hideFromCapture = true
                st.laserTrail = true
                st.toyReaction = true
                st.dpi = testDpis[id]
                let snap = studioProbe.snapshot(state: st, tab: id % 4, darkMode: id % 2 == 1)
                let midAlpha = (snap.pixels[(snap.height / 2) * snap.width + (snap.width / 2)] >> 24) & 0xFF
                if snap.width < 700 || midAlpha < 200 {
                    throw MotionChecks.CheckError(message: "StudioWindow render failed for locale \(id)")
                }
                if let dir = snapDir, !dir.isEmpty, let cg = snap.makeCGImage() {
                    let url = URL(fileURLWithPath: dir).appendingPathComponent("studio_lang\(id)_tab\(id % 4).png")
                    let rep = NSBitmapImageRep(cgImage: cg)
                    if let png = rep.representation(using: .png, properties: [:]) {
                        try? png.write(to: url)
                    }
                }
            }
            // Every companion gallery page must render (including the last partial page).
            let pageCount = max(1, (AnimalBook.galleryIds.count + 14) / 15)
            for p in 0..<pageCount {
                var st = StudioWindow.State()
                st.book = Roster()
                st.coat = AnimalBook.galleryIds[min(p * 15, AnimalBook.galleryIds.count - 1)]
                st.size = 1
                st.volumeIndex = 2
                st.lang = 0
                st.dpi = 1
                let snap = studioProbe.snapshot(state: st, tab: 0, darkMode: false)
                if snap.makeCGImage() == nil {
                    throw MotionChecks.CheckError(message: "StudioWindow gallery page \(p) render failed")
                }
            }
            if let dir = snapDir, !dir.isEmpty {
                func saveSnap(_ name: String, kind: Int, id: Int, lang: Int, tab: Int, dark: Bool, dpi: Float = 1.5) {
                    let r = Roster()
                    r.select(Partner.make(kind, id))
                    var st = StudioWindow.State()
                    st.book = r
                    st.coat = (kind == Partner.cat ? id : 0)
                    st.size = 1
                    st.volumeIndex = 2
                    st.lang = lang
                    st.cursorToy = (tab == 1 ? CursorToys.fish : CursorToys.defaultId)
                    st.yarn = true
                    st.hideFromCapture = true
                    st.laserTrail = true
                    st.toyReaction = true
                    st.dpi = dpi
                    let snap = studioProbe.snapshot(state: st, tab: tab, darkMode: dark)
                    if let cg = snap.makeCGImage(),
                       let png = NSBitmapImageRep(cgImage: cg).representation(using: .png, properties: [:]) {
                        try? png.write(to: URL(fileURLWithPath: dir).appendingPathComponent(name))
                    }
                }
                saveSnap("studio-cat.png", kind: Partner.cat, id: 1, lang: 0, tab: 0, dark: false)
                saveSnap("studio-cat-dark.png", kind: Partner.cat, id: 0, lang: 0, tab: 0, dark: true)
                saveSnap("studio-cursor.png", kind: Partner.cat, id: 3, lang: 0, tab: 1, dark: true)
                saveSnap("studio-volume.png", kind: Partner.cat, id: 6, lang: 0, tab: 3, dark: false)
                saveSnap("studio-cat-en.png", kind: Partner.cat, id: 1, lang: 2, tab: 0, dark: false)
            }
            studioProbe.dispose()


            let ms = Int(((CFAbsoluteTimeGetCurrent() - t0) * 1000.0).rounded())
            print("PASS: \(AnimalBook.companionCount) animal gallery choices, Roster storage migration and legacy non-animal rejection")
            print("PASS: \(testFrames) frames / \(AnimalBook.companionCount) companions / 16 actions / 3 timed paw hits / 11 embedded cues")
            print("PASS: live motion at 30, 60 and 120 Hz / short and long chases, turns, wake-up, busy cursor, 12 Studio actions and their sounds, triple swat, mute, gesture switching, pet, 17-click burst, roll and paw placement")
            // Optional developer export of companion gallery portraits (catN.png)
            if let dir = (ProcessInfo.processInfo.environment["KAELCAT_PORTRAIT_DIR"] ?? ProcessInfo.processInfo.environment["PAWCURSOR_PORTRAIT_DIR"]), !dir.isEmpty {
                try? FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
                let rdir = (ProcessInfo.processInfo.environment["KAELCAT_RESOURCE_DIR"] ?? ProcessInfo.processInfo.environment["PAWCURSOR_RESOURCE_DIR"] ?? "")
                if !rdir.isEmpty { try? FileManager.default.createDirectory(atPath: rdir, withIntermediateDirectories: true) }
                for id in AnimalBook.galleryIds {
                    if let out = Cat.portraitBuffer(id), let cg = out.makeCGImage(),
                       let png = NSBitmapImageRep(cgImage: cg).representation(using: .png, properties: [:]) {
                        try? png.write(to: URL(fileURLWithPath: dir).appendingPathComponent("cat\(id).png"))
                        if id >= AnimalBook.first && !rdir.isEmpty {
                            try? png.write(to: URL(fileURLWithPath: rdir).appendingPathComponent("cat\(id).png"))
                        }
                    }
                }
            // Also export Studio animals-only page, pointer page (with yarn preview mid-swing) and yarn close-up.
            do {
                let st = StudioWindow()
                var stState = StudioWindow.State()
                if let forcedLang = ProcessInfo.processInfo.environment["KAELCAT_STUDIO_LANG"].flatMap(Int.init) {
                    stState.lang = forcedLang
                    if forcedLang >= 2 {
                        stState.quipPreset = 2 // English short phrases for overseas Studio screenshots
                        stState.cursorToy = 3 // Yarn ball toy
                        stState.typingDistance = 0
                        stState.salaryEnabled = true
                        stState.salary.monthlySalary = 6000
                    }
                }
                stState.artReady = true
                st.syncState(stState)
                st.beginDraft(stState)
                st.dpi = 1.0
                if let cg = st.frame(scale: 1.0, darkMode: false).makeCGImage(),
                   let png = NSBitmapImageRep(cgImage: cg).representation(using: .png, properties: [:]) {
                    try? png.write(to: URL(fileURLWithPath: dir).appendingPathComponent("studio-animals.png"))
                }
                st.dispatch("tab", 3)
                st.frame(scale: 1.0, darkMode: false)
                if let cg = st.frame(scale: 1.0, darkMode: false).makeCGImage(),
                   let png = NSBitmapImageRep(cgImage: cg).representation(using: .png, properties: [:]) {
                    try? png.write(to: URL(fileURLWithPath: dir).appendingPathComponent("studio-companion.png"))
                }
                st.dispatch("tab", 7)
                if let cg = st.frame(scale: 1.0, darkMode: false).makeCGImage(),
                   let png = NSBitmapImageRep(cgImage: cg).representation(using: .png, properties: [:]) {
                    try? png.write(to: URL(fileURLWithPath: dir).appendingPathComponent("studio-modes.png"))
                }
                st.dispatch("tab", 6)
                if let cg = st.frame(scale: 1.0, darkMode: false).makeCGImage(),
                   let png = NSBitmapImageRep(cgImage: cg).representation(using: .png, properties: [:]) {
                    try? png.write(to: URL(fileURLWithPath: dir).appendingPathComponent("studio-settings.png"))
                }
                st.dispatch("tab", 0)
                st.dispatch("lookEdit", 0)
                st.dispatch("lookPart", 0)
                st.dispatch("lookPaint", 10)
                if let cg = st.frame(scale: 1.0, darkMode: false).makeCGImage(),
                   let png = NSBitmapImageRep(cgImage: cg).representation(using: .png, properties: [:]) {
                    try? png.write(to: URL(fileURLWithPath: dir).appendingPathComponent("studio-look-draft.png"))
                }
                st.dispatch("lookBack", 0)
                st.dispatch("tab", 1)
                st.inside = true
                for i in 0..<40 {
                    let ang = Double(i) * 0.24
                    st.stagePointer = CGPoint(x: 180 + 95 * cos(ang), y: 98 + 32 * sin(ang * 1.7))
                    st.stepPreview(1.0 / 60.0)
                }
                if let cg = st.frame(scale: 1.0, darkMode: false).makeCGImage(),
                   let png = NSBitmapImageRep(cgImage: cg).representation(using: .png, properties: [:]) {
                    try? png.write(to: URL(fileURLWithPath: dir).appendingPathComponent("studio-pointer-yarn.png"))
                    for (tabIdx, name) in [(2, "studio-actions"), (4, "studio-salary"), (5, "studio-voice"), (6, "studio-settings")] {
                    st.dispatch("tab", tabIdx)
                    st.frame(scale: 1.0, darkMode: false)
                    if let cg = st.frame(scale: 1.0, darkMode: false).makeCGImage(),
                       let png = NSBitmapImageRep(cgImage: cg).representation(using: .png, properties: [:]) {
                        try? png.write(to: URL(fileURLWithPath: dir).appendingPathComponent("\(name).png"))
                    }
                }
            }
                // Close-up of volumetric 2.5D yarn balls at small/medium/large animal scales for visual QA.
                for (name, bscale, rdraw) in [("small", CGFloat(0.70/1.16), CGFloat(22.0)), ("mid", CGFloat(1.0), CGFloat(36.0)), ("large", CGFloat(1.54/1.16), CGFloat(48.0))] {
                    let qb = PixelBuffer(width: 320, height: 320)
                    let qctx = qb.context
                    qctx.setFillColor(ARGBColor(argb: 0xfffff3e2).cgColor)
                    qctx.fill(CGRect(x: 0, y: 0, width: 320, height: 320))
                    let qphys = YarnStringPhysics()
                    qphys.ballScale = bscale
                    qphys.reset(pointer: CGPoint(x: 100, y: 40))
                    for k in 0..<36 {
                        qphys.step(dt: 1.0/60.0, pointer: CGPoint(x: 100 + CGFloat(k)*2.2, y: 40 + CGFloat(k)*0.8), time: Double(k)/60.0)
                    }
                    // Render string separately, then draw the ball enlarged to inspect strand texture.
                    YarnStringRenderer.drawYarnBallForQA(qctx, physics: qphys, center: CGPoint(x: 165, y: 195), radius: rdraw)
                    if let cg = qb.makeCGImage(), let png = NSBitmapImageRep(cgImage: cg).representation(using: .png, properties: [:]) {
                        try? png.write(to: URL(fileURLWithPath: dir).appendingPathComponent("yarn-ball-\(name).png"))
                    }
                }
            }
            }
            print("PASS: 6 procedural CursorToys + 5-locale StudioWindow snapshots (light/dark, 1.0x-2.0x DPI) in \(ms) ms")
            let probeArea = CGRect(x: 0, y: 0, width: 1440, height: 900)
            let probePtr = CGPoint(x: 700, y: 500)
            let clear = SmartSpace.bestAnchor(pointer: probePtr, workArea: probeArea, keepOut: [], preferredDistance: 88)
            let blockedBox = SmartSpace.footprint(at: clear).insetBy(dx: -4, dy: -4)
            let blocker = CGRect(x: blockedBox.minX - 6, y: blockedBox.minY - 6, width: blockedBox.width + 12, height: blockedBox.height + 12)
            let moved = SmartSpace.bestAnchor(pointer: probePtr, workArea: probeArea, keepOut: [blocker], preferredDistance: 88)
            precondition(moved != clear && !SmartSpace.footprint(at: moved).intersects(blocker), "SmartSpace failed to dodge a keep-out banner")
            precondition(moved.y < probePtr.y - 20, "SmartSpace dropped anchor below the cursor line")
            do {
                let bankTest = Effects(testing: true)
                try bankTest.setVolumeValidating(35)
                for sampleId in [16, 20, 22, 34, 63, 80, 82] {
                    let source = Effects.voiceKey(sampleId)
                    let spec: [(String, Int, Bool, String?)] = [
                        ("meow", 0, true, nil), ("walk", 0, false, nil), ("pawLeft", 1, false, nil),
                        ("knead", 0, false, nil), ("wash", 0, false, "rub"), ("pet", 0, false, nil),
                        ("sleep", 0, false, nil), ("roll", 0, false, nil)
                    ]
                    var t = 100.0
                    for (st, h, v, cue) in spec {
                        bankTest.tested.removeAll()
                        bankTest.partnerStep(id: sampleId, state: st, now: t, orange: false, hit: h, voice: v, motionCue: cue)
                        t += 1.3
                    }
                    _ = source
                    precondition(bankTest.volume == 35 && bankTest.validationErrors.isEmpty, "layered sound bank failed validation for coat \(sampleId)")
                }
                // Direct clip presence check across all expected @ layers
                let layerCheck = Effects(testing: true)
                try layerCheck.setVolumeValidating(35)
                layerCheck.tested.removeAll()
                layerCheck.partnerStep(id: 18, state: "meow", now: 10, orange: false, hit: 0, voice: true, motionCue: nil)
                precondition(layerCheck.tested.contains("@reply"), "species voice did not route to layered @reply: \(layerCheck.tested)")
                layerCheck.tested.removeAll()
                layerCheck.partnerStep(id: 18, state: "purr360", now: 12, orange: false, hit: 0, voice: false, motionCue: nil)
                precondition(layerCheck.tested.contains("@happy"), "species purr360 did not route to @happy")
                // Restore default cat profile afterwards.
                layerCheck.partnerStep(id: 0, state: "idle", now: 20, orange: false, hit: 0, voice: true, motionCue: nil)
                precondition(layerCheck.tested.contains("meow"), "cat voice did not restore original meow")
            }
            print("PASS: typing companion mode — kitten plays \(seenTypingPlay.sorted()) above the cursor (min text clearance \(Int(minTextClearance.rounded()))pt, anchor error \(Int(maxAnchorError.rounded()))px) and returns after keyboard idles")
            print("PASS: random quips — 100 built-in lines, one phrase per Return, file round-trip, empty list restores defaults")
            try StudioAndMotionChecks.verify()
            try NewFeaturesChecks.verify()
            print("PASS: KaelCat v1.3 companion modes, pointer guard, look draft, fox presets & self-update checks")
            return 0
        } catch {
            fputs("TEST FAILED: \(error)\n", stderr)
            return 1
        }
    }
}
