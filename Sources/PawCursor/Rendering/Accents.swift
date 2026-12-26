import Foundation
import CoreGraphics

// CoreGraphics drawing of soft ground shadow, comic slap impact lines, speech bubble ("MEOW!"),
// snooze Z's, purr hearts & vibration arcs, dizzy stars, loading spinner, and trailing yarn thread.
extension Cat {
    func shadow(_ g: CGContext) {
        // Soft contact at each foot and a diffuse, height-dependent cast shadow.
        let a = hips, b = chest
        let l = a.dot(Axes.camera.up), r = b.dot(Axes.camera.up)
        let x1 = CGFloat(a.x + l * 0.23)
        let y1 = CGFloat(Axes.below * (a.dot(Axes.camera.nose) + l * 0.08))
        let x2 = CGFloat(b.x + r * 0.23)
        let y2 = CGFloat(Axes.below * (b.dot(Axes.camera.nose) + r * 0.08))
        let alt = max(0.0, min(l, r) - 22.0)
        let shrink = 1.0 / (1.0 + alt * 0.012)
        let shadeA = max(2, Int((4.0 * shrink).rounded(.toNearestOrEven)))

        g.saveGState()
        g.setFillColor(ARGBColor(a: shadeA, r: 45, g: 32, b: 31).cgColor)

        let bx0 = min(x1, x2), by0 = min(y1, y2)
        let bdx = abs(x1 - x2), bdy = abs(y1 - y2)

        var fx = [CGFloat](repeating: 0, count: 4)
        var fy = [CGFloat](repeating: 0, count: 4)
        var fvis = [Bool](repeating: false, count: 4)
        for k in 0..<4 {
            let foot = paws[k]
            if foot.dot(Axes.camera.up) <= 14.0 {
                fvis[k] = true
                fx[k] = CGFloat(foot.x)
                fy[k] = CGFloat(Axes.below * foot.dot(Axes.camera.nose))
            }
        }
        let hasYarn = yarnRadius > 2.0
        let yx = CGFloat(yarnPos.x)
        let yy: CGFloat = hasYarn ? CGFloat(Axes.below * yarnPos.dot(Axes.camera.nose)) : 0

        for i in 0..<5 {
            let fi = Double(i)
            let width = CGFloat((13.0 + fi * 1.5) * shrink)
            g.fillEllipse(in: CGRect(x: bx0 - width, y: by0 - width * 0.35, width: bdx + width * 2.0, height: bdy + width * 0.7))

            let size = CGFloat(5.0 + fi * 0.9)
            let sy = size * 0.4
            let s2 = 2.0 * size
            let sy2 = 0.8 * size
            for k in 0..<4 where fvis[k] {
                g.fillEllipse(in: CGRect(x: fx[k] - size, y: fy[k] - sy, width: s2, height: sy2))
            }
            if hasYarn {
                let ys = CGFloat(yarnRadius * 0.92 + fi * 1.1)
                g.fillEllipse(in: CGRect(x: yx - ys, y: yy - ys * 0.38, width: 2.0 * ys, height: 0.76 * ys))
            }
        }
        g.restoreGState()
    }

    private static func fadeColor(_ c: ARGBColor, _ alpha: Double) -> ARGBColor {
        let a = Int((Ease.limit(alpha) * Double(c.a)).rounded(.toNearestOrEven))
        return ARGBColor(a: a, r: Int(c.r), g: Int(c.g), b: Int(c.b))
    }

