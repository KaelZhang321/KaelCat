import Foundation
import CoreGraphics

// KaelCat original placement & classic-follow geometry (pure Swift, no upstream 2.4 code).
// Companion spot encoding stored in Partner.spot:
//   -3 classic directional follow, -2 close playful follow, -1 smart companion (default),
//   0...3 fixed screen corners (TL, TR, BL, BR), 4 custom pinned point (Partner.pin).
extension Partner {
    static let spotClassic = -3
    static let spotPlayful = -2
    static let spotSmart = -1
    static let spotCustom = 4

    var fixedPosition: Bool { spot >= 0 && spot <= Partner.spotCustom }
    var usesClassicScale: Bool { spot == Partner.spotClassic }

    /// Classic follow uses a slightly smaller, nimbler body so the companion hugs
    /// the cursor without covering nearby text or controls.
    var effectiveCatScale: Double {
        if spot == Partner.spotClassic {
            let base: Double = size == 0 ? 0.60 : (size == 1 ? 0.86 : 1.20)
            return base * AnimalBook.scale(id)
        }
        return catScale
    }

    func modeLabel(lang: Int) -> String {
        let zh = lang <= 1
        switch spot {
        case Partner.spotClassic: return zh ? "经典跟随" : "Classic follow"
        case Partner.spotPlayful: return zh ? "贴身互动" : "Playful close"
        case 0...3:
            let cornersZh = ["左上角", "右上角", "左下角", "右下角"]
            let cornersEn = ["Top-left", "Top-right", "Bottom-left", "Bottom-right"]
            return zh ? "固定在\(cornersZh[spot])" : "Pinned \(cornersEn[spot])"
        case Partner.spotCustom:
            return zh ? "自由定位 (\(Int(pin.x)), \(Int(pin.y)))" : "Custom pin (\(Int(pin.x)), \(Int(pin.y)))"
        default: return zh ? "智能陪伴" : "Smart companion"
        }
    }
}

enum ClassicGeometry {
    /// Classic companion ground-feet target near the pointer. Placed slightly above
    /// and to one side of the cursor tip so the body never sits directly under the click point.
    static func classicGoal(cursor: CGPoint, work: CGRect, scale: CGFloat, side: Double) -> CGPoint {
        let s = max(0.5, scale)
        let dx = CGFloat(side * 30.0 * Double(s))
        let dy = CGFloat(-26.0 * Double(s))
        var x = cursor.x + dx
        var y = cursor.y + dy
        // Keep ground anchor inside the visible working area (away from menu bar & Dock).
        let minX = work.minX + 48 * s, maxX = work.maxX - 48 * s
        let minY = work.minY + 78 * s, maxY = work.maxY - 20 * s
        if maxX >= minX { x = min(max(x, minX), maxX) }
        if maxY >= minY { y = min(max(y, minY), maxY) } else { y = (work.minY + work.maxY) * 0.5 }
        return CGPoint(x: x, y: y)
    }

    /// Stable side choice with hysteresis so the cat does not flip left/right on every tiny cursor move.
    static func followSide(cursorX: CGFloat, catX: CGFloat, work: CGRect, current: Double) -> Double {
        var side = current >= 0 ? 1.0 : -1.0
        // Near a screen edge prefer the inward (open) side.
        if cursorX - work.minX < 110 { return 1 }
        if work.maxX - cursorX < 110 { return -1 }
        // Switch only when cursor has moved well to the other side of the cat.
        if cursorX - catX > 72 { side = 1 }
        if catX - cursorX > 72 { side = -1 }
        return side
    }

    /// Ground-feet target for a fixed corner or custom pin, inset so ears/head never clip menu bar or Dock.
    static func stationGoal(spot: Int, pin: CGPoint, work: CGRect, scale: CGFloat) -> CGPoint {
        let s = max(0.5, scale)
        var x: CGFloat
        var y: CGFloat
        switch spot {
        case 0, 1:
            x = (spot & 1) == 0 ? work.minX + 86 * s : work.maxX - 86 * s
            y = work.minY + 112 * s
        case 2, 3:
            x = (spot & 1) == 0 ? work.minX + 86 * s : work.maxX - 86 * s
            y = work.maxY - 30 * s
        default:
            x = pin.x.isFinite ? pin.x : work.midX
            y = pin.y.isFinite ? pin.y : work.midY
        }
        let minX = work.minX + 70 * s, maxX = work.maxX - 70 * s
        let minY = work.minY + 98 * s, maxY = work.maxY - 26 * s
        if maxX >= minX { x = min(max(x, minX), maxX) } else { x = work.midX }
        if maxY >= minY { y = min(max(y, minY), maxY) } else { y = work.midY }
        return CGPoint(x: x, y: y)
    }

    /// Resting yaw (radians on ground plane) facing the open side near screen edges.
    /// `forward(yaw) = (sin(yaw), cos(yaw))` with screen +x right and +z down.
    static func restFacing(centerX: Double, left: Double, right: Double) -> Double {
        let edgeMargin = max(90.0, (right - left) * 0.12)
        if right - centerX < edgeMargin { return -Double.pi / 4 }
        if centerX - left < edgeMargin { return Double.pi / 4 }
        return -Double.pi / 4
    }
}
