import Foundation
import CoreGraphics

/// Space probe for finding a clear spot above the cursor that does not cover
/// floating menus, notification banners or the line of text being typed.
/// Pure geometry so it can be unit-tested without screen recording permission.
enum SmartSpace {
    static let footprintHalfW: CGFloat = 46
    static let footprintHalfH: CGFloat = 44

    static func footprint(at p: CGPoint) -> CGRect {
        return CGRect(x: p.x - footprintHalfW, y: p.y - footprintHalfH,
                      width: footprintHalfW * 2, height: footprintHalfH * 2)
    }

    /// Picks the best anchor among offsets above (or beside) the pointer.
    static func bestAnchor(pointer: CGPoint, workArea: CGRect, keepOut: [CGRect], preferredDistance: CGFloat = 88) -> CGPoint {
        let fallback = CGPoint(x: min(max(pointer.x, workArea.minX + 60), max(workArea.minX + 60, workArea.maxX - 60)),
                               y: max(workArea.minY + 56, pointer.y - preferredDistance))
        var candidates: [(Double, CGPoint)] = []
        let xOffsets: [CGFloat] = [0, -36, 36, -72, 72, -108, 108, -144, 144]
        let heights: [CGFloat] = [preferredDistance, preferredDistance + 24, preferredDistance - 14, preferredDistance + 48, preferredDistance + 72]
        for h in heights {
            for dx in xOffsets {
                let p = CGPoint(x: pointer.x + dx, y: pointer.y - h)
                let box = footprint(at: p).insetBy(dx: -4, dy: -4)
                var penalty = Double(abs(dx)) * 0.35 + Double(abs(h - preferredDistance)) * 0.9
                if box.minX < workArea.minX || box.maxX > workArea.maxX || box.minY < workArea.minY || box.maxY > workArea.maxY {
                    penalty += 100000
                }
                // Never cover the cursor line itself (text insertion area).
                let textBand = CGRect(x: pointer.x - 150, y: pointer.y - 24, width: 300, height: 48)
                if box.intersects(textBand) { penalty += 100000 }
                for k in keepOut where box.intersects(k) {
                    let area = box.intersection(k).width * box.intersection(k).height
                    penalty += 20000 + Double(area)
                }
                candidates.append((penalty, p))
            }
        }
        candidates.sort { $0.0 < $1.0 }
        if let best = candidates.first, best.0 < 50000 { return best.1 }
        return fallback
    }
}
