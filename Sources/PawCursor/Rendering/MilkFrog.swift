import Foundation
import CoreGraphics

// Port of tools/animals/MilkFrog.cs + MilkSigil.cs (PawCursor 2.3.0, MIT).
extension Cat {
    func milkFrog() {
        guard let a = animal else { return }
        let round = isLemon || isShorts
        pearRadius = (round ? 20.24 : 19.35) * wide
        pearBelly = hips + body.nose * (round ? 2.14 : 1.8)
        oval(pearBelly, body, pearRadius, 20.76 * squish, pearRadius * 1.012, Self.trunkPart)
        for i in 0...12 {
            let t = Double(i) / 12.0
            let r = Ease.mix(pearRadius, 10.26, Ease.ramp(t, 0.04, 0.938))
            var q = t < 0.53 ? V.mix(pearBelly, chest, t / 0.53) : V.mix(chest, head, (t - 0.53) / 0.47)
            let curve = sin(t * .pi)
            q += body.nose * (curve * 0.33)
            let height = Ease.mix(16.2, 10.34, t)
            oval(q, body, r, height * squish, r * (0.987 + 0.016 * curve), Self.trunkPart)
        }
        let headR = 10.33
        oval(head, face, headR, 10.59, 10.51, Self.trunkPart)
        for n in [-1, 1] {
            let i = n > 0 ? 0 : 1
            milkLeg(i, n)
            milkHand(i, n)
        }
        milkEyes()
        if isShorts { shortsFace() }
        _ = a
    }

    func milkLeg(_ i: Int, _ side: Int) {
        let foot = paws[i + 2]
        let n = body.side * Double(side)
        let root = hips + n * 9.5 - body.up * 11.34
        let bend = V.mix(root, foot, 0.5) + n * 1.01 + body.nose * 1.63
        let wideLeg = isLemon || isShorts ? 8.03 : 7.22
        let ankle = foot + body.up * 2.54
        for j in 0...21 {
            let t = Double(j) / 21.0
            let r = Ease.mix(wideLeg, 3.05, t * t * (1.98 - t))
            round(V.quad(root, bend, ankle, t), r, Self.wFlesh)
        }
        let ax = body.turn(0.372 * Double(side) - 0.15 * p.hipTilt, 0, 0)
        let pad = foot + ax.nose * 3.25 + body.up * 1.06
        oval(pad, ax, 5.34, 2.62, 7.36, Self.wBoot)
        for k in -1...1 {
            let toe = pad + ax.project(Double(k) * 3.23, -0.46, 5.04 - 0.73 * Double(abs(k)))
            oval(toe, ax.turn(Double(k) * 0.145, 0, 0), 1.96, 2.01, 3.16, Self.wBoot)
        }
    }

    func bellyContact(_ point: V, _ fallback: V, _ margin: Double) -> V {
        let radius = V(pearRadius, 20.76 * squish, pearRadius * 1.012)
        let local = body.inverse(point - pearBelly)
        let normal = local.unit(body.inverse(fallback))
        return point + body.transform(Self.fromShell(local, radius, normal, 1 + margin / pearRadius))
    }

