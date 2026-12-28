import AppKit
import CoreGraphics
import Foundation

/// Position-based Verlet rope physics for a yarn ball trailing behind the pointer.
/// Screen coordinates are top-left (y grows downward). Pure Foundation/CoreGraphics so it is headless-testable.
final class YarnStringPhysics {
    static let nodeCount = 18
    // 2/3 of the original 8.2pt segment -> string is 1/3 shorter (~92.9pt rest length).
    static let segmentLength: CGFloat = 8.2 * 2.0 / 3.0
    static let ballRadius: CGFloat = 13.5
    // Overall playback pace for the rope and ball (0.62x makes every swing/roll/twist calmer and slower).
    static let timeScale: Double = 0.62
    // Gravity in simulation space; combined with timeScale the real-time pendulum period is ~2.2s.
    static let gravity: CGFloat = 1750.0

    private(set) var points: [CGPoint]
    private var previous: [CGPoint]
    private var inverseMass: [CGFloat]
    private var lastAnchor: CGPoint = .zero
    private var initialized = false
    private var lastSimSubstepH: CGFloat = 0.001
    private(set) var ballAngle: CGFloat = 0.2
    private(set) var twistPhase: CGFloat = 0
    private(set) var lastMotion: Double = 0
    var isSwinging: Bool { lastMotion > 0.13 }

    init() {
        let n = Self.nodeCount
        points = (0..<n).map { CGPoint(x: 0, y: CGFloat($0) * Self.segmentLength) }
        previous = points
        inverseMass = (0..<n).map { i in
            if i == 0 { return 0 }
            if i == n - 1 { return 0.22 } // heavier yarn ball on a light string behaves as a pendulum bob
            return 1.0
        }
    }

    var restLength: CGFloat { CGFloat(Self.nodeCount - 1) * Self.segmentLength }

    var ballCenter: CGPoint { points[Self.nodeCount - 1] }

    func anchor(for pointer: CGPoint) -> CGPoint {
        // Attach at the bottom TAIL of the macOS arrow cursor (+8.5pt right, +20pt below the tip),
        // below the tail notch so the yarn hangs out of the arrow's back end rather than its tip.
        CGPoint(x: pointer.x + 8.5, y: pointer.y + 20.0)
    }

    func reset(pointer: CGPoint) {
        let a = anchor(for: pointer)
        for i in 0..<Self.nodeCount {
            // Lay out hanging slightly down-left, like a toy resting behind the cursor.
            let s = CGFloat(i) * Self.segmentLength
            points[i] = CGPoint(x: a.x - 0.28 * s, y: a.y + 0.96 * s)
            previous[i] = points[i]
        }
        lastAnchor = a
        initialized = true
    }

