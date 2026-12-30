import Foundation
import AppKit
import Carbon
import CoreGraphics
import IOKit.hid

/// Global macOS desktop input monitor, Carbon `Option + P` global hotkey,
/// and multi-screen top-left coordinate mapping (1:1 compatible with Windows virtual screen coordinates).
final class GlobalInput {
    private static weak var activeInstance: GlobalInput?

    private var globalMonitor: Any?
    private var localMonitor: Any?
    private var globalKeyMonitor: Any?
    private var localKeyMonitor: Any?
    private var keyEventTap: CFMachPort?
    private var keyRunLoopSource: CFRunLoopSource?
    private var lastKeyMonitorCheck: CFAbsoluteTime = 0
    private var hidManager: IOHIDManager?
    private var hidKeyboardCount: Int = 0
    private var tapReady: Bool = false
    private var hidReady: Bool = false
    private var hotKeyRef: EventHotKeyRef?
    private var hotKeyHandler: EventHandlerRef?

    private let lock = NSLock()
    private var pendingPress: Int = 0
    private var pendingWheel: Int = 0
    private var pendingAltMiddle: Bool = false

    var onHotkeyToggleStudio: (() -> Void)?
    var onAltMiddleClick: (() -> Void)?
    /// Fired on the rhythm of keyboard input only (privacy-safe: the event payload,
    /// key codes and characters are never inspected).
    var onKeystroke: (() -> Void)?
    /// Fired (debounced) only when the Return / keypad Enter control key is pressed.
    /// Used solely for the opt-in "Return triggers a quip" feature; characters are never read.
    var onReturnKey: (() -> Void)?
    private var lastReturnNotifyAt: TimeInterval = 0
    var isMonitoring: Bool { globalMonitor != nil }
    private(set) var hotkeyRegistered: Bool = false
    /// True when keyboard rhythm monitoring is live (listen-only CGEventTap and/or raw HID keyboard).
    var keyMonitorReady: Bool { tapReady || hidReady }
    /// True when the raw HID hardware keyboard monitor is live (works even under Secure Event Input).
    var hardwareKeyMonitorReady: Bool { hidReady }
    /// Input Monitoring permission state for this process (listen-only event access).
    static var inputMonitoringGranted: Bool { CGPreflightListenEventAccess() }

    // MARK: - Top-Left Coordinate System Helpers

    /// Primary display height (macOS AppKit origin is bottom-left of primary screen).
    static func primaryScreenHeight() -> CGFloat {
        return NSScreen.screens.first?.frame.height ?? 900.0
    }

    /// Current mouse location in top-left global desktop coordinates (x right, y down).
    static func cursorTopLeft() -> CGPoint {
        let p = NSEvent.mouseLocation
        let h = primaryScreenHeight()
        return CGPoint(x: p.x, y: h - p.y)
    }

    /// Converts an AppKit bottom-left screen rect into top-left global coordinates.
    static func appKitRectToTopLeft(_ r: NSRect) -> CGRect {
        let h = primaryScreenHeight()
        return CGRect(x: r.origin.x, y: h - r.maxY, width: r.width, height: r.height)
    }

    /// Screen containing the given top-left point (or primary screen as fallback).
    static func screen(forTopLeft pt: CGPoint) -> NSScreen {
        let h = primaryScreenHeight()
        let appKitPt = NSPoint(x: pt.x, y: h - pt.y)
        for s in NSScreen.screens {
            if s.frame.contains(appKitPt) { return s }
        }
        return NSScreen.main ?? NSScreen.screens.first!
    }

    /// Visible working area (excluding menu bar & Dock) in top-left coordinates.
    static func workAreaTopLeft(forTopLeft pt: CGPoint) -> CGRect {
        return appKitRectToTopLeft(screen(forTopLeft: pt).visibleFrame)
    }

    /// Union of all displays' frames in top-left coordinates (equivalent to `SystemInformation.VirtualScreen`).
    static func virtualScreenTopLeft() -> CGRect {
        var union = CGRect.null
        for s in NSScreen.screens {
            let r = appKitRectToTopLeft(s.frame)
            union = union.isNull ? r : union.union(r)
        }
        return union.isNull ? CGRect(x: 0, y: 0, width: 1440, height: 900) : union
    }

    static func backingScale(forTopLeft pt: CGPoint) -> CGFloat {
        return max(1.0, screen(forTopLeft: pt).backingScaleFactor)
    }

