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
    /// Proportional yarn ball size factor driven by the current animal's body scale (1.0 = medium cat).
    var ballScale: CGFloat = 1.0
    var effectiveBallRadius: CGFloat { Self.ballRadius * max(0.55, min(1.75, ballScale)) }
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
    private static let outline = ARGBColor(argb: 0xff8c3350)
    private static let strand = ARGBColor(argb: 0xfff283a3)
    private static let strandHi = ARGBColor(argb: 0xffffe3ec)

    static func drawYarnBallForQA(_ ctx: CGContext, physics: YarnStringPhysics, center: CGPoint, radius r: CGFloat) {
        drawYarnBall(ctx, center: center, radius: r, angle: physics.ballAngle)
    }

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

        let lwScale = 0.74 + 0.26 * max(0.55, min(1.75, physics.ballScale))
        ctx.saveGState()
        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)
        ctx.addPath(curve)
        ctx.setStrokeColor(outline.cgColor)
        ctx.setLineWidth(4.4 * lwScale)
        ctx.strokePath()

        ctx.addPath(curve)
        ctx.setStrokeColor(strand.cgColor)
        ctx.setLineWidth(2.7 * lwScale)
        ctx.strokePath()

        ctx.setLineDash(phase: physics.twistPhase, lengths: [2.3, 4.4])
        ctx.addPath(curve)
        ctx.setStrokeColor(strandHi.cgColor)
        ctx.setLineWidth(1.15 * lwScale)
        ctx.strokePath()
        ctx.setLineDash(phase: 0, lengths: [])
        ctx.restoreGState()

        drawYarnBall(ctx, center: pts[pts.count - 1], radius: physics.effectiveBallRadius, angle: physics.ballAngle)
    }

    /// Renders a volumetric 2.5D yarn ball matching the cats' 3D ray-cast look:
    /// per-pixel sphere normals, 6 families of 3D great-circle yarn wraps with cylindrical strand
    /// cross-sections and deep groove AO, wrapped diffuse lighting, satin sheen, warm rim bounce and a
    /// soft contact shadow. Wraps rotate in true 3D with the ball's rolling motion.
    static func drawYarnBall(_ ctx: CGContext, center: CGPoint, radius r: CGFloat, angle: CGFloat) {
        guard r > 1, r.isFinite, center.x.isFinite, center.y.isFinite else { return }
        ctx.saveGState()
        ctx.interpolationQuality = .high

        // Soft contact shadow lifting the ball off the background (2.5D depth cue).
        let shadowRect = CGRect(x: center.x - r * 1.12, y: center.y - r * 0.95 + r * 0.26, width: r * 2.24, height: r * 2.24)
        ctx.saveGState()
        ctx.addEllipse(in: shadowRect)
        ctx.clip()
        if let sg = CGGradient(
            colorsSpace: PixelBuffer.colorSpace,
            colors: [ARGBColor(argb: 0x3d2a0b18).cgColor, ARGBColor(argb: 0x002a0b18).cgColor] as CFArray,
            locations: [0.0, 1.0]
        ) {
            let sc = CGPoint(x: shadowRect.midX, y: shadowRect.midY)
            ctx.drawRadialGradient(sg, startCenter: sc, startRadius: r * 0.18, endCenter: sc, endRadius: r * 1.12, options: [])
        }
        ctx.restoreGState()

        // Precompute 3D orientation matrix M = Ry(angle*0.46) * Rx(0.56) * Rz(angle).
        func rotX(_ a: Double) -> [Double] { let c = cos(a), s = sin(a); return [1,0,0, 0,c,-s, 0,s,c] }
        func rotY(_ a: Double) -> [Double] { let c = cos(a), s = sin(a); return [c,0,s, 0,1,0, -s,0,c] }
        func rotZ(_ a: Double) -> [Double] { let c = cos(a), s = sin(a); return [c,-s,0, s,c,0, 0,0,1] }
        func mul(_ A: [Double], _ B: [Double]) -> [Double] {
            var o = [Double](repeating: 0, count: 9)
            for i in 0..<3 { for j in 0..<3 {
                o[i*3+j] = A[i*3]*B[j] + A[i*3+1]*B[3+j] + A[i*3+2]*B[6+j]
            } }
            return o
        }
        let m = mul(rotY(Double(angle) * 0.46), mul(rotX(0.56), rotZ(Double(angle))))

        // Layered hand-wound yarn ball structure: a continuous base winding covering the sphere plus two
        // localized cross-winding bands (like real passes of yarn wrapped around a wedge). Within each pass
        // strands are long uninterrupted parallel arcs; grooves let the layer underneath peek through.
        struct Pass {
            let ax: Double, ay: Double, az: Double // wrap axis (great circles normal to this)
            let bx: Double, by: Double, bz: Double // band selector direction (pass covers |q.b| < halfAngleSin)
            let bandCos: Double // sin of band half-width
            let bandSoft: Double // transition softness
            let freq: Double, phase: Double
            let r: Double, g: Double, b: Double
        }
        func unit3(_ x: Double, _ y: Double, _ z: Double) -> (Double, Double, Double) {
            let n = sqrt(x*x + y*y + z*z)
            return (x/n, y/n, z/n)
        }
        let a0 = unit3(0.78, 0.58, 0.20)
        let a1 = unit3(-0.42, 0.86, 0.30)
        let b1 = unit3(0.88, -0.40, 0.22)
        let a2 = unit3(0.30, -0.35, 0.88)
        let b2 = unit3(-0.35, 0.86, -0.36)
        let passes: [Pass] = [
            Pass(ax: a0.0, ay: a0.1, az: a0.2, bx: 0, by: 0, bz: 1, bandCos: 2.0, bandSoft: 1, freq: 15.0, phase: 0.18, r: 247, g: 136, b: 168),
            Pass(ax: a1.0, ay: a1.1, az: a1.2, bx: b1.0, by: b1.1, bz: b1.2, bandCos: 0.46, bandSoft: 0.08, freq: 14.0, phase: 0.42, r: 242, g: 126, b: 159),
            Pass(ax: a2.0, ay: a2.1, az: a2.2, bx: b2.0, by: b2.1, bz: b2.2, bandCos: 0.27, bandSoft: 0.06, freq: 16.0, phase: 0.65, r: 250, g: 142, b: 173)
        ]
        let invTwoPi = 1.0 / (2.0 * Double.pi)

        // View-space key light from upper-left-front, matching Surface/Fur shading.
        let lx = -0.4243, ly = -0.5866, lz = 0.6907
        let hl = 1.0 / sqrt(lx*lx + ly*ly + (lz + 1.0)*(lz + 1.0))
        let hx = lx * hl, hy = ly * hl, hz = (lz + 1.0) * hl

        let ss = 2.0
        let side = Int(ceil(2.0 * r * ss)) + 6
        let buf = PixelBuffer(width: side, height: side)
        let ptr = buf.pixels
        let cx = Double(side) * 0.5, cy = Double(side) * 0.5
        let R = Double(r * ss)
        let invR = 1.0 / R
        let outlineR = 136.0, outlineG = 58.0, outlineB = 88.0
        let shR = 152.0, shG = 42.0, shB = 76.0
        let grR = 92.0, grG = 22.0, grB = 46.0
        let halfW = 0.71

        for py in 0..<side {
            let dy = Double(py) + 0.5 - cy
            for px in 0..<side {
                let dx = Double(px) + 0.5 - cx
                let dist = sqrt(dx*dx + dy*dy)
                let outAlpha = max(0.0, min(1.0, (R + 1.2*ss - dist) * 0.75))
                if outAlpha <= 0 { continue }
                let bodyAlpha = max(0.0, min(1.0, R - dist + 0.5))
                let rowIdx = py * side + px

                if bodyAlpha <= 0 {
                    let a = outAlpha * 0.85
                    ptr[rowIdx] = (UInt32(a * 255) << 24) | (UInt32(outlineR * a) << 16) | (UInt32(outlineG * a) << 8) | UInt32(outlineB * a)
                    continue
                }

                let nx0 = dx * invR, ny0 = dy * invR
                let rr2 = min(0.99999, nx0*nx0 + ny0*ny0)
                let nz0 = sqrt(1.0 - rr2)
                let qx = m[0]*nx0 + m[3]*ny0 + m[6]*nz0
                let qy = m[1]*nx0 + m[4]*ny0 + m[7]*nz0
                let qz = m[2]*nx0 + m[5]*ny0 + m[8]*nz0
                let baseNdl = max(0.0, nx0*lx + ny0*ly + nz0*lz)

                var outCr = 0.0, outCg = 0.0, outCb = 0.0
                var haveColor = false

                for pi in 0..<passes.count {
                    let ps = passes[pi]
                    var mask = 1.0
                    if pi > 0 {
                        let bp = abs(qx*ps.bx + qy*ps.by + qz*ps.bz)
                        mask = max(0.0, min(1.0, (ps.bandCos - bp) / ps.bandSoft))
                        mask = mask * mask * (3.0 - 2.0 * mask) // smoothstep
                        if mask <= 0.001 { continue }
                    }

                    let proj = max(-1.0, min(1.0, qx*ps.ax + qy*ps.ay + qz*ps.az))
                    let th = acos(proj)
                    let phasePos = th * ps.freq * invTwoPi + ps.phase
                    let frac = phasePos - floor(phasePos)
                    let u = (frac - 0.5) * 2.0
                    let au = abs(u)
                    // Anti-aliased strand coverage: 1 on yarn strand body, 0 in deep groove between strands.
                    let cov = max(0.0, min(1.0, (halfW - au) * 9.0))
                    let un = min(1.0, au / halfW)
                    let crown = sqrt(max(0.0, 1.0 - un*un))

                    var strandR = grR * (0.45 + 0.55*baseNdl)
                    var strandG = grG * (0.45 + 0.55*baseNdl)
                    var strandB = grB * (0.45 + 0.55*baseNdl)

                    if cov > 0.001 {
                        // Strand tangent in local 3D, normal perturbed across cylindrical cross-section.
                        let ttx = ps.ay*qz - ps.az*qy
                        let tty = ps.az*qx - ps.ax*qz
                        let ttz = ps.ax*qy - ps.ay*qx
                        let tl = max(1e-6, sqrt(ttx*ttx + tty*tty + ttz*ttz))
                        let slope = (u / halfW) * 0.95
                        let vx = qx + (ttx/tl)*slope
                        let vy = qy + (tty/tl)*slope
                        let vz = qz + (ttz/tl)*slope
                        let vl = max(1e-6, sqrt(vx*vx + vy*vy + vz*vz))
                        let bnx = vx/vl, bny = vy/vl, bnz = vz/vl
                        // Rotate perturbed normal back to view space via M.
                        let vnx = m[0]*bnx + m[1]*bny + m[2]*bnz
                        let vny = m[3]*bnx + m[4]*bny + m[5]*bnz
                        let vnz = m[6]*bnx + m[7]*bny + m[8]*bnz
                        let ndl = max(0.0, vnx*lx + vny*ly + vnz*lz)
                        let wrapDiff = pow(max(0.0, (ndl + 0.22) / 1.22), 1.35)
                        let ao = 0.58 + 0.42 * crown
                        let litT = wrapDiff * ao
                        var sr = shR + (ps.r - shR) * litT
                        var sg = shG + (ps.g - shG) * litT
                        var sb = shB + (ps.b - shB) * litT
                        // Soft woolly sheen + warm rim bounce.
                        let ndh = max(0.0, vnx*hx + vny*hy + vnz*hz)
                        let spec = pow(ndh, 20.0) * 0.20 * crown
                        let rim = pow(1.0 - max(0.0, nz0), 2.5) * 0.12
                        sr += (255.0 - sr)*spec + 22.0*rim
                        sg += (238.0 - sg)*spec + 6.0*rim
                        sb += (246.0 - sb)*spec + 15.0*rim
                        strandR = sr; strandG = sg; strandB = sb
                    }

                    // Layer compositing: top pass covers bottom pass only on its strand bodies (cov),
                    // so dark grooves reveal the underlying yarn pass below, weighted by band mask.
                    let eff = haveColor ? (mask * cov) : 1.0
                    let gr = grR * (0.45 + 0.55*baseNdl)
                    let gg = grG * (0.45 + 0.55*baseNdl)
                    let gb = grB * (0.45 + 0.55*baseNdl)
                    if !haveColor {
                        // Bottom-most pass has a dark crevice floor beneath its strands.
                        outCr = gr * (1.0 - cov) + strandR * cov
                        outCg = gg * (1.0 - cov) + strandG * cov
                        outCb = gb * (1.0 - cov) + strandB * cov
                        haveColor = true
                    } else {
                        outCr = outCr * (1.0 - eff) + strandR * eff
                        outCg = outCg * (1.0 - eff) + strandG * eff
                        outCb = outCb * (1.0 - eff) + strandB * eff
                    }
                }

                // Subtle global spherical terminator + fiber grain so volume and wool texture unify.
                let sphereShade = 0.86 + 0.14 * baseNdl
                let h = sin(Double(px)*12.9898 + Double(py)*78.233) * 43758.5453
                let grain = (h - floor(h) - 0.5) * 3.5
                outCr = outCr * sphereShade + grain
                outCg = outCg * sphereShade + grain * 0.8
                outCb = outCb * sphereShade + grain

                let br = max(0, min(255, outCr)) / 255.0, bg = max(0, min(255, outCg)) / 255.0, bb = max(0, min(255, outCb)) / 255.0
                let aO = outAlpha * 0.85 * (1.0 - bodyAlpha)
                let pr = Int((br * bodyAlpha + outlineR/255.0 * aO) * 255.0)
                let pg = Int((bg * bodyAlpha + outlineG/255.0 * aO) * 255.0)
                let pb = Int((bb * bodyAlpha + outlineB/255.0 * aO) * 255.0)
                let pa = Int(min(1.0, bodyAlpha + aO) * 255.0)
                ptr[rowIdx] = (UInt32(pa) << 24) | (UInt32(min(pa, pr)) << 16) | (UInt32(min(pa, pg)) << 8) | UInt32(min(pa, pb))
            }
        }

        if let img = buf.makeCGImage() {
            let drawSide = CGFloat(side) / ss
            ctx.draw(img, in: CGRect(x: center.x - drawSide * 0.5, y: center.y - drawSide * 0.5, width: drawSide, height: drawSide))
        }

        // A few soft stray yarn fuzz fibers around silhouette for organic softness.
        ctx.setLineCap(.round)
        ctx.setStrokeColor(ARGBColor(argb: 0x88f7b2c6).cgColor)
        ctx.setLineWidth(0.9)
        for k in 0..<7 {
            let a = CGFloat(k) * 0.897 + CGFloat(angle) * 0.35 + 0.4
            let r0 = r * 0.97, r1 = r * (1.12 + 0.06 * CGFloat(k % 3))
            ctx.beginPath()
            ctx.move(to: CGPoint(x: center.x + cos(a) * r0, y: center.y + sin(a) * r0))
            ctx.addQuadCurve(
                to: CGPoint(x: center.x + cos(a + 0.06) * r1, y: center.y + sin(a + 0.06) * r1),
                control: CGPoint(x: center.x + cos(a + 0.03) * (r1 + 1.4), y: center.y + sin(a + 0.03) * (r1 + 1.4))
            )
            ctx.strokePath()
        }
        ctx.restoreGState()
    }
}