    func step(dt rawDt: Double, pointer: CGPoint, time: Double) {
        guard pointer.x.isFinite && pointer.y.isFinite else { return }
        let newAnchor = anchor(for: pointer)
        if !initialized {
            reset(pointer: pointer)
            return
        }
        let jump = hypot(Double(newAnchor.x - lastAnchor.x), Double(newAnchor.y - lastAnchor.y))
        if jump > 240 {
            // Cursor teleported (hotkey/monitor switch): relayout cleanly without velocity explosion.
            reset(pointer: pointer)
            return
        }
        let safeDt = rawDt.isFinite ? max(0.0002, rawDt) : 0.0002
        let dt = min(safeDt, 0.05) * Self.timeScale

        let subSteps = 6
        let h = CGFloat(dt / Double(subSteps))
        let last = Self.nodeCount - 1
        let rest = Self.segmentLength
        let gravityStep = Self.gravity * h * h
        let startAnchor = lastAnchor

        for s in 0..<subSteps {
            let alpha = CGFloat(s + 1) / CGFloat(subSteps)
            let a = CGPoint(x: startAnchor.x + (newAnchor.x - startAnchor.x) * alpha,
                            y: startAnchor.y + (newAnchor.y - startAnchor.y) * alpha)
            points[0] = a

            // 1. Verlet integration with light air resistance (pendulum decays naturally over seconds,
            // rather than losing almost all velocity in a fraction of a second).
            for i in 1..<Self.nodeCount {
                let damping: CGFloat = i == last ? 0.9988 : 0.9990
                let px = points[i].x
                let py = points[i].y
                var vx = (points[i].x - previous[i].x) * damping
                var vy = (points[i].y - previous[i].y) * damping
                // Clamp per-substep travel for numerical stability during extreme flicks.
                let maxStep: CGFloat = 14.0
                let vlen = sqrt(vx * vx + vy * vy)
                if vlen > maxStep {
                    vx *= maxStep / vlen
                    vy *= maxStep / vlen
                }
                points[i] = CGPoint(x: px + vx, y: py + vy + gravityStep)
                previous[i] = CGPoint(x: px, y: py)
            }

            // 2. Iterative distance constraints (inextensible soft string; gravity shapes the catenary).
            let stiffness: CGFloat = 0.94
            for _ in 0..<8 {
                points[0] = a
                for i in 0..<last {
                    let p1 = points[i]
                    let p2 = points[i + 1]
                    let dx = p2.x - p1.x
                    let dy = p2.y - p1.y
                    let dist = sqrt(dx * dx + dy * dy)
                    guard dist > 1e-5 && dist.isFinite else { continue }
                    let w1 = inverseMass[i]
                    let w2 = inverseMass[i + 1]
                    let wSum = w1 + w2
                    if wSum <= 0 { continue }
                    let corr = (dist - rest) / dist * stiffness / wSum
                    points[i] = CGPoint(x: p1.x + dx * corr * w1, y: p1.y + dy * corr * w1)
                    points[i + 1] = CGPoint(x: p2.x - dx * corr * w2, y: p2.y - dy * corr * w2)
                }
            }

            // 3. Very light smoothing only to avoid sharp zig-zag kinks (keeps yarn flexible, not wiry).
            for i in 1..<last {
                let midX = (points[i - 1].x + points[i + 1].x) * 0.5
                let midY = (points[i - 1].y + points[i + 1].y) * 0.5
                points[i] = CGPoint(x: points[i].x * 0.975 + midX * 0.025, y: points[i].y * 0.975 + midY * 0.025)
            }

            // 4. Hard maximum reach from the anchor (string barely stretches, never rubber-bands).
            for i in 1..<Self.nodeCount {
                let maxD = CGFloat(i) * rest * 1.06
                let dx = points[i].x - a.x
                let dy = points[i].y - a.y
                let d = sqrt(dx * dx + dy * dy)
                if d > maxD && d > 1e-5 {
                    points[i] = CGPoint(x: a.x + dx / d * maxD, y: a.y + dy / d * maxD)
                }
            }
            points[0] = a
        }

        // Yarn twist slides along the strand with rope travel; ball rolls with its horizontal motion.
        let tail = points[last]
        let prevTail = previous[last]
        let moveX = tail.x - prevTail.x
        let moveY = tail.y - prevTail.y
        let travel = hypot(Double(moveX), Double(moveY))
        var maxMove: Double = 0
        for i in 1..<Self.nodeCount {
            let d = hypot(Double(points[i].x - previous[i].x), Double(points[i].y - previous[i].y))
            if d.isFinite && d > maxMove { maxMove = d }
        }
        lastMotion = maxMove
        twistPhase = (twistPhase - CGFloat(travel) * 0.32).truncatingRemainder(dividingBy: 2000)
        ballAngle += max(-0.35, min(0.35, moveX * 0.018)) + (newAnchor.x - startAnchor.x) * 0.0009

        lastSimSubstepH = h
        lastAnchor = newAnchor
    }

    /// Applies a velocity impulse (in simulation pt/s) to the tail of the rope and yarn ball,
    /// modeling a cat batting or pouncing on the ball. Verlet velocity = points - previous.
    func applyStrike(velocityX: CGFloat, velocityY: CGFloat) {
        let last = Self.nodeCount - 1
        let h = lastSimSubstepH
        for k in 0...6 {
            let idx = last - k
            guard idx >= 1 else { break }
            let w: CGFloat = k == 0 ? 1.0 : max(0.12, 1.0 - CGFloat(k) * 0.17)
            previous[idx].x -= velocityX * h * w
            previous[idx].y -= velocityY * h * w
        }
    }