    /// Current mouse button bitmask: bit 0 = left, bit 1 = right, bit 2 = middle.
    static func currentButtonMask() -> Int {
        let pressed = NSEvent.pressedMouseButtons
        var mask = 0
        if (pressed & 1) != 0 { mask |= 1 }
        if (pressed & 2) != 0 { mask |= 2 }
        if (pressed & 4) != 0 { mask |= 4 }
        return mask
    }

    // MARK: - System Pointer Shape Classification (no screen recording permission)

    /// Pure mapping from AppKit cursor selector name to pointer kind (deterministic & unit-testable).
    static func classifyCursorName(_ name: String, visible: Bool = true) -> PointerCursorKind {
        if !visible { return .hidden }
        switch name {
        case "": return .unavailable
        case "arrowCursor", "pointingHandCursor", "openHandCursor", "closedHandCursor":
            return .normal
        case "IBeamCursor", "IBeamCursorForVerticalLayout":
            return .text
        case "crosshairCursor", "resizeLeftCursor", "resizeRightCursor", "resizeUpCursor",
             "resizeDownCursor", "resizeLeftRightCursor", "resizeUpDownCursor":
            return .precision
        default:
            return .normal
        }
    }

    private static let cachedSystemCursors: [(PointerCursorKind, NSCursor)] = {
        let names = [
            "arrowCursor", "pointingHandCursor", "openHandCursor", "closedHandCursor",
            "IBeamCursor", "IBeamCursorForVerticalLayout", "crosshairCursor",
            "resizeLeftCursor", "resizeRightCursor", "resizeUpCursor", "resizeDownCursor",
            "resizeLeftRightCursor", "resizeUpDownCursor"
        ]
        var list: [(PointerCursorKind, NSCursor)] = []
        list.reserveCapacity(names.count)
        for name in names {
            let sel = NSSelectorFromString(name)
            guard (NSCursor.self as AnyObject).responds(to: sel),
                  let cur = (NSCursor.self as AnyObject).perform(sel)?.takeUnretainedValue() as? NSCursor else {
                continue
            }
            list.append((classifyCursorName(name, visible: true), cur))
        }
        return list
    }()

    /// Classifies an NSCursor instance by matching the cached AppKit system cursor table (zero selector lookup per call).
    static func classifySystemCursor(_ cursor: NSCursor?, visible: Bool = true) -> PointerCursorKind {
        if !visible { return .hidden }
        guard let c = cursor else { return .unavailable }
        for (kind, sample) in cachedSystemCursors {
            if sample === c || sample.isEqual(c) {
                return kind
            }
        }
        return .normal
    }

    static func currentCursorKind() -> PointerCursorKind {
        classifySystemCursor(NSCursor.currentSystem, visible: true)
    }

    static func isOptionDown() -> Bool {
        return NSEvent.modifierFlags.contains(.option)
    }

    // MARK: - Event Monitors

    func start() {
        stop()
        let mask: NSEvent.EventTypeMask = [.leftMouseDown, .rightMouseDown, .otherMouseDown, .scrollWheel]
        globalMonitor = NSEvent.addGlobalMonitorForEvents(matching: mask) { [weak self] event in
            self?.handleEvent(event)
        }
        localMonitor = NSEvent.addLocalMonitorForEvents(matching: mask) { [weak self] event in
            self?.handleEvent(event)
            return event
        }

        // Privacy-safe keyboard activity monitor (keyDown rhythm only, payload ignored).
        // A listen-only CGEventTap is gated by the Input Monitoring permission, whereas
        // NSEvent global key monitors silently require Accessibility instead.
        installGlobalKeyTap(requestAccess: true)
        if CGPreflightListenEventAccess() {
            installHardwareKeyMonitor()
        }
        let keyMask: NSEvent.EventTypeMask = .keyDown
        localKeyMonitor = NSEvent.addLocalMonitorForEvents(matching: keyMask) { [weak self] event in
            self?.onKeystroke?()
            if event.keyCode == 36 || event.keyCode == 76 { self?.notifyReturnKey() }
            return event
        }
    }

    // MARK: - Raw HID Keyboard Monitor (IOHIDManager)

    // Raw HID keyboard activity, gated by the Input Monitoring permission. Unlike CGEventTap
    // and NSEvent global monitors, IOHIDManager still reports hardware keystrokes while another
    // app holds Secure Event Input (e.g. terminals / Electron apps), so the rhythm keeps working.
    // Privacy-safe: only the fact that the keyboard reported activity is used — usage, key
    // codes and values are never read or stored.