    func milkHand(_ i: Int, _ side: Int) {
        let right = body.side * Double(side)
        var palm = bellyContact(paws[i], right, 2.63)
        paws[i] = palm; pawCenters[i] = palm
        let start = chest + right * 11.1 - body.up * 1.37
        let grasp = Ease.ramp((palm - hips).dot(body.nose), 4, 19)
        var elbow = V.mix(start, palm, 0.48) + right * (6.23 + 10.22 * grasp) - body.up * (2.3 + 6.1 * grasp)
        elbow += body.nose * (5.38 * grasp)
        let end = palm + right * (1.4 * grasp) + body.up * 1.9
        for j in 0...22 {
            let t = Double(j) / 22.0
            let r = Ease.mix(5.17, 3.14, t * t) + 0.65 * sin(.pi * t)
            var q = V.quad(start, elbow, end, t)
            if t > 0.28 {
                q = V.mix(q, bellyContact(q, right, r * 0.65), Ease.ramp(t, 0.28, 0.51))
            }
            round(q, r, j < 16 ? Self.wStripe : Self.wGlove)
        }
        let inward = V.mix(body.up * (-1), right * (-1), grasp).unit(right * (-1))
        let along = V.mix(right, body.up * (-1), grasp).unit(right)
        let frame = Axes(along, inward, body.nose)
        oval(palm, frame, 3.82, 4.04, 2.75, Self.wFoot)
        for k in -1...1 {
            let fk = Double(k)
            let origin = palm + along * (fk * 2.18) + inward * 1.26
            var tip = origin + inward * (3.85 - abs(fk) * 0.74) + body.nose * (0.16 + 0.49 * fk) + along * (fk * 0.4)
            tip = bellyContact(tip, right, 1.18)
            line3(origin, tip, 1.17, Self.wFoot)
            round(tip, 1.27, Self.wFoot)
        }
        let thumb = palm - along * 2.96 + body.nose * 1.24
        line3(thumb, bellyContact(thumb + inward * 2.16 - along * 1.32, right, 1.11), 1.12, Self.wFoot)
        paws[i] = palm
    }

    func milkEyes() {
        guard let a = animal else { return }
        let smile = (isShorts ? 0.91 : a.layout == .calm ? 0.48 : 0.058) + 0.38 * p.smile + 0.37 * p.happy
        let opened = Ease.limit(p.open * (1 - 0.94 * p.happy))
        for n in [-1, 1] {
            let fn = Double(n)
            let eye = head + face.project(fn * 5.37, 2.23, 8.87)
            let f = face.turn(fn * 0.375, -0.08, 0)
            if opened < 0.12 {
                line3(eye - f.side * 1.92 + f.nose * 0.77, eye + f.side * 1.92 + f.nose * 0.77, 0.43, Self.wBlack)
                continue
            }
            let r = a.eye * 0.63
            var y = Ease.bound(p.gazeY, -1, 1) * 0.49 * opened
            var x = 0.53 * Ease.bound(p.gazeX, -1, 1) - 0.21 * fn
            if p.dizzy > 0.03 {
                x += 0.56 * sin(beat * 17) * p.dizzy
                y += 0.55 * cos(beat * 17) * p.dizzy
            }
            oval(eye, f, r, r * 1.12 * opened, 1.29, Self.wEye)
            let center0 = eye + f.project(x, y, 1.09)
            oval(center0, f, r * 0.613, r * 0.76 * opened, 0.53, Self.wBlack)
            if opened > 0.63 { round(center0 + f.project(-0.53, 0.9, 0.42), 0.273, Self.wLight) }
        }
        let mouth = Ease.limit(p.mouth)
        if mouth > 0.16 {
            oval(head + face.project(0, -2.96, 10.17), face, 3.27, 0.47 + 1.58 * mouth, 0.51, Self.wSmile)
        } else {
            for k in -6...6 {
                let t = Double(k) / 6.0
                let q = head + face.project(t * 3.83, -2.91 + smile * t * t, 10.2 - 0.62 * t * t)
                round(q, 0.422 - 0.15 * pow(abs(t), 4), Self.wSmile)
            }
        }
    }

    func shortsFace() {
        for n in [-1, 1] {
            let fn = Double(n)
            let q = pearBelly + body.project(fn * 5.32, -10.32, 16.95)
            let basis = body.turn(fn * 0.22, 0.51, 0)
            oval(q, basis, 2.03, 2.11, 1.03, Self.wEye)
            oval(q + basis.nose * 0.86, basis, 1.15, 1.38, 0.48, Self.wBlack)
        }
        for j in -4...4 {
            let t = Double(j) / 4.0
            round(pearBelly + body.project(t * 2.82, -13.68 + 0.78 * t * t, 15.7 + 0.35 * t * t), 0.363, Self.wBlack)
        }
    }

