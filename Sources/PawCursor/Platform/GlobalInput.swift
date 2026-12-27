import Foundation
import AppKit
import Carbon

/// Global macOS desktop input monitor, Carbon `Option + P` global hotkey,
/// and multi-screen top-left coordinate mapping (1:1 compatible with Windows virtual screen coordinates).
final class GlobalInput {
    private static weak var activeInstance: GlobalInput?

    private var globalMonitor: Any?
    private var localMonitor: Any?
    private var globalKeyMonitor: Any?
    private var localKeyMonitor: Any?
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
    var isMonitoring: Bool { globalMonitor != nil }
    private(set) var hotkeyRegistered: Bool = false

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
        let keyMask: NSEvent.EventTypeMask = .keyDown
        globalKeyMonitor = NSEvent.addGlobalMonitorForEvents(matching: keyMask) { [weak self] _ in
            self?.onKeystroke?()
        }
        localKeyMonitor = NSEvent.addLocalMonitorForEvents(matching: keyMask) { [weak self] event in
            self?.onKeystroke?()
            return event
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