    private static let hidKeyValueCallback: IOHIDValueCallback = { context, _, _, value in
        guard let context else { return }
        let input = Unmanaged<GlobalInput>.fromOpaque(context).takeUnretainedValue()
        // Inspect only the control-key usage (40 = Return, 88 = Keypad Enter) and down state;
        // no character payload is ever read. Page 7 = HID keyboard/keypad page.
        let elem = IOHIDValueGetElement(value)
        let page = IOHIDElementGetUsagePage(elem)
        let usage = IOHIDElementGetUsage(elem)
        let isReturnDown = (page == 7 && (usage == 40 || usage == 88) && IOHIDValueGetIntegerValue(value) == 1)
        if Thread.isMainThread {
            input.onKeystroke?()
            if isReturnDown { input.notifyReturnKey() }
        } else {
            DispatchQueue.main.async {
                input.onKeystroke?()
                if isReturnDown { input.notifyReturnKey() }
            }
        }
    }

    private func notifyReturnKey() {
        let fire = { [weak self] in
            guard let self else { return }
            let now = ProcessInfo.processInfo.systemUptime
            guard now - self.lastReturnNotifyAt > 0.12 else { return }
            self.lastReturnNotifyAt = now
            self.onReturnKey?()
        }
        if Thread.isMainThread { fire() } else { DispatchQueue.main.async(execute: fire) }
    }

    private static let hidDeviceMatched: IOHIDDeviceCallback = { context, _, _, _ in
        guard let context else { return }
        let input = Unmanaged<GlobalInput>.fromOpaque(context).takeUnretainedValue()
        input.hidKeyboardCount += 1
        input.hidReady = true
    }

    private static let hidDeviceRemoved: IOHIDDeviceCallback = { context, _, _, _ in
        guard let context else { return }
        let input = Unmanaged<GlobalInput>.fromOpaque(context).takeUnretainedValue()
        input.hidKeyboardCount = max(0, input.hidKeyboardCount - 1)
        input.hidReady = input.hidKeyboardCount > 0
    }

    private var hidInstallAt: CFAbsoluteTime = 0

    private func installHardwareKeyMonitor() {
        guard hidManager == nil else { return }
        hidInstallAt = CFAbsoluteTimeGetCurrent()
        let manager = IOHIDManagerCreate(kCFAllocatorDefault, IOOptionBits(kIOHIDOptionsTypeNone))
        let matching: [String: Any] = [
            kIOHIDDeviceUsagePageKey: kHIDPage_GenericDesktop,
            kIOHIDDeviceUsageKey: kHIDUsage_GD_Keyboard
        ]
        IOHIDManagerSetDeviceMatching(manager, matching as CFDictionary)
        let context = Unmanaged.passUnretained(self).toOpaque()
        IOHIDManagerRegisterInputValueCallback(manager, GlobalInput.hidKeyValueCallback, context)
        IOHIDManagerRegisterDeviceMatchingCallback(manager, GlobalInput.hidDeviceMatched, context)
        IOHIDManagerRegisterDeviceRemovalCallback(manager, GlobalInput.hidDeviceRemoved, context)
        IOHIDManagerScheduleWithRunLoop(manager, CFRunLoopGetMain(), CFRunLoopMode.commonModes.rawValue)
        let status = IOHIDManagerOpen(manager, IOOptionBits(kIOHIDOptionsTypeNone))
        if status == kIOReturnSuccess {
            hidManager = manager
        } else {
            IOHIDManagerUnscheduleFromRunLoop(manager, CFRunLoopGetMain(), CFRunLoopMode.commonModes.rawValue)
            hidReady = false
        }
    }

    private func teardownHardwareKeyMonitor() {
        guard let manager = hidManager else { return }
        IOHIDManagerUnscheduleFromRunLoop(manager, CFRunLoopGetMain(), CFRunLoopMode.commonModes.rawValue)
        IOHIDManagerRegisterInputValueCallback(manager, nil, nil)
        IOHIDManagerRegisterDeviceMatchingCallback(manager, nil, nil)
        IOHIDManagerRegisterDeviceRemovalCallback(manager, nil, nil)
        IOHIDManagerClose(manager, IOOptionBits(kIOHIDOptionsTypeNone))
        hidManager = nil
        hidKeyboardCount = 0
        hidReady = false
    }

