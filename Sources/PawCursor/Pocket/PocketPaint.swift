import Foundation
import CoreGraphics

extension Pocket {
    enum PenKit {
        static func quality(_ g: CGContext) {
            g.setAllowsAntialiasing(true)
            g.setShouldAntialias(true)
            g.interpolationQuality = .high
        }

        static func sat(_ x: Double) -> Double {
            return max(0.0, min(1.0, x))
        }

        static func lerp(_ a: Double, _ b: Double, _ t: Double) -> Double {
            return a + (b - a) * t
        }

        static func c(_ v: Int) -> ARGBColor {
            return ARGBColor(a: 255, r: (v >> 16) & 255, g: (v >> 8) & 255, b: v & 255)
        }

        static func fade(_ color: ARGBColor, _ a: Double) -> ARGBColor {
            let alpha = Int((sat(a) * 255.0).rounded(.toNearestOrEven))
            return color.withAlpha(alpha)
        }

        static func mix(_ a: ARGBColor, _ b: ARGBColor, _ t: Double) -> ARGBColor {
            let u = sat(t)
            return ARGBColor(
                a: 255,
                r: Int(lerp(Double(a.r), Double(b.r), u).rounded(.toNearestOrEven)),
                g: Int(lerp(Double(a.g), Double(b.g), u).rounded(.toNearestOrEven)),
                b: Int(lerp(Double(a.b), Double(b.b), u).rounded(.toNearestOrEven))
            )
        }

        static func rounded(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ radius: CGFloat) -> CGPath {
            let rect = CGRect(x: x, y: y, width: w, height: h)
            let d = min(min(w, h), radius * 2)
            if d <= 0 {
                return CGPath(rect: rect, transform: nil)
            }
            return CGPath(roundedRect: rect, cornerWidth: d * 0.5, cornerHeight: d * 0.5, transform: nil)
        }

        static func box(_ g: CGContext, _ color: ARGBColor, _ x: Double, _ y: Double, _ w: Double, _ h: Double, _ radius: Double) {
            if w <= 0 || h <= 0 || color.a == 0 { return }
            g.saveGState()
            g.setFillColor(color.cgColor)
            g.addPath(rounded(CGFloat(x), CGFloat(y), CGFloat(w), CGFloat(h), CGFloat(radius)))
            g.fillPath()
            g.restoreGState()
        }

        static func border(_ g: CGContext, _ color: ARGBColor, _ x: Double, _ y: Double, _ w: Double, _ h: Double, _ radius: Double, _ weight: CGFloat) {
            if w <= 0 || h <= 0 || color.a == 0 { return }
            g.saveGState()
            g.setStrokeColor(color.cgColor)
            g.setLineWidth(weight)
            g.addPath(rounded(CGFloat(x), CGFloat(y), CGFloat(w), CGFloat(h), CGFloat(radius)))
            g.strokePath()
            g.restoreGState()
        }
    }
}