    func drawSlap(_ g: CGContext, _ foot: V, _ power: Double, _ both: Bool) {
        if power <= 0.02 { return }
        // Place the comic impact dashes along the ground arc in front of the
        // landing paw, keeping the exact cursor hotspot unobstructed.
        let gx = CGFloat(foot.x + body.nose.x * 4.5)
        let gy = CGFloat(Axes.below * (foot.dot(Axes.camera.nose) + 4.5))
        let spread = 1.0 - power
        let baseAngle = atan2(body.nose.y * 0.45 + 0.2, body.nose.x)
        let alpha = Int((235.0 * Ease.limit(power * 1.25)).rounded(.toNearestOrEven))
        let ink = coat == Self.siamese
            ? ARGBColor(a: alpha, r: 78, g: 52, b: 55)
            : ARGBColor(a: alpha, r: 32, g: 26, b: 30)

        g.saveGState()
        g.setStrokeColor(ink.cgColor)
        g.setLineWidth(2.05)
        g.setLineCap(.round)

        let count = both ? 6 : 5
        let span = both ? 2.65 : 2.35
        for k in 0..<count {
            let u = Double(k) / Double(count - 1) - 0.5
            let ang = baseAngle + u * span
            let r0 = (both ? 10.5 : 7.5) + spread * 5.5 + (k % 2 == 0 ? 1.1 : 0.0)
            let r1 = r0 + (both ? 5.6 : 4.8) + 1.8 * power
            let x0 = gx + CGFloat(cos(ang) * r0)
            let y0 = gy + CGFloat(sin(ang) * r0 * 0.52)
            let x1 = gx + CGFloat(cos(ang) * r1)
            let y1 = gy + CGFloat(sin(ang) * r1 * 0.52)
            g.move(to: CGPoint(x: x0, y: y0))
            g.addLine(to: CGPoint(x: x1, y: y1))
        }
        g.strokePath()

        if power > 0.35 {
            let a = Ease.ramp(power, 0.35, 0.85)
            g.setFillColor(ARGBColor(a: Int(165.0 * a), r: 255, g: 214, b: 112).cgColor)
            let sx = gx + CGFloat(cos(baseAngle - 1.2) * (14.0 + spread * 6.0))
            let sy = gy + CGFloat(sin(baseAngle - 1.2) * (7.5 + spread * 3.0))
            g.fillEllipse(in: CGRect(x: sx - 2.1, y: sy - 2.1, width: 4.2, height: 4.2))
        }
        g.restoreGState()
    }

    func drawMeow(_ g: CGContext, _ alpha: Double) {
        if alpha <= 0.02 { return }
        let pop = 0.74 + 0.26 * Ease.smooth(alpha) + 0.095 * Ease.pulse(p.phase, 0.204, 0.079)
        let bx = CGFloat(Ease.bound(head.x + body.nose.x * 17.0, -60.0, 60.0))
        let by = CGFloat(Ease.bound(head.y - 62.0, -124.0, -52.0)) + CGFloat(sin(p.phase * Double.pi * 2.0) * 1.5)
        let a = Int((250.0 * Ease.limit(alpha)).rounded(.toNearestOrEven))
        let strokeA = Int((240.0 * Ease.limit(alpha)).rounded(.toNearestOrEven))

        g.saveGState()
        g.translateBy(x: bx, y: by)
        g.rotate(by: CGFloat((-3.2 + sin(p.phase * 8.0) * 2.75) * Double.pi / 180.0))
        g.scaleBy(x: CGFloat(pop), y: CGFloat(pop))

        let fillCol = ARGBColor(a: a, r: 255, g: 253, b: 250).cgColor
        let edgeCol = ARGBColor(a: strokeA, r: 34, g: 28, b: 34).cgColor
        g.setFillColor(fillCol)
        g.setStrokeColor(edgeCol)
        g.setLineWidth(2.15)

        // Trailing thought dots pointing toward the cat's head.
        let tx = CGFloat(Ease.bound((head.x - Double(bx)) * 0.55, -18.0, 18.0))
        let dot1 = CGRect(x: tx * 0.60 - 3.5, y: 15.5, width: 7.0, height: 5.6)
        g.fillEllipse(in: dot1)
        g.strokeEllipse(in: dot1)
        let dot2 = CGRect(x: tx * 0.88 - 2.2, y: 23.2, width: 4.4, height: 3.8)
        g.fillEllipse(in: dot2)
        g.strokeEllipse(in: dot2)

        // Rounded, slightly asymmetric balloon and hand-lettered call.
        let balloon = CGMutablePath()
        balloon.move(to: CGPoint(x: -36, y: 0))
        balloon.addCurve(to: CGPoint(x: 0, y: -14), control1: CGPoint(x: -35, y: -12), control2: CGPoint(x: -19, y: -14))
        balloon.addCurve(to: CGPoint(x: 36, y: 1), control1: CGPoint(x: 23, y: -14), control2: CGPoint(x: 36, y: -10))
        balloon.addCurve(to: CGPoint(x: 0, y: 13), control1: CGPoint(x: 36, y: 11), control2: CGPoint(x: 22, y: 14))
        balloon.addCurve(to: CGPoint(x: -36, y: 0), control1: CGPoint(x: -25, y: 13), control2: CGPoint(x: -37, y: 10))
        balloon.closeSubpath()
        g.addPath(balloon)
        g.drawPath(using: .fillStroke)

        g.setLineCap(.round)
        g.setLineJoin(.round)
        g.setLineWidth(2.55)

        // M
        g.addLines(between: [
            CGPoint(x: -28, y: 5), CGPoint(x: -26, y: -5), CGPoint(x: -22, y: 2),
            CGPoint(x: -18, y: -5), CGPoint(x: -17, y: 5)
        ])
        // E
        g.addLines(between: [
            CGPoint(x: -7, y: -6), CGPoint(x: -13, y: -6), CGPoint(x: -14, y: 4), CGPoint(x: -7, y: 4)
        ])
        g.move(to: CGPoint(x: -13, y: -1))
        g.addLine(to: CGPoint(x: -9, y: -1))
        // W
        g.addLines(between: [
            CGPoint(x: 8, y: -5), CGPoint(x: 10, y: 5), CGPoint(x: 15, y: -2),
            CGPoint(x: 17, y: 5), CGPoint(x: 22, y: -5)
        ])
        // !
        g.move(to: CGPoint(x: 27.5, y: -5.5))
        g.addLine(to: CGPoint(x: 26, y: 1))
        g.move(to: CGPoint(x: 25.2, y: 5))
        g.addLine(to: CGPoint(x: 25.7, y: 5))
        g.strokePath()

        // O
        g.strokeEllipse(in: CGRect(x: -4.2, y: -6.4, width: 9.2, height: 11.3))

        g.restoreGState()
    }