    /// Called periodically from the main loop: if the user grants Input Monitoring
    /// while the app is already running, swap the fallback for the live listen-only tap
    /// and bring up the raw HID keyboard monitor.
    func refreshKeyMonitorIfNeeded() {
        let hidStale = !hidReady && hidKeyboardCount == 0 && hidManager != nil && CFAbsoluteTimeGetCurrent() - hidInstallAt > 5.0
        guard !tapReady || !hidReady || hidStale else { return }
        let now = CFAbsoluteTimeGetCurrent()
        guard now - lastKeyMonitorCheck >= 1.5 else { return }
        lastKeyMonitorCheck = now
        let cgGranted = CGPreflightListenEventAccess()
        let hidGranted = IOHIDCheckAccess(kIOHIDRequestTypeListenEvent) == kIOHIDAccessTypeGranted
        guard cgGranted || hidGranted else { return }
        if !tapReady && cgGranted {
            if let gk = globalKeyMonitor {
                NSEvent.removeMonitor(gk)
                globalKeyMonitor = nil
            }
            if let tap = keyEventTap {
                if let source = keyRunLoopSource {
                    CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes)
                    keyRunLoopSource = nil
                }
                CGEvent.tapEnable(tap: tap, enable: false)
                CFMachPortInvalidate(tap)
                keyEventTap = nil
            }
            installGlobalKeyTap(requestAccess: false)
        }
        // Rebuild HID session if permission was just re-granted or after an ad-hoc re-sign left
        // an open-but-deviceless HID manager; once user toggles the switch off/on this recovers.
        if !hidReady && (hidManager == nil || hidStale) {
            teardownHardwareKeyMonitor()
            installHardwareKeyMonitor()
        }
    }

    func forceRefreshKeyMonitors() {
        lastKeyMonitorCheck = 0
        refreshKeyMonitorIfNeeded()
    }

    private func installGlobalKeyTap(requestAccess: Bool) {
        lastKeyMonitorCheck = CFAbsoluteTimeGetCurrent()
        if requestAccess && !CGPreflightListenEventAccess() {
            // Ask the system to register this app under Input Monitoring (no-op if already listed).
            _ = CGRequestListenEventAccess()
        }
        let mask = CGEventMask(1 << CGEventType.keyDown.rawValue)
        let callback: CGEventTapCallBack = { _, type, event, refcon in
            guard let refcon else { return Unmanaged.passUnretained(event) }
            let input = Unmanaged<GlobalInput>.fromOpaque(refcon).takeUnretainedValue()
            if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
                if let tap = input.keyEventTap { CGEvent.tapEnable(tap: tap, enable: true) }
                return Unmanaged.passUnretained(event)
            }
            if type == .keyDown {
                // Privacy-safe: the event payload, key codes and characters are never inspected.
                let keycode = event.getIntegerValueField(CGEventField.keyboardEventKeycode)
                let isReturn = (keycode == 36 || keycode == 76)
                if Thread.isMainThread {
                    input.onKeystroke?()
                    if isReturn { input.notifyReturnKey() }
                } else {
                    DispatchQueue.main.async {
                        input.onKeystroke?()
                        if isReturn { input.notifyReturnKey() }
                    }
                }
            }
            return Unmanaged.passUnretained(event)
        }
        if CGPreflightListenEventAccess(),
           let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .tailAppendEventTap,
            options: .listenOnly,
            eventsOfInterest: mask,
            callback: callback,
            userInfo: Unmanaged.passUnretained(self).toOpaque()
        ) {
            keyEventTap = tap
            let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
            keyRunLoopSource = source
            CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
            CGEvent.tapEnable(tap: tap, enable: true)
            tapReady = true
        } else {
            // Fallback for users who granted Accessibility instead of Input Monitoring.
            tapReady = false
            if globalKeyMonitor == nil {
                globalKeyMonitor = NSEvent.addGlobalMonitorForEvents(matching: .keyDown) { [weak self] ev in
                    self?.onKeystroke?()
                    if ev.keyCode == 36 || ev.keyCode == 76 { self?.notifyReturnKey() }
                }
            }
        }
    }

    func stop() {
        if let g = globalMonitor {
            NSEvent.removeMonitor(g)
            globalMonitor = nil
        }
        if let l = localMonitor {
            NSEvent.removeMonitor(l)
            localMonitor = nil
        }
        if let gk = globalKeyMonitor {
            NSEvent.removeMonitor(gk)
            globalKeyMonitor = nil
        }
        if let lk = localKeyMonitor {
            NSEvent.removeMonitor(lk)
            localKeyMonitor = nil
        }
        if let source = keyRunLoopSource {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes)
            keyRunLoopSource = nil
        }
        if let tap = keyEventTap {
            CGEvent.tapEnable(tap: tap, enable: false)
            CFMachPortInvalidate(tap)
            keyEventTap = nil
        }
        tapReady = false
        teardownHardwareKeyMonitor()
        unregisterHotkey()
    }

    private func handleEvent(_ event: NSEvent) {
        var pressBit = 0
        var wheelDelta = 0
        var altMid = false

        switch event.type {
        case .leftMouseDown:
            pressBit = 1
        case .rightMouseDown:
            pressBit = 2
        case .otherMouseDown:
            if event.buttonNumber == 2 {
                if event.modifierFlags.contains(.option) {
                    altMid = true
                } else {
                    pressBit = 4
                }
            }
        case .scrollWheel:
            let dy = event.hasPreciseScrollingDeltas ? event.scrollingDeltaY * 3.0 : event.scrollingDeltaY * 40.0
            if abs(dy) >= 0.5 {
                // Match Windows convention (`wheel -= rawDelta`)
                wheelDelta = -Int(dy.rounded())
            }
        default:
            break
        }

        if pressBit == 0 && wheelDelta == 0 && !altMid { return }

        lock.lock()
        pendingPress |= pressBit
        pendingWheel += wheelDelta
        if altMid { pendingAltMiddle = true }
        lock.unlock()

        if altMid {
            DispatchQueue.main.async { [weak self] in
                self?.onAltMiddleClick?()
            }
        }
    }

    func consumeRaw() -> (press: Int, wheel: Int) {
        lock.lock()
        let p = pendingPress
        let w = pendingWheel
        pendingPress = 0
        pendingWheel = 0
        pendingAltMiddle = false
        lock.unlock()
        return (p, w)
    }

    func flush() {
        lock.lock()
        pendingPress = 0
        pendingWheel = 0
        pendingAltMiddle = false
        lock.unlock()
    }

    // MARK: - Global Carbon Hotkey (Option + P, no Accessibility prompt needed)

    @discardableResult
    func registerOptionPHotkey() -> Bool {
        if hotkeyRegistered { return true }
        GlobalInput.activeInstance = self

        var eventType = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )
        let statusHandler = InstallEventHandler(
            GetApplicationEventTarget(),
            { _, event, _ -> OSStatus in
                var hkID = EventHotKeyID()
                let err = GetEventParameter(
                    event,
                    EventParamName(kEventParamDirectObject),
                    EventParamType(typeEventHotKeyID),
                    nil,
                    MemoryLayout<EventHotKeyID>.size,
                    nil,
                    &hkID
                )
                if err == noErr && hkID.id == 1 {
                    DispatchQueue.main.async {
                        GlobalInput.activeInstance?.onHotkeyToggleStudio?()
                    }
                }
                return noErr
            },
            1,
            &eventType,
            nil,
            &hotKeyHandler
        )
        guard statusHandler == noErr else { return false }

        let hotKeyID = EventHotKeyID(signature: OSType(0x50415743), id: 1) // 'PAWC'
        let statusKey = RegisterEventHotKey(
            UInt32(kVK_ANSI_P),
            UInt32(optionKey),
            hotKeyID,
            GetApplicationEventTarget(),
            0,
            &hotKeyRef
        )
        hotkeyRegistered = (statusKey == noErr)
        return hotkeyRegistered
    }

    func unregisterHotkey() {
        if let ref = hotKeyRef {
            UnregisterEventHotKey(ref)
            hotKeyRef = nil
        }
        if let handler = hotKeyHandler {
            RemoveEventHandler(handler)
            hotKeyHandler = nil
        }
        hotkeyRegistered = false
    }

    deinit {
        stop()
    }
}


/// Pure classification for the Studio input-monitoring self-check banner.
/// 0 = healthy, 1 = permission not granted, 2 = granted per TCC but listeners are not live.
enum KeyPermissionPolicy {
    static func issue(inputMonitoringGranted: Bool, hidGranted: Bool, keyMonitorReady: Bool) -> Int {
        if !inputMonitoringGranted && !hidGranted { return 1 }
        if !keyMonitorReady { return 2 }
        return 0
    }
}