    func boundingBox(padding: CGFloat) -> CGRect {
        var minX = CGFloat.greatestFiniteMagnitude
        var minY = CGFloat.greatestFiniteMagnitude
        var maxX = -CGFloat.greatestFiniteMagnitude
        var maxY = -CGFloat.greatestFiniteMagnitude
        for p in points where p.x.isFinite && p.y.isFinite {
            minX = min(minX, p.x)
            minY = min(minY, p.y)
            maxX = max(maxX, p.x)
            maxY = max(maxY, p.y)
        }
        if !minX.isFinite { return CGRect(x: 0, y: 0, width: 2, height: 2) }
        return CGRect(x: minX - padding, y: minY - padding, width: maxX - minX + padding * 2, height: maxY - minY + padding * 2)
    }
}

/// Draws the twisted yarn string and woven yarn ball in the context's current coordinate space.
enum YarnStringRenderer {
    private static let outline = ARGBColor(argb: 0xff5c2635)
    private static let strand = ARGBColor(argb: 0xfff19ab2)
    private static let strandHi = ARGBColor(argb: 0xffffe0e9)

    static func draw(_ ctx: CGContext, physics: YarnStringPhysics) {
        let pts = physics.points
        guard pts.count >= 2 else { return }
        let curve = CGMutablePath()
        curve.move(to: pts[0])
        for i in 1..<(pts.count - 1) {
            let mid = CGPoint(x: (pts[i].x + pts[i + 1].x) * 0.5, y: (pts[i].y + pts[i + 1].y) * 0.5)
            curve.addQuadCurve(to: mid, control: pts[i])
        }
        curve.addLine(to: pts[pts.count - 1])

        ctx.saveGState()
        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)
        ctx.addPath(curve)
        ctx.setStrokeColor(outline.cgColor)
        ctx.setLineWidth(4.6)
        ctx.strokePath()

        ctx.addPath(curve)
        ctx.setStrokeColor(strand.cgColor)
        ctx.setLineWidth(2.8)
        ctx.strokePath()

        ctx.setLineDash(phase: physics.twistPhase, lengths: [2.3, 4.4])
        ctx.addPath(curve)
        ctx.setStrokeColor(strandHi.cgColor)
        ctx.setLineWidth(1.2)
        ctx.strokePath()
        ctx.setLineDash(phase: 0, lengths: [])
        ctx.restoreGState()

        drawYarnBall(ctx, center: pts[pts.count - 1], radius: YarnStringPhysics.ballRadius, angle: physics.ballAngle)
    }

    static func drawYarnBall(_ ctx: CGContext, center: CGPoint, radius r: CGFloat, angle: CGFloat) {
        ctx.saveGState()
        ctx.translateBy(x: center.x, y: center.y)

        // Spherical pink body with soft directional light (clipped to the ball circle).
        ctx.saveGState()
        ctx.addEllipse(in: CGRect(x: -r, y: -r, width: r * 2, height: r * 2))
        ctx.clip()
        if let grad = CGGradient(
            colorsSpace: PixelBuffer.colorSpace,
            colors: [ARGBColor(argb: 0xffffdce6).cgColor, ARGBColor(argb: 0xfff6a0b6).cgColor, ARGBColor(argb: 0xffdf7896).cgColor] as CFArray,
            locations: [0.0, 0.58, 1.0]
        ) {
            ctx.drawRadialGradient(
                grad,
                startCenter: CGPoint(x: -r * 0.30, y: -r * 0.32),
                startRadius: r * 0.08,
                endCenter: CGPoint(x: r * 0.12, y: r * 0.14),
                endRadius: r * 1.24,
                options: []
            )
        }
        ctx.restoreGState()

        // Woven criss-cross strands clipped to the ball and rotated as it rolls.
        ctx.saveGState()
        ctx.addEllipse(in: CGRect(x: -r + 0.6, y: -r + 0.6, width: r * 2 - 1.2, height: r * 2 - 1.2))
        ctx.clip()
        ctx.rotate(by: angle)
        ctx.setLineCap(.round)
        for k in 0..<9 {
            let a = CGFloat(k) * .pi / 4.5
            let sign: CGFloat = (k % 2 == 0) ? 1.0 : -1.0
            let factor: CGFloat = 0.30 + 0.14 * CGFloat((k * 7) % 3)
            let bow: CGFloat = sign * r * factor
            let dx = cos(a), dy = sin(a)
            let nx = -dy, ny = dx
            let curve = CGMutablePath()
            curve.move(to: CGPoint(x: -dx * r * 1.25, y: -dy * r * 1.25))
            curve.addQuadCurve(
                to: CGPoint(x: dx * r * 1.25, y: dy * r * 1.25),
                control: CGPoint(x: nx * bow, y: ny * bow)
            )
            ctx.addPath(curve)
            ctx.setStrokeColor(ARGBColor(argb: 0xff8b3b53).cgColor)
            ctx.setLineWidth(2.4)
            ctx.strokePath()

            ctx.addPath(curve)
            ctx.setStrokeColor(ARGBColor(argb: 0xffffc4d4).cgColor)
            ctx.setLineWidth(1.3)
            ctx.strokePath()
        }
        ctx.restoreGState()

        // Crisp outline + small glossy highlight.
        ctx.addEllipse(in: CGRect(x: -r, y: -r, width: r * 2, height: r * 2))
        ctx.setStrokeColor(outline.cgColor)
        ctx.setLineWidth(2.1)
        ctx.strokePath()

        ctx.beginPath()
        ctx.addArc(center: CGPoint(x: -r * 0.18, y: -r * 0.18), radius: r * 0.62, startAngle: .pi * 1.08, endAngle: .pi * 1.32, clockwise: false)
        ctx.setStrokeColor(ARGBColor(argb: 0x99ffffff).cgColor)
        ctx.setLineWidth(1.5)
        ctx.strokePath()

        ctx.restoreGState()
    }
}