    func drawSnooze(_ g: CGContext, _ alpha: Double) {
        if alpha <= 0.02 { return }
        let ox = CGFloat(head.x + 20.0)
        let oy = CGFloat(head.y - 22.0)

        g.saveGState()
        g.setLineCap(.round)
        g.setLineJoin(.round)

        for k in 0..<3 {
            let u = Ease.fraction(beat * 0.32 + Double(k) / 3.0)
            let fade = Ease.window(u, 0.0, 0.18, 0.75, 1.0) * alpha
            if fade <= 0.02 { continue }
            let x = ox + CGFloat(u * 15.0 + sin(u * Double.pi * 2.0) * 1.8)
            let y = oy - CGFloat(u * 36.0)
            let sz = CGFloat(5.6 + u * 5.5)
            let a = Int((195.0 * fade).rounded(.toNearestOrEven))
            g.setStrokeColor(ARGBColor(a: a, r: 56, g: 51, b: 63).cgColor)
            g.setLineWidth(sz * 0.19)
            let slope = sz * CGFloat(0.15 * sin(9.0 * u))
            g.addLines(between: [
                CGPoint(x: x, y: y),
                CGPoint(x: x + sz * 0.83, y: y + slope),
                CGPoint(x: x - sz * 0.06, y: y + sz),
                CGPoint(x: x + sz * 0.83, y: y + sz + slope)
            ])
            g.strokePath()
        }
        g.restoreGState()
    }

    static func drawHeart(_ g: CGContext, _ x: CGFloat, _ y: CGFloat, _ size: CGFloat, _ fill: ARGBColor, _ stroke: ARGBColor) {
        g.saveGState()
        g.translateBy(x: x, y: y)
        let s = size
        let path = CGMutablePath()
        path.move(to: CGPoint(x: 0, y: s * 0.9))
        path.addCurve(to: CGPoint(x: 0, y: -s * 0.25), control1: CGPoint(x: -s * 1.2, y: s * 0.1), control2: CGPoint(x: -s * 1.15, y: -s * 0.85))
        path.addCurve(to: CGPoint(x: 0, y: s * 0.9), control1: CGPoint(x: s * 1.15, y: -s * 0.85), control2: CGPoint(x: s * 1.2, y: s * 0.1))
        path.closeSubpath()

        g.setFillColor(fill.cgColor)
        g.addPath(path)
        g.fillPath()

        if stroke.a > 0 {
            g.setStrokeColor(stroke.cgColor)
            g.setLineWidth(1.1)
            g.addPath(path)
            g.strokePath()
        }
        g.restoreGState()
    }