    func pearColour(_ q: V, _ id: Int) -> UInt32 {
        guard let a = animal else { return fur }
        if id == Self.wBoot { return tipPaint }
        if id == Self.wFlesh {
            let thighY = (q - hips).dot(body.up)
            let rise = (q - paws[(q - hips).dot(body.side) > 0 ? 2 : 3]).dot(body.up)
            let thigh = Self.blend(fur, patternPaint, 0.215 * Ease.ramp(thighY, -13, -27))
            return Self.blend(thigh, tipPaint, Ease.ramp(rise, 11, 3.36))
        }
        if id == Self.wGlove {
            let d = min((q - paws[0]).length, (q - paws[1]).length)
            return Self.blend(fur, footPaint, Ease.ramp(d, 8.75, 2))
        }
        let t = body.inverse(q - pearBelly)
        let x = t.x, y = t.y, u = abs(x), z = t.z
        let forward = Ease.ramp(z, 4, 10)
        var c = Self.blend(fur, isShorts ? a.edge : patternPaint, 0.24 * Ease.ramp(y, 8, -19))
        let patch = Self.ellipse(x, y - 3.75, pearRadius * 0.907, isLemon ? 15.7 : 14.9)
        let cream = felt(patch, 0.087) * Ease.ramp(y, -10.86, -8.98) * forward
        c = Self.blend(c, bellyPaint, cream * (isLemon ? 0.82 : 1))
        if isShorts {
            let drop = -5.93 + 0.0053 * x * x
            if y < drop && (y > -20.7 + 0.60 * u || z < 0 && y > -17 + 0.42 * u) {
                c = Self.blend(patternPaint, bellyPaint, Ease.ramp(y, drop - 2.27, drop) * 0.66)
                if y < drop - 1.49 && y > drop - 2.2 { c = Self.blend(c, a.edge, 0.294) }
                return c
            }
        }
        if look.printType == .natural { return c }
        if look.printType == .wingmark {
            return MilkSigil.paint(c, overlayPaint, x / pearRadius, (y - (isShorts ? 0.96 : -1.72)) * (isShorts ? 0.149 : 0.138), cream, samples)
        }
        return c
    }
}

// Belly motif based on the upstream simple reference, rasterized at runtime.
enum MilkSigil {
    static let w = 960, h = 480
    static let coverage: [[UInt8]] = build()

    private enum Seg {
        case m(CGFloat, CGFloat)
        case c(CGFloat, CGFloat, CGFloat, CGFloat, CGFloat, CGFloat)
        case l(CGFloat, CGFloat)
    }

    private static func shape(_ ctx: CGContext, _ segs: [Seg]) {
        let path = CGMutablePath()
        for seg in segs {
            switch seg {
            case .m(let x, let y): path.move(to: CGPoint(x: x, y: y))
            case .c(let x1, let y1, let x2, let y2, let x3, let y3):
                path.addCurve(to: CGPoint(x: x3, y: y3), control1: CGPoint(x: x1, y: y1), control2: CGPoint(x: x2, y: y2))
            case .l(let x, let y): path.addLine(to: CGPoint(x: x, y: y))
            }
        }
        path.closeSubpath()
        ctx.addPath(path)
        ctx.setFillColor(gray: 1, alpha: 1)
        ctx.fillPath()
    }