/// Click-through desktop overlay rendering the trailing yarn string behind the mouse pointer.
final class YarnStringOverlay {
    private let panel: PassiveOverlayPanel
    private let contentLayer: CALayer
    private var surfaces: [PixelBuffer?] = [nil, nil]
    private var surfaceIdx = 0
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
        p.title = "KaelCat Yarn String"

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
        lastFrame = .null
        lastAnchor = CGPoint(x: -99999, y: -99999)
        lastBall = CGPoint(x: -99999, y: -99999)
        if panel.isVisible {
            panel.orderOut(nil)
        }
    }

    private var lastFrame: CGRect = .null
    private var lastAnchor: CGPoint = CGPoint(x: -99999, y: -99999)
    private var lastBall: CGPoint = CGPoint(x: -99999, y: -99999)
    private var lastBallScale: CGFloat = 0
    private var lastLayerSize: CGSize = .zero
    private var lastRenderScale: CGFloat = 0

    func setCaptureHide(_ hide: Bool) {
        currentHide = hide
        panel.sharingType = hide ? .none : .readOnly
        affinityApplied = true
    }

    func dispose() {
        hideOverlay()
        surfaces = [nil, nil]
        panel.contentView = nil
        panel.close()
    }

    private func ensureSurface(widthPt w: Int, heightPt h: Int, scale: CGFloat) -> PixelBuffer {
        let pw = max(4, ((Int(ceil(CGFloat(w) * scale)) + 3) / 4) * 4)
        let ph = max(1, Int(ceil(CGFloat(h) * scale)))
        if surfaces[0] == nil || surfaces[1] == nil || bufW != pw || bufH != ph || abs(bufScale - scale) >= 0.01 {
            surfaces[0] = PixelBuffer(ioSurfaceWidth: pw, height: ph)
            surfaces[1] = PixelBuffer(ioSurfaceWidth: pw, height: ph)
            bufW = pw
            bufH = ph
            bufScale = scale
            surfaceIdx = 0
        } else {
            surfaceIdx ^= 1
        }
        return surfaces[surfaceIdx]!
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

        // Skip redundant GPU uploads when the hanging yarn ball is completely at rest!
        let anchorDelta = abs(anchorPoint.x - lastAnchor.x) + abs(anchorPoint.y - lastAnchor.y)
        let ballDelta = abs(physics.ballCenter.x - lastBall.x) + abs(physics.ballCenter.y - lastBall.y)
        if panel.isVisible && !physics.isSwinging && anchorDelta < 0.25 && ballDelta < 0.25 && abs(physics.ballScale - lastBallScale) < 0.005 {
            return
        }
        lastAnchor = anchorPoint
        lastBall = physics.ballCenter
        lastBallScale = physics.ballScale

        let pad: CGFloat = max(24, physics.effectiveBallRadius + 10)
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
        buf.lockForWrite()
        buf.clear()
        let ctx = buf.context
        ctx.saveGState()
        ctx.scaleBy(x: renderScale, y: renderScale)
        ctx.translateBy(x: -ox, y: -oy)
        YarnStringRenderer.draw(ctx, physics: physics)
        ctx.restoreGState()
        buf.unlockAfterWrite()

        let appKitRect = CursorToys.topLeftRectToAppKit(CGRect(x: ox, y: oy, width: CGFloat(w), height: CGFloat(h)))
        let layerContents: Any? = buf.ioSurface ?? buf.makeCGImage()
        let layerSize = CGSize(width: CGFloat(w), height: CGFloat(h))

        CATransaction.begin()
        CATransaction.setDisableActions(true)
        if lastFrame.isNull ||
           abs(appKitRect.origin.x - lastFrame.origin.x) >= 0.25 ||
           abs(appKitRect.origin.y - lastFrame.origin.y) >= 0.25 ||
           abs(appKitRect.size.width - lastFrame.size.width) >= 0.25 ||
           abs(appKitRect.size.height - lastFrame.size.height) >= 0.25 {
            panel.setFrame(appKitRect, display: false)
            lastFrame = appKitRect
        }
        if abs(renderScale - lastRenderScale) >= 0.01 {
            contentLayer.contentsScale = renderScale
            lastRenderScale = renderScale
        }
        if abs(layerSize.width - lastLayerSize.width) >= 0.25 || abs(layerSize.height - lastLayerSize.height) >= 0.25 {
            contentLayer.frame = CGRect(origin: .zero, size: layerSize)
            lastLayerSize = layerSize
        }
        contentLayer.contents = layerContents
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
        var engaged: Bool
    }

    static let restMinutesChoices: [Double] = [1, 3, 5, 10]

    private(set) var engaged = false
    private(set) var phaseTimer: Double = 3.0 // quiet settle time after launch before first random play bout
    /// Play cadence preset: 0 quiet, 1 balanced (default 2.8-5.8s play / 2-5min rest), 2 lively, 3 custom rest minutes.
    var pace: Int = 1
    var customRestMinutes: Double = 3.0

    var playDurationRange: (lower: Double, upper: Double) {
        switch pace {
        case 0: return (2.0, 4.0)
        case 2: return (4.0, 7.0)
        case 3: return (2.5, 5.5)
        default: return (2.8, 5.8)
        }
    }

    var restDurationRange: (lower: Double, upper: Double) {
        switch pace {
        case 0: return (300, 600) // 5-10 min
        case 2: return (30, 90)   // 30-90s
        case 3:
            let sec = max(15, min(3600, customRestMinutes * 60))
            return (sec * 0.85, sec * 1.15)
        default: return (120, 300) // 2-5 min
        }
    }

    /// Applies a new cadence immediately without waiting out a previously long rest timer.
    func onPaceChanged() {
        guard !engaged else { return }
        let cap = min(25.0, restDurationRange.lower * 0.5)
        phaseTimer = max(2.0, min(phaseTimer, cap * (0.4 + 0.6 * rand())))
    }
    private(set) var pounceCooldown: Double = 0.4
    private(set) var nextBatIn: Double = 0.4
    private var nextPaw = 1
    private var seed: UInt64 = 0x2545f4914f6cdd1d

    private func rand() -> Double {
        seed = seed &* 6364136223846793005 &+ 1442695040888963407
        return Double((seed >> 11) & ((1 << 53) - 1)) / Double(1 << 53)
    }

    func reset() {
        engaged = false
        phaseTimer = 2.5 + rand() * 2.5
        pounceCooldown = 0.2
        nextBatIn = 0.35
    }

    /// Advances the intermittent play state machine: random play bouts separated by
    /// random rest intervals according to `pace` during which the kitten ignores the yarn ball.
    func step(dt rawDt: Double, catGround: CGPoint, ball: CGPoint, catState: String) -> Decision {
        let dt = rawDt.isFinite ? max(0.001, min(rawDt, 0.1)) : 0.016
        phaseTimer -= dt
        if engaged && phaseTimer <= 0 {
            engaged = false
            let rr = restDurationRange
            phaseTimer = rr.lower + rand() * (rr.upper - rr.lower)
        } else if !engaged && phaseTimer <= 0 {
            engaged = true
            let pr = playDurationRange
            phaseTimer = pr.lower + rand() * (pr.upper - pr.lower)
            pounceCooldown = 0.0
            nextBatIn = 0.12
        }

        if !engaged {
            return Decision(target: ball, press: 0, triggerPounce: false, toy: CursorToys.yarn, engaged: false)
        }

        pounceCooldown = max(0, pounceCooldown - dt)
        nextBatIn = max(0, nextBatIn - dt)

        let dx = Double(ball.x - catGround.x)
        let dy = Double(ball.y - catGround.y)
        let dist = hypot(dx, dy)
        let ux = dist > 1e-3 ? dx / dist : 0.0
        let uy = dist > 1e-3 ? dy / dist : -1.0

        let standOff = min(34.0, dist * 0.32)
        let target = CGPoint(x: ball.x - CGFloat(ux * standOff), y: ball.y - CGFloat(uy * standOff))

        var press = 0
        var doPounce = false
        let busyPounce = catState == "pounce"
        if !busyPounce {
            if dist >= 96 && dist <= 300 && pounceCooldown <= 0 {
                doPounce = true
                pounceCooldown = 2.2 + rand() * 1.4
            } else if dist < 125 && nextBatIn <= 0 {
                press = nextPaw
                nextPaw = (nextPaw == 1) ? 2 : 1
                nextBatIn = 0.58 + rand() * 0.48
            }
        }
        return Decision(target: target, press: press, triggerPounce: doPounce, toy: CursorToys.yarn, engaged: true)
    }
}