    func drawHearts(_ g: CGContext, _ alpha: Double) {
        if alpha <= 0.02 { return }
        let cx = CGFloat(head.x)
        let cy = CGFloat(head.y) - 22.0
        let gold = ARGBColor(a: 245, r: 232, g: 191, b: 72)
        let pink = ARGBColor(a: 245, r: 255, g: 142, b: 162)

        for k in 0..<3 {
            let u = Ease.fraction(p.phase * 0.55 + Double(k) * 0.333)
            let fade = Ease.window(u, 0.0, 0.16, 0.74, 1.0) * alpha
            if fade <= 0.02 { continue }
            let side: CGFloat = (k == 0) ? -19.0 : ((k == 1) ? 21.0 : 14.0)
            let hx = cx + side + CGFloat(sin(u * Double.pi * 2.0 + Double(k)) * 3.5)
            let hy = cy - CGFloat(u * 24.0) + (k == 2 ? 6.0 : 0.0)
            let sz = CGFloat(3.8 + sin(u * Double.pi) * 2.0)
            let baseCol = (k != 1) ? pink : gold
            Self.drawHeart(g, hx, hy, sz, Self.fadeColor(baseCol, fade), ARGBColor(a: Int(90.0 * fade), r: 255, g: 255, b: 255))
        }

        // Subtle purr vibration arcs flanking the spinning body.
        if alpha > 0.5 {
            let vib = Ease.ramp(alpha, 0.5, 0.85)
            let a = Int((125.0 * vib).rounded(.toNearestOrEven))
            let mx = CGFloat((hips.x + chest.x) * 0.5)
            let my = CGFloat((hips.y + chest.y) * 0.5 - 2.0)

            g.saveGState()
            g.setStrokeColor(ARGBColor(a: a, r: 130, g: 126, b: 134).cgColor)
            g.setLineWidth(1.45)
            g.setLineCap(.round)

            for s in [-1, 1] {
                for ring in 0..<2 {
                    let r = CGFloat(25.0 + Double(ring) * 4.5)
                    let startDeg: CGFloat = (s < 0) ? 152.0 : -28.0
                    let startRad = startDeg * .pi / 180.0
                    let endRad = (startDeg + 56.0) * .pi / 180.0
                    let xform = CGAffineTransform(translationX: mx, y: my).scaledBy(x: 1.0, y: 0.82)
                    let arc = CGMutablePath()
                    arc.addArc(center: .zero, radius: r, startAngle: startRad, endAngle: endRad, clockwise: false, transform: xform)
                    g.addPath(arc)
                    g.strokePath()
                }
            }
            g.restoreGState()
        }
    }

    static func drawStar(_ g: CGContext, _ x: CGFloat, _ y: CGFloat, _ outer: CGFloat, _ fill: ARGBColor, _ edge: ARGBColor) {
        let inner = outer * 0.44
        let path = CGMutablePath()
        for i in 0..<10 {
            let ang = -Double.pi * 0.5 + Double(i) * Double.pi / 5.0
            let r = (i % 2 == 0) ? outer : inner
            let pt = CGPoint(x: x + CGFloat(cos(ang)) * r, y: y + CGFloat(sin(ang)) * r)
            if i == 0 {
                path.move(to: pt)
            } else {
                path.addLine(to: pt)
            }
        }
        path.closeSubpath()

        g.saveGState()
        g.setFillColor(fill.cgColor)
        g.addPath(path)
        g.fillPath()
        if edge.a > 0 {
            g.setStrokeColor(edge.cgColor)
            g.setLineWidth(0.9)
            g.addPath(path)
            g.strokePath()
        }
        g.restoreGState()
    }

    func drawStars(_ g: CGContext, _ alpha: Double) {
        if alpha <= 0.02 { return }
        let cx = CGFloat(head.x * 0.65 + chest.x * 0.35)
        let topY = CGFloat(min(min(head.y, chest.y), min(paws[0].y, paws[1].y)))
        let cy = min(CGFloat(min(head.y, chest.y)) - 22.0, topY - 12.0)

        for k in 0..<4 {
            let ang = p.phase * 2.4 + Double(k) * Double.pi * 0.5
            let sx = cx + CGFloat(cos(ang) * 22.0)
            let sy = cy + CGFloat(sin(ang) * 7.5)
            let depth = CGFloat(0.82 + 0.22 * sin(ang))
            let a = Int((240.0 * alpha * (0.72 + 0.28 * sin(ang))).rounded(.toNearestOrEven))
            let fill = ARGBColor(a: a, r: 244, g: 200, b: 66)
            let rimCol = ARGBColor(a: Int(Double(a) * 0.55), r: 168, g: 120, b: 24)
            Self.drawStar(g, sx, sy, 4.3 * depth, fill, rimCol)
        }
    }