    static func build() -> [[UInt8]] {
        var data = [[UInt8]](repeating: [], count: 6)
        let gray = CGColorSpaceCreateDeviceGray()
        var bytes = [UInt8](repeating: 0, count: w * h)
        bytes.withUnsafeMutableBytes { buf in
            guard let ctx = CGContext(data: buf.baseAddress, width: w, height: h, bitsPerComponent: 8,
                                      bytesPerRow: w, space: gray, bitmapInfo: CGImageAlphaInfo.none.rawValue) else { return }
            ctx.translateBy(x: 0, y: CGFloat(h))
            ctx.scaleBy(x: 1, y: -1)
            for s in [-1.0, 1.0] {
                ctx.saveGState()
                ctx.translateBy(x: CGFloat(w / 2), y: CGFloat(h / 2))
                ctx.scaleBy(x: CGFloat(s) * 4.7, y: 4.7)
                shape(ctx, [.m(0, -5), .c(8, -18, 20, -6, 10, 3), .c(6, 6, 2, 7, 0, 11)])
                shape(ctx, [.m(0, -18), .c(9, -34, 34, -28, 33, -11), .c(34, 4, 8, 14, 0, 28),
                            .c(2, 13, 27, 2, 26, -10), .c(26, -20, 12, -27, 0, -13)])
                shape(ctx, [.m(15, -5), .c(36, -28, 51, -23, 59, -45), .c(74, -37, 86, -39, 99, -48),
                            .l(82, -28), .l(75, -35), .l(78, -27), .c(60, -35, 43, -21, 34, -17), .c(27, -13, 21, -5, 15, -5)])
                shape(ctx, [.m(24, -21), .c(52, -34, 65, -6, 37, 9), .c(60, -18, 32, -24, 24, -16)])
                shape(ctx, [.m(0, 42), .c(0, 16, 49, 11, 62, -5), .c(60, 4, 47, 11, 34, 15), .c(22, 22, 9, 24, 0, 42)])
                ctx.restoreGState()
            }
            ctx.setFillColor(gray: 1, alpha: 1)
            ctx.fillEllipse(in: CGRect(x: CGFloat(w / 2 - 9), y: CGFloat(h - 36), width: 18, height: 21))
        }
        data[0] = bytes
        for i in 1..<6 {
            let mw = w >> i, mh = h >> i
            let prev = data[i - 1]
            var cur = [UInt8](repeating: 0, count: mw * mh)
            let prevStride = mw * 2
            for j in 0..<mh {
                for x in 0..<mw {
                    let k = j * prevStride + x * 2
                    let sum = Int(prev[k]) + Int(prev[k + 1]) + Int(prev[k + prevStride]) + Int(prev[k + prevStride + 1]) + 2
                    cur[j * mw + x] = UInt8(sum >> 2)
                }
            }
            data[i] = cur
        }
        return data
    }

    static func paint(_ baseColor: UInt32, _ dye: UInt32, _ t: Double, _ y: Double, _ visible: Double, _ scale: Int) -> UInt32 {
        if visible <= 0 || abs(t) > 0.79 || abs(y) > 0.999 { return baseColor }
        let x = asin(t) / 0.936
        let mip = scale <= 1 ? 5 : scale <= 2 ? 4 : 3
        let mw = w >> mip, mh = h >> mip
        let a = (x * 0.5 + 0.5) * Double(mw - 1)
        let b = (0.5 - 0.5 * y) * Double(mh - 1)
        let left = Int(a), row = Int(b)
        let i = row * mw + left
        if left < 0 || row < 0 || left >= mw - 1 || row >= mh - 1 { return baseColor }
        let m = coverage[mip]
        let top = Double(m[i]) + (Double(m[i + 1]) - Double(m[i])) * (a - Double(left))
        let bot = Double(m[i + mw]) + (Double(m[i + mw + 1]) - Double(m[i + mw])) * (a - Double(left))
        let alpha = (top + (bot - top) * (b - Double(row))) / 255.0
        let color = Cat.blend(dye, Cat.rgb(0x250d20), Ease.ramp(abs(x), 0.44, 0.92) * 0.973)
        return Cat.blend(baseColor, color, min(1, alpha * (scale <= 1 ? 1.64 : 1.23)) * visible)
    }
}