/// Click-through desktop overlay rendering the trailing yarn string behind the mouse pointer.
final class YarnStringOverlay {
    private let panel: PassiveOverlayPanel
    private let contentLayer: CALayer
    private var surface: PixelBuffer?
    private var bufW = 0
    private var bufH = 0
    private var bufScale: CGFloat = 0
    private var currentHide = false
    private var affinityApplied = false

    init() {
        let p = PassiveOverlayPanel(
            contentRect: NSRect(x: -20000, y: -20000, width: 1, height: 1),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        p.isOpaque = false
        p.backgroundColor = .clear
        p.hasShadow = false
        p.ignoresMouseEvents = true
        p.level = NSWindow.Level(rawValue: NSWindow.Level.screenSaver.rawValue + 1)
        p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        p.sharingType = .readOnly
        p.isReleasedWhenClosed = false
        p.hidesOnDeactivate = false
        p.title = "PawCursor Yarn String"

        let view = NSView(frame: NSRect(x: 0, y: 0, width: 1, height: 1))
        view.wantsLayer = true
        let layer = CALayer()
        layer.isOpaque = false
        layer.contentsGravity = .resize
        view.layer = layer
        p.contentView = view

        self.panel = p
        self.contentLayer = layer
    }

    deinit {
        dispose()
    }

    func hideOverlay() {
        if panel.isVisible {
            panel.orderOut(nil)
        }
    }

    func setCaptureHide(_ hide: Bool) {
        currentHide = hide
        panel.sharingType = hide ? .none : .readOnly
        affinityApplied = true
    }

    func dispose() {
        hideOverlay()
        surface = nil
        panel.contentView = nil
        panel.close()
    }

    private func ensureSurface(widthPt w: Int, heightPt h: Int, scale: CGFloat) -> PixelBuffer {
        if let s = surface, bufW == w, bufH == h, abs(bufScale - scale) < 0.01 {
            return s
        }
        let buf = PixelBuffer(width: max(1, Int(ceil(CGFloat(w) * scale))), height: max(1, Int(ceil(CGFloat(h) * scale))))
        surface = buf
        bufW = w
        bufH = h
        bufScale = scale
        return buf
    }

    func step(physics: YarnStringPhysics, anchorPoint: CGPoint, dt: Double, time: Double, enabled: Bool, hideFromCapture: Bool, advancePhysics: Bool = true) {
        guard enabled else {
            hideOverlay()
            return
        }
        if !affinityApplied || currentHide != hideFromCapture {
            setCaptureHide(hideFromCapture)
        }
        if advancePhysics {
            physics.step(dt: dt, pointer: anchorPoint, time: time)
        }

        let pad: CGFloat = 22
        let box = physics.boundingBox(padding: pad)
        var ox = floor(box.minX)
        var oy = floor(box.minY)
        var w = Int(ceil(box.width))
        var h = Int(ceil(box.height))
        w = max(48, min(420, w))
        h = max(48, min(420, h))
        if Int(ceil(box.width)) > w { ox = floor(physics.ballCenter.x - CGFloat(w) * 0.5) }
        if Int(ceil(box.height)) > h { oy = floor((box.minY + box.maxY) * 0.5 - CGFloat(h) * 0.5) }

        let renderScale = max(1.0, CursorToys.backingScale(forTopLeftPoint: anchorPoint))
        let buf = ensureSurface(widthPt: w, heightPt: h, scale: renderScale)
        buf.clear()
        let ctx = buf.context
        ctx.saveGState()
        ctx.scaleBy(x: renderScale, y: renderScale)
        ctx.translateBy(x: -ox, y: -oy)
        YarnStringRenderer.draw(ctx, physics: physics)
        ctx.restoreGState()

        let appKitRect = CursorToys.topLeftRectToAppKit(CGRect(x: ox, y: oy, width: CGFloat(w), height: CGFloat(h)))
        let cgImg = buf.makeCGImage()

        CATransaction.begin()
        CATransaction.setDisableActions(true)
        panel.setFrame(appKitRect, display: false)
        contentLayer.contentsScale = renderScale
        contentLayer.frame = CGRect(x: 0, y: 0, width: CGFloat(w), height: CGFloat(h))
        contentLayer.contents = cgImg
        CATransaction.commit()

        if !panel.isVisible {
            panel.orderFrontRegardless()
        }
    }
}


/// Pure decision logic for cat-and-yarn-ball play: chase in, pounce at leap range,
/// and bat with alternating left/right paws once within paw reach.
final class YarnPlayController {
    struct Decision {
        var target: CGPoint
        var press: Int
        var triggerPounce: Bool
        var toy: Int
    }

