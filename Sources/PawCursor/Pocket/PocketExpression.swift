import Foundation
import CoreGraphics

extension Pocket.Art {
    // The supplied SVG uses one open stroke for the resting smile and closed
    // contours for the other mouths. Give them corresponding cubic segments,
    // so every in-between has one lip silhouette and no dissolving double line.
    enum Lip {
        final class Contour {
            let points: [CGPoint]

            private init(points: [CGPoint]) {
                self.points = points
            }

            static func start(_ x: Double, _ y: Double, segments: Int) -> Builder {
                return Builder(x: x, y: y, segments: segments)
            }

            final class Builder {
                private var pts: [CGPoint]

                init(x: Double, y: Double, segments: Int) {
                    pts = []
                    pts.reserveCapacity(1 + segments * 3)
                    pts.append(CGPoint(x: x, y: y))
                }

                @discardableResult
                func c(_ a: Double, _ b: Double, _ c: Double, _ d: Double, _ x: Double, _ y: Double) -> Builder {
                    pts.append(CGPoint(x: a, y: b))
                    pts.append(CGPoint(x: c, y: d))
                    pts.append(CGPoint(x: x, y: y))
                    return self
                }

                @discardableResult
                func q(_ x1: Double, _ y1: Double, _ x: Double, _ y: Double) -> Builder {
                    let p = pts[pts.count - 1]
                    let px = Double(p.x), py = Double(p.y)
                    return c((px + 2.0 * x1) / 3.0, (py + 2.0 * y1) / 3.0, (x + 2.0 * x1) / 3.0, (y + 2.0 * y1) / 3.0, x, y)
                }

                func build() -> Contour {
                    return Contour(points: pts)
                }
            }

            func at(_ original: Contour?, rest: Pocket.Joint, target: Pocket.Joint, t: Double) -> [CGPoint] {
                var result = [CGPoint]()
                result.reserveCapacity(points.count)
                let fallback = CGPoint(x: 94.0, y: 115.8)
                for i in 0..<points.count {
                    let p = original == nil ? fallback : original!.points[i]
                    let a = rest.map(Double(p.x), Double(p.y))
                    let b = target.map(Double(points[i].x), Double(points[i].y))
                    result.append(Lip.between(a, b, t))
                }
                return result
            }
        }

        private static func between(_ a: CGPoint, _ b: CGPoint, _ t: Double) -> CGPoint {
            let ft = CGFloat(t)
            return CGPoint(x: a.x + (b.x - a.x) * ft, y: a.y + (b.y - a.y) * ft)
        }

        private static func makeBezierPath(_ pts: [CGPoint]) -> CGPath {
            let path = CGMutablePath()
            guard !pts.isEmpty else { return path }
            path.move(to: pts[0])
            var i = 1
            while i + 2 < pts.count {
                path.addCurve(to: pts[i + 2], control1: pts[i], control2: pts[i + 1])
                i += 3
            }
            path.closeSubpath()
            return path
        }

        // Original control points from #norm, #wow and #grin in Master.svg.
        // Split long curves at 1/2 or 1/3 without changing their geometry.
        private static let smile = Contour.start(75.7, 113.5, segments: 7)
            .q(78.4, 119.6, 84.6, 116.6).q(90.2, 113.8, 95.7, 116.5).q(101.9, 119.3, 104.4, 113.3)
            .q(104.4, 113.3, 104.4, 113.3)
            .q(101.9, 119.3, 95.7, 116.5).q(90.2, 113.8, 84.6, 116.6).q(78.4, 119.6, 75.7, 113.5)
            .build()

        private static let wow = Contour.start(72, 109, segments: 7)
            .q(79, 115, 85, 111).q(90.5, 108, 96, 105)
            .c(102.5, 102, 108, 103.25, 111.75, 107.25).c(115.5, 111.25, 117.5, 118, 117, 126)
            .c(116, 141, 105, 147, 92, 141).q(84, 137, 82, 127).q(81, 118, 72, 113)
            .build()

        private static let tongue = Contour.start(86, 126, segments: 4)
            .q(86.1, 114, 95.3, 119).c(98.2, 112.8, 112, 110.9, 113, 123)
            .q(113, 139, 100, 139).q(89, 139, 86, 126)
            .build()

        private static let grin = Contour.start(77, 113, segments: 7)
            .q(81, 113.667, 84.778, 113.444).q(88.556, 113.222, 92.111, 112.111)
            .q(95.667, 111, 99, 109).c(109, 104, 112, 117, 106, 121)
            .q(99, 123.333, 93.444, 123.222).q(87.889, 123.111, 83.778, 120.556)
            .q(79.667, 118, 77, 113)
            .build()

        static func tween(_ g: CGContext, rest: Pocket.Joint, target: Pocket.Joint, wow isWow: Bool, t: Double) {
            let pts = (isWow ? wow : grin).at(smile, rest: rest, target: target, t: t)
            let path = makeBezierPath(pts)
            let fillColor = isWow ? Pocket.Art.ink : Pocket.PenKit.c(0xfffef8)

            g.saveGState()
            g.setFillColor(fillColor.cgColor)
            g.addPath(path)
            g.fillPath()

            let inside = Pocket.Art.ease(0.055, 0.99, t)
            if inside > 0.015 {
                let start = rest.map(94.0, 115.8)
                if isWow {
                    let tonguePath = makeBezierPath(tongue.at(nil, rest: rest, target: target, t: inside))
                    g.saveGState()
                    g.addPath(path)
                    g.clip()
                    g.setFillColor(Pocket.PenKit.c(0xf7808a).cgColor)
                    g.addPath(tonguePath)
                    g.fillPath()
                    g.restoreGState()
                }
                let from = isWow ? target.map(95.3, 119.0) : target.map(101.0, 115.0)
                let to = isWow ? target.map(96.0, 124.0) : target.map(108.0, 115.0)
                let lineColor = isWow ? Pocket.PenKit.c(0xcd535a) : Pocket.Art.ink
                g.setStrokeColor(lineColor.cgColor)
                g.setLineWidth(CGFloat((isWow ? 1.7 : 2.0) * inside))
                g.setLineCap(.round)
                g.move(to: between(start, from, inside))
                g.addLine(to: between(start, to, inside))
                g.strokePath()
            }

            let weight = Pocket.MathEx.lerp(4.6, isWow ? 0.0 : 3.0, t)
            if weight > 0.06 {
                g.setStrokeColor(Pocket.Art.ink.cgColor)
                g.setLineWidth(CGFloat(weight))
                g.setLineJoin(.round)
                g.addPath(path)
                g.strokePath()
            }
            g.restoreGState()
        }
    }
}
