import Foundation
import CoreGraphics

/// Classification of the OS pointer shape. Reads only the system cursor identity;
/// never inspects text, accessibility trees or screen pixels, so it needs no Screen Recording permission.
enum PointerCursorKind: Int, Equatable {
    case normal = 0
    case text = 1
    case precision = 2
    case hidden = 3
    case unavailable = 4
}

enum TextCursorPolicy: Int, Equatable {
    case hide = 0      // Smoothly fade out on text / precision cursors, reappear in place after leaving.
    case clear = 1     // Stay visible but lift away above the text row.
    case follow = 2    // Keep following normally (still obeying KaelCat's never-under-cursor rule).
}

struct PointerGuardDecision: Equatable {
    var alpha: Double = 1.0
    var visible: Bool = true
    var resetOnReveal: Bool = false
    var awayOffset: Double = 0.0
    var allowGestures: Bool = true
    var clickRingAge: Double = -1
    var clickPoint: CGPoint = .zero
}

/// Original pure-Swift anti-distraction state machine for KaelCat.
struct PointerGuard {
    var opacity: Double = 1.0
    var hiddenNow: Bool = false
    var away: Double = 0.0
    var textGrace: Double = 0.0
    var leftHeld: Bool = false
    var dragStartedOnText: Bool = false
    var lastClickAt: Double = -100.0
    var clickPoint: CGPoint = .zero
    private var wasAvoiding: Bool = false

    mutating func reset() {
        self = PointerGuard()
    }

    mutating func step(
        dt: Double,
        time: Double,
        cursor: PointerCursorKind,
        policy: TextCursorPolicy,
        keepClear: Bool,
        dragGuard: Bool,
        clickMark: Bool,
        reduceMotion: Bool,
        leftDown: Bool,
        leftPressedEdge: Bool,
        rightDown: Bool,
        pointer: CGPoint
    ) -> PointerGuardDecision {
        let h = max(0.001, min(0.1, dt.isFinite ? dt : 0.016))
        if leftPressedEdge && !leftHeld {
            dragStartedOnText = (cursor == .text || cursor == .precision)
            if clickMark {
                lastClickAt = time
                clickPoint = pointer
            }
        }
        leftHeld = leftDown
        if !leftDown {
            dragStartedOnText = false
        }

        let pointerText = (cursor == .text || cursor == .precision)
        let protectedSelection = dragGuard && leftHeld && (dragStartedOnText || pointerText)
        let textContext = (pointerText || protectedSelection) && cursor != .hidden
        let avoiding = textContext && policy != .follow && cursor != .unavailable

        if avoiding {
            textGrace = 0.32
        } else {
            textGrace = max(0.0, textGrace - h)
        }

        var targetOpacity: Double = 1.0
        var awayTarget: Double = 0.0
        if cursor == .hidden {
            targetOpacity = 0.0
        } else if (avoiding && policy == .hide) || (textGrace > 0 && policy == .hide && wasAvoiding) {
            targetOpacity = 0.0
        } else if avoiding && policy == .clear {
            awayTarget = keepClear ? 1.0 : 0.55
        }

        let fadeDur = reduceMotion ? 0.0 : 0.12
        if fadeDur <= 0.0 {
            opacity = targetOpacity
        } else if opacity < targetOpacity {
            opacity = min(targetOpacity, opacity + h / fadeDur)
        } else if opacity > targetOpacity {
            opacity = max(targetOpacity, opacity - h / fadeDur)
        }
        away = reduceMotion ? awayTarget : Ease.mix(away, awayTarget, Ease.follow(awayTarget > away ? 12 : 7, h))
        if abs(away - awayTarget) < 0.002 { away = awayTarget }

        var resetOnReveal = false
        if opacity <= 0.005 {
            opacity = 0.0
            hiddenNow = true
        } else if hiddenNow {
            // First frame coming back from fully hidden: land right beside the cursor
            // instead of sprinting across the desktop from an old hidden position.
            hiddenNow = false
            resetOnReveal = true
        }
        wasAvoiding = avoiding || (textGrace > 0 && policy == .hide)

        let clickAge = time - lastClickAt
        let activeClickAge = (clickMark && clickAge >= 0 && clickAge < 0.12) ? clickAge : -1
        let allowGestures = !avoiding && cursor != .hidden && !(dragGuard && protectedSelection) && !rightDown

        return PointerGuardDecision(
            alpha: opacity,
            visible: opacity > 0.01 && cursor != .hidden,
            resetOnReveal: resetOnReveal && cursor != .hidden,
            awayOffset: away,
            allowGestures: allowGestures,
            clickRingAge: activeClickAge,
            clickPoint: clickPoint
        )
    }
}
