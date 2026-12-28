import Foundation
import CoreGraphics

// Common simulation for the Studio stage and the transparent desktop window.
// All points are logical pixels on the stage and screen points/pixels on the desktop.
final class Companions {
    let actors = Pocket.Scene()
    let duet = Together()
    private(set) var role = Partner()
    var sound: ((Pocket.Cue) -> Void)?

    var unit: Double { actors.unit }
    var calm: Bool { actors.still && (!role.isDuo || duet.cat.state == "sit" || duet.cat.state == "sleep") }

    private var nextRoll: Double = 0
    private var opacity: Double = 1.0

    init() {
        actors.performed = { [weak self] cue in
            guard let self else { return }
            if self.role.isDuo { self.duet.react(cue) }
            self.sound?(cue)
        }
    }

    func start(_ roleIn: Partner, bounds: CGRect, dpi: Double, pointer: Pocket.Vec, stage: Bool) {
        let role = (roleIn.isValid && roleIn.kind != 0) ? roleIn : Partner.make(Partner.bubu, 0)
        self.role = role
        nextRoll = 0
        opacity = 1.0
        var u = role.dollScale * dpi
        if stage {
            u = (role.isGroup ? 1.21 : 1.74) * (role.size == 0 ? 0.78 : (role.size == 1 ? 1.0 : 1.16))
        }
        if role.isDuo {
            if stage {
                u = role.size == 0 ? 0.615 : (role.size == 1 ? 0.751 : 0.846)
            }
            u = min(u, min(Double(bounds.width) / 427.0, Double(bounds.height) / 299.0))
        }
        actors.start(selection: role.artId, pixelSize: u, viewport: bounds, pointer: pointer, stage: stage)
        if role.isDuo {
            duet.start(actors, bounds, pointer, stage)
        } else if !stage && role.isFixed {
            var center = Pocket.Vec(Double(role.pin.x), Double(role.pin.y))
            if role.spot != 4 {
                let m = 12.0 * dpi
                center = Pocket.Vec(
                    (role.spot & 1) == 0 ? Double(bounds.minX) + m : Double(bounds.maxX) - m,
                    (role.spot & 2) == 0 ? Double(bounds.minY) + m : Double(bounds.maxY) - m
                )
            }
            actors.pin(center)
        }
    }

    static func gesture(_ press: Int, _ wheel: Int, _ count: Int) -> Pocket.Cue {
        if (press & 4) != 0 { return count == 5 ? .wave : .cheer }
        if (press & 2) != 0 { return .love }
        if (press & 1) != 0 { return .pop }
        return wheel == 0 ? .none : .tumble
    }

    func react(_ mask: Int, _ scroll: Int, _ pointer: Pocket.Vec) {
        let cue = Companions.gesture(mask, scroll, actors.count)
        if cue == .none { return }
        if cue == .tumble {
            if actors.time < nextRoll { return }
            nextRoll = actors.time + 0.53
        }
        let sign = cue == .tumble
            ? (scroll < 0 ? -1 : 1)
            : (pointer.x < actors.actor(actors.count / 2).foot.x ? -1 : 1)
        actors.act(cue, direction: sign)
    }

    func demo(_ key: Int, _ direction: Int) {
        switch key {
        case 0: actors.act(.pop, direction: direction)
        case 1: actors.act(.love, direction: direction)
        case 2: actors.act(.tumble, direction: direction)
        case 3: actors.act(.cheer, direction: direction)
        case 4: actors.act(.wave, direction: direction)
        case 5: actors.act(.nap, direction: direction)
        case 6, 7: actors.tryExpression(key - 4)
        case 8: if role.isDuo { duet.chase() }
        case 9: if role.isDuo { duet.settle() }
        case 10:
            actors.wake()
            if role.artId == 0 { actors.actor(0).clearExpression() }
        default: break
        }
    }

    func step(_ dt: Double, _ pointer: Pocket.Vec, _ input: Bool) {
        guard dt.isFinite && dt > 0 else { return }
        let lead = actors.actor(actors.count / 2)
        let airborne = lead.airborne
        if role.isDuo { duet.guide(dt, pointer, input) }
        actors.step(dt: dt, pointer: pointer, follow: !role.isFixed && !role.isDuo && !actors.onStage)
        if role.isDuo { duet.step(dt) }
        if airborne && !lead.airborne { sound?(.none) }
    }

    func draw(_ g: CGContext, _ model: Cat?) {
        if role.isDuo, let model {
            g.saveGState()
            let foot = duet.catFoot
            g.translateBy(x: CGFloat(foot.x), y: CGFloat(foot.y))
            g.scaleBy(x: CGFloat(unit), y: CGFloat(unit))
            model.draw(g, 6, duet.cat.pose, actors.time)
            g.restoreGState()
        }
        Pocket.PenKit.quality(g)
        Pocket.Art.drawScene(g, actors)
    }

    func opacityAt(_ pointer: Pocket.Vec, _ dt: Double) -> UInt8 {
        var target = 1.0
        for i in 0..<actors.count {
            let actor = actors.actor(i)
            let x = abs(pointer.x - actor.foot.x) / actors.unit
            if x > 62.0 { continue }
            let f = actor.read()
            let y = (f.foot.y - pointer.y) / actors.unit - f.height
            let outside = max(x - 42.0 * f.scaleX, max(-y, y - Pocket.Wardrobe.height(actors.model(i)) * f.scaleY))
            target = min(target, 0.45 + 0.55 * Pocket.MathEx.smooth(0, 13, outside))
        }
        opacity = Pocket.MathEx.damp(opacity, target, 30, dt)
        return UInt8(max(0, min(255, Int((opacity * 255.0).rounded()))))
    }
}
