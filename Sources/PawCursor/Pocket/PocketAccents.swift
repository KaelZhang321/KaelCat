import Foundation
import CoreGraphics

extension Pocket.Art {
    private static var shadowBuffer: PixelBuffer?
    private static var shadowImage: CGImage?
    private static let rose = Pocket.PenKit.c(0xef5f79)
    private static let amber = Pocket.PenKit.c(0xf5af30)
    private static let sky = Pocket.PenKit.c(0x5996df)
    private static let plum = Pocket.PenKit.c(0x63518a)

    static func releaseShadow() {
        shadowImage = nil
        shadowBuffer = nil
    }

    static func shadow(_ g: CGContext, w: Double, f: Pocket.Frame, sx: Double) {
        if shadowImage == nil {
            let buf = PixelBuffer(width: 144, height: 32)
            let ptr = buf.pixels
            for j in 0..<32 {
                let v = (Double(j) - 15.5) / 16.0
                for i in 0..<144 {
                    let u = (Double(i) - 71.5) / 72.0
                    let density = pow(max(0.0, 1.0 - u * u - v * v), 2.52)
                    let a = UInt32((Pocket.PenKit.sat(0.217 * density) * 255.0).rounded(.toNearestOrEven))
                    let r = (0x3c * a + 127) / 255
                    let gr = (0x27 * a + 127) / 255
                    let b = (0x36 * a + 127) / 255
                    ptr[j * 144 + i] = (a << 24) | (r << 16) | (gr << 8) | b
                }
            }
            shadowBuffer = buf
            shadowImage = buf.makeCGImage()
        }
        guard let img = shadowImage else { return }
        let weight = 1.0 - Pocket.MathEx.sat(f.height / 68.0)
        let rx = (0.39 + 0.19 * weight) * min(79.0, w) * sx
        let ry = 2.4 + 4.8 * weight
        g.drawImageTopLeft(img, in: CGRect(x: -rx, y: 0.85 - ry, width: 2.0 * rx, height: 2.0 * ry))
    }

    private static func stroke(_ g: CGContext, _ c: ARGBColor, _ w: Double, _ x1: Double, _ y1: Double, _ x2: Double, _ y2: Double) {
        if c.a == 0 { return }
        g.saveGState()
        g.setStrokeColor(c.cgColor)
        g.setLineWidth(CGFloat(w))
        g.setLineCap(.round)
        g.move(to: CGPoint(x: x1, y: y1))
        g.addLine(to: CGPoint(x: x2, y: y2))
        g.strokePath()
        g.restoreGState()
    }

    private static func dot(_ g: CGContext, _ c: ARGBColor, _ x: Double, _ y: Double, _ r: Double) {
        if r <= 0.05 || c.a == 0 { return }
        g.saveGState()
        g.setFillColor(c.cgColor)
        g.fillEllipse(in: CGRect(x: x - r, y: y - r, width: 2.0 * r, height: 2.0 * r))
        g.restoreGState()
    }

    private static func spark(_ g: CGContext, _ c: ARGBColor, _ x: Double, _ y: Double, _ r: Double, _ angle: Double) {
        if r < 0.15 || c.a == 0 { return }
        g.saveGState()
        g.translateBy(x: CGFloat(x), y: CGFloat(y))
        g.rotate(by: CGFloat(angle * Double.pi / 180.0))
        let s = CGFloat(r * 0.08333)
        g.scaleBy(x: s, y: s)
        let p = CGMutablePath()
        p.move(to: CGPoint(x: 0, y: -12))
        p.addCurve(to: CGPoint(x: 9, y: 0), control1: CGPoint(x: 2, y: -3), control2: CGPoint(x: 2, y: -2))
        p.addCurve(to: CGPoint(x: 0, y: 12), control1: CGPoint(x: 2, y: 2), control2: CGPoint(x: 2, y: 3))
        p.addCurve(to: CGPoint(x: -9, y: 0), control1: CGPoint(x: -2, y: 3), control2: CGPoint(x: -2, y: 2))
        p.addCurve(to: CGPoint(x: 0, y: -12), control1: CGPoint(x: -2, y: -2), control2: CGPoint(x: -2, y: -3))
        p.closeSubpath()
        g.setFillColor(c.cgColor)
        g.addPath(p)
        g.fillPath()
        g.restoreGState()
    }

    private static func heart(_ g: CGContext, _ c: ARGBColor, _ x: Double, _ y: Double, _ r: Double, _ angle: Double) {
        if r < 0.1 || c.a == 0 { return }
        g.saveGState()
        g.translateBy(x: CGFloat(x), y: CGFloat(y))
        g.rotate(by: CGFloat(angle * Double.pi / 180.0))
        let s = CGFloat(r / 12.0)
        g.scaleBy(x: s, y: s)
        let p = CGMutablePath()
        // Same heart contour as the arrow in the supplied illustration.
        p.move(to: CGPoint(x: 0, y: 12))
        p.addCurve(to: CGPoint(x: 0, y: -7), control1: CGPoint(x: -23, y: -3), control2: CGPoint(x: -7, y: -17))
        p.addCurve(to: CGPoint(x: 0, y: 12), control1: CGPoint(x: 7, y: -17), control2: CGPoint(x: 23, y: -3))
        p.closeSubpath()
        g.setFillColor(c.cgColor)
        g.addPath(p)
        g.fillPath()
        dot(g, Pocket.PenKit.fade(.white, Double(c.a) / 500.0), -6.0, -5.5, 1.78)
        g.restoreGState()
    }