    func drawSpinner(_ g: CGContext, _ alpha: Double) {
        if alpha <= 0.02 { return }
        let spot = face.nose.z > 0.15
            ? head + face.project(0, 6.8, 17.2) * headSize
            : head + Axes.camera.up * 26.0
        let cx = CGFloat(spot.x)
        let cy = CGFloat(spot.y)
        let phase = Ease.fraction(beat * 1.25)
        let dots = 8

        g.saveGState()
        for k in 0..<dots {
            let ang = Double(k) * Ease.tau / Double(dots) - Double.pi * 0.5
            let dist = Ease.fraction(phase - Double(k) / Double(dots))
            let weight = Ease.limit(1.0 - dist * 1.15)
            let r = CGFloat(1.15 + 0.75 * weight)
            let dx = cx + CGFloat(cos(ang) * 4.8)
            let dy = cy + CGFloat(sin(ang) * 4.8)
            let bgA = Int(((40.0 + 105.0 * weight) * alpha).rounded(.toNearestOrEven))
            let fgA = Int(((65.0 + 190.0 * weight) * alpha).rounded(.toNearestOrEven))

            g.setFillColor(ARGBColor(a: bgA, r: 48, g: 42, b: 48).cgColor)
            g.fillEllipse(in: CGRect(x: dx - r - 0.55, y: dy - r - 0.55, width: 2.0 * (r + 0.55), height: 2.0 * (r + 0.55)))

            g.setFillColor(ARGBColor(a: fgA, r: 255, g: 255, b: 255).cgColor)
            g.fillEllipse(in: CGRect(x: dx - r, y: dy - r, width: 2.0 * r, height: 2.0 * r))
        }
        g.restoreGState()
    }

    func drawYarnThread(_ g: CGContext) {
        if yarnRadius < 3.0 { return }
        // Only draw the loose trailing yarn thread when the ball isn't hidden behind the cat's body
        if yarnPos.z < max(head.z, chest.z) - 12.0 { return }
        let x = CGFloat(yarnPos.x)
        let y = CGFloat(yarnPos.y + yarnRadius * 0.68)
        let dir: CGFloat = body.nose.x >= 0 ? 1.0 : -1.0
        let wag = CGFloat(sin(beat * 3.6) * 2.4)

        g.saveGState()
        g.setStrokeColor(ARGBColor(a: 205, r: 190, g: 45, b: 89).cgColor)
        g.setLineWidth(1.65)
        g.setLineCap(.round)
        g.move(to: CGPoint(x: x + dir * 4.0, y: y))
        g.addCurve(
            to: CGPoint(x: x + dir * 23.0, y: y + 4.0 + wag * 0.5),
            control1: CGPoint(x: x + dir * 11.0, y: y + 6.0 + wag),
            control2: CGPoint(x: x + dir * 15.0, y: y - 2.0 - wag)
        )
        g.strokePath()
        g.restoreGState()
    }

    func accents(_ g: CGContext) {
        drawYarnThread(g)
        if p.slapL > 0.02 && p.slapR > 0.02 {
            drawSlap(g, (paws[0] + paws[1]) * 0.5, max(p.slapL, p.slapR), true)
        } else {
            if p.slapL > 0.02 { drawSlap(g, paws[0], p.slapL, false) }
            if p.slapR > 0.02 { drawSlap(g, paws[1], p.slapR, false) }
        }
        if p.spinner > 0.02 { drawSpinner(g, p.spinner) }
        if p.snooze > 0.02 { drawSnooze(g, p.snooze) }
        if p.hearts > 0.02 { drawHearts(g, p.hearts) }
        if p.stars > 0.02 { drawStars(g, p.stars) }
        if p.call > 0.02 { drawMeow(g, p.call) }
    }
}