    private(set) var pounceCooldown: Double = 1.4
    private(set) var nextBatIn: Double = 0.5
    private var nextPaw = 1
    private var seed: UInt64 = 0x2545f4914f6cdd1d

    private func rand() -> Double {
        seed = seed &* 6364136223846793005 &+ 1442695040888963407
        return Double((seed >> 11) & ((1 << 53) - 1)) / Double(1 << 53)
    }

    func reset() {
        pounceCooldown = 1.0
        nextBatIn = 0.45
    }

    func step(dt rawDt: Double, catGround: CGPoint, ball: CGPoint, catState: String) -> Decision {
        let dt = rawDt.isFinite ? max(0.001, min(rawDt, 0.1)) : 0.016
        pounceCooldown = max(0, pounceCooldown - dt)
        nextBatIn = max(0, nextBatIn - dt)

        let dx = Double(ball.x - catGround.x)
        let dy = Double(ball.y - catGround.y)
        let dist = hypot(dx, dy)
        let ux = dist > 1e-3 ? dx / dist : 0.0
        let uy = dist > 1e-3 ? dy / dist : -1.0

        // Stand slightly short of the ball so the kitten positions beside/below it to bat rather than on top of it.
        let standOff = min(34.0, dist * 0.32)
        let target = CGPoint(x: ball.x - CGFloat(ux * standOff), y: ball.y - CGFloat(uy * standOff))

        var press = 0
        var doPounce = false
        let busyPounce = catState == "pounce"

        if !busyPounce {
            if dist >= 96 && dist <= 300 && pounceCooldown <= 0 {
                doPounce = true
                pounceCooldown = 2.5 + rand() * 1.5
            } else if dist < 125 && nextBatIn <= 0 {
                press = nextPaw
                nextPaw = (nextPaw == 1) ? 2 : 1
                nextBatIn = 0.58 + rand() * 0.48
            }
        }
        return Decision(target: target, press: press, triggerPounce: doPounce, toy: CursorToys.yarn)
    }
}