    static func impact(_ g: CGContext, f: Pocket.Frame, width: Double) {
        if f.dust < 0 || f.dust > 1 || f.dustStrength < 0.05 { return }
        let t = f.dust
        let strength = Pocket.MathEx.bell(0, 0.14, 1, t) * f.dustStrength
        for dir in stride(from: -1, through: 1, by: 2) {
            let d = Double(dir)
            let x = d * (width * 0.35 + 18.0 * (1.0 - pow(1.0 - t, 3.0)))
            let c = Pocket.PenKit.fade(Pocket.PenKit.c(0xb49b87), 0.72 * strength)
            stroke(g, c, 1.65, x, -1.0 - 5.0 * t, x + 6.0 * d * (1.0 - t), -2.0 - 7.0 * t)
            dot(g, c, x + 8.0 * d, -3.0 - 8.0 * sin(t * 2.8), 1.45 * strength)
        }
    }

    static func accent(_ g: CGContext, f: Pocket.Frame, width: Double, h: Double, midY: Double, id: Int) {
        let rim = min(46.0, 0.48 * width)
        if f.sparks >= 0 && f.sparks < 1 {
            let show = f.cheer > 0.05
            let count = show ? 9 : 5
            for i in 0..<count {
                let t = Pocket.MathEx.sat((f.sparks - 0.043 * Double(i % 3)) / 0.903)
                let a = (190.0 + Double(i) * 160.0 / Double(count - 1)) * Double.pi / 180.0
                let r = 8.0 + 22.0 * (1.0 - pow(1.0 - t, 2.0))
                let peak = Pocket.MathEx.bell(0, 0.167, 1, t)
                let x = (rim + r) * cos(a)
                let y = midY + (h * 0.52 + r) * sin(a) + 15.0 * t * t
                let c = Pocket.PenKit.fade(i % 3 == 0 ? amber : (i % 3 == 1 ? rose : sky), peak)
                if (i & 1) == 0 {
                    spark(g, c, x, y, peak * 5.7, 24.0 * t - 10.0)
                } else {
                    stroke(g, c, 2.0, x - 1.8, y - 2.0 * t, x + 1.8, y + 4.0 - 4.0 * t)
                }
            }
        }
        if f.hearts >= 0 && f.hearts < 1 {
            for i in 0..<3 {
                let di = Double(i)
                let t = Pocket.MathEx.sat((f.hearts - di * 0.158) / 0.675)
                let side: Double = i == 1 ? -1.0 : 1.0
                let alpha = Pocket.MathEx.bell(0, 0.2, 1, t)
                let x = side * (rim + 5.0 + di * 5.0 + 5.0 * sin(5.0 * t + di))
                let y = midY - 9.0 - 51.0 * t
                let baseColor = i == 1 ? Pocket.PenKit.c(0xff8d97) : rose
                heart(g, Pocket.PenKit.fade(baseColor, alpha), x, y, alpha * (i == 0 ? 7.3 : 4.8), side * (13.0 + 13.0 * sin(t * 6.0)))
            }
        }
        if f.crown >= 0 && f.crown < 1 {
            let t = f.crown
            let alpha = Pocket.MathEx.bell(0, 0.255, 1, t)
            for i in 0..<3 {
                let di = Double(i)
                let side: Double = (i & 1) == 0 ? 1.0 : -1.0
                spark(g, Pocket.PenKit.fade(amber, alpha), side * (rim + 6.0 + 11.0 * t + di * 3.0), midY - 20.0 + di * 13.0 - 12.0 * t, alpha * (5.1 - di), 55.0 * t)
            }
        }
        if f.drowse > 0.48 {
            let t = f.sleepPuff
            let alpha = Pocket.MathEx.bell(0, 0.26, 1, t) * ease(0.51, 1.0, f.drowse)
            if alpha > 0.033 {
                for i in 0..<2 {
                    let di = Double(i)
                    let x = rim * 0.77 + 7.0 * t + di * 9.0
                    let y = midY - 4.0 - 21.0 * t - 11.0 * di
                    let k = (i == 0 ? 5.3 : 7.7) * (0.44 + 0.56 * alpha)
                    let c = Pocket.PenKit.fade(plum, 0.95 * alpha)
                    stroke(g, c, 1.74, x - k * 0.6, y - k * 0.62, x + k * 0.43, y - k * 0.74)
                    stroke(g, c, 1.74, x + k * 0.43, y - k * 0.74, x - k * 0.28, y + k * 0.5)
                    stroke(g, c, 1.74, x - k * 0.28, y + k * 0.5, x + k * 0.66, y + k * 0.31)
                }
            }
        }
    }
}
