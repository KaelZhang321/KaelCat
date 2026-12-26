import Foundation
import CoreGraphics

extension Pocket {
    final class Scene {
        private static let spacing: Double = 77.0
        private static let waveInterval: Double = 0.26
        private static let groupBeat: Double = 0.076

        private let cast: [Jumper]
        private let carrier = Jumper(0)
        private var offsets: [Vec] = Array(repeating: .zero, count: 5)
        private var heights: [Double] = Array(repeating: 0, count: 5)

        private var actorCount: Int = 0
        private var side: Int = -1
        private var goal: Vec = .zero
        private var cursor: Vec = .zero
        private var lastInput: Vec = .zero
        private var baseFoot: Vec = .zero
        private var velocity: Vec = .zero
        private var bounds: CGRect = .zero
        private var currentUnit: Double = 1.0
        private var elapsed: Double = 0
        private var idleSince: Double = 0
        private var petTime: Double = 0
        private var lastPet: Double = -5
        private var lockedUntil: Double = 0
        private var leftInset: Double = 0
        private var topInset: Double = 0
        private var bottomInset: Double = 0
        private var centerToFoot: Double = 0
        private var initialized: Bool = false
        private var chasing: Bool = false
        private var pinned: Bool = false
        private var groupAbove: Bool = false

        var performed: ((Cue) -> Void)?
        private(set) var selection: Int = 0
        var count: Int { actorCount }
        var unit: Double { currentUnit }
        var target: Vec { goal }
        var time: Double { elapsed }
        private(set) var onStage: Bool = false

        func actor(_ i: Int) -> Jumper { cast[i] }
        func model(_ i: Int) -> Int { actorCount == 5 ? Wardrobe.firstBall + i : selection }

        var sleeping: Bool {
            for i in 0..<actorCount {
                if cast[i].sleep < 0.98 { return false }
            }
            return initialized
        }

        var still: Bool {
            for i in 0..<actorCount {
                if !cast[i].quiet { return false }
            }
            return initialized && elapsed - idleSince > 0.6
        }

        init() {
            self.cast = (0..<5).map { Jumper($0) }
        }

        func start(selection: Int, pixelSize: Double, viewport: CGRect, pointer: Vec, stage: Bool) {
            self.onStage = stage
            self.selection = selection
            self.bounds = viewport
            self.actorCount = selection == Wardrobe.group ? 5 : 1
            var top = 0.0
            var bottom = 0.0
            leftInset = 0
            for i in 0..<actorCount {
                let slot = Double(i - 2)
                let offset = actorCount == 1 ? Vec.zero : Vec(slot * Scene.spacing, 8.0 - slot * slot * 4.9)
                offsets[i] = offset
                let w = Wardrobe.width(model(i))
                let h = Wardrobe.height(model(i))
                heights[i] = h
                top = max(top, h - offset.y)
                bottom = max(bottom, offset.y)
                var radius = actorCount == 1 ? max(55.0, 0.5 * sqrt(w * w + h * h) + 4.0) : 48.0
                // Sparks extend beyond the silhouette. The preview has its own
                // border allowance below, while desktop corners need this inset.
                if !stage { radius = max(radius, min(46.0, 0.48 * w) + 34.0) }
                leftInset = max(leftInset, abs(offset.x) + radius)
                cast[i].stretchLimit = actorCount == 1 ? 1.22 : min(1.15, (Scene.spacing - 2.5) / max(w, h))
                cast[i].eyeHeight = h * (actorCount == 1 ? 0.46 : 0.55)
            }
            centerToFoot = (top - bottom) * 0.5
            topInset = top + (stage ? 25.0 : 38.0)
            bottomInset = bottom + 15.0
            // Fit the actual silhouettes, including room for rotation, reaction
            // effects, and a visible shadow. Tiny virtual monitors retain a scale
            // that still fits their work area. Coordinates may be negative.
            let baseRatio = actorCount == 5 ? 0.65 : 0.84
            let width = 2.0 * (leftInset + (stage ? 24.0 : 1.0))
            let height = stage ? (top + 60.0) / baseRatio : topInset + bottomInset + 36.0
            currentUnit = max(
                0.001,
                min(
                    max(0.22, pixelSize * (actorCount == 5 ? 0.695 : 1.0)),
                    min(Double(viewport.width) / width, Double(viewport.height) / height)
                )
            )
            elapsed = 0; idleSince = 0; petTime = 0; lockedUntil = 0
            lastPet = -5
            cursor = pointer
            lastInput = pointer
            velocity = .zero
            side = -1
            pinned = false; chasing = false; groupAbove = false
            baseFoot = Vec(
                Double(viewport.minX) + Double(viewport.width) * 0.5,
                Double(viewport.minY) + Double(viewport.height) * baseRatio
            )
            goal = fit(stage ? baseFoot : near(pointer, .zero))
            carrier.unit = currentUnit
            carrier.reset(goal)
            for i in 0..<actorCount {
                offsets[i] = offsets[i] * currentUnit
                let actor = cast[i]
                actor.unit = currentUnit
                actor.classic = selection == 0 && actorCount == 1
                actor.maxRise = 56.0
                actor.ceiling = Double(viewport.minY) + (heights[i] + (stage ? 12.0 : 23.0)) * currentUnit
                if actorCount == 1 {
                    actor.reset(goal)
                } else {
                    actor.reset(offsets[i], transport: carrier)
                }
            }
            initialized = true
        }

        private func fit(_ whereVec: Vec) -> Vec {
            return Vec(
                MathEx.clamp(whereVec.x, Double(bounds.minX) + currentUnit * leftInset, Double(bounds.maxX) - currentUnit * leftInset),
                MathEx.clamp(whereVec.y, Double(bounds.minY) + currentUnit * topInset, Double(bounds.maxY) - currentUnit * bottomInset)
            )
        }

        private func near(_ p: Vec, _ dir: Vec) -> Vec {
            if actorCount == 5 {
                // Separate thresholds prevent alternating placements while the
                // pointer moves along the lower edge of the work area.
                let room = (Double(bounds.maxY) - p.y) / currentUnit
                if room < 113.0 { groupAbove = true }
                if room > 140.0 { groupAbove = false }
                return fit(Vec(p.x, p.y + (groupAbove ? -32.0 : 101.0) * currentUnit))
            }
            if abs(dir.x) > 42.0 * currentUnit { side = dir.x < 0 ? 1 : -1 }
            var wantedX = p.x + Double(side) * 66.0 * currentUnit
            if wantedX < Double(bounds.minX) + 48.0 * currentUnit || wantedX > Double(bounds.maxX) - 48.0 * currentUnit {
                side = -side
                wantedX = p.x + Double(side) * 66.0 * currentUnit
            }
            return fit(Vec(wantedX, p.y + currentUnit * 31.0))
        }

        // The caller supplies the visual centre, while simulation uses ground
        // contacts. A repeated pin is a no-op, including in the middle of a cue.
        func pin(_ center: Vec) {
            if !initialized { return }
            let at = fit(center + Vec(0, centerToFoot * currentUnit))
            if pinned && (at - goal).length < 1e-6 { return }
            pinned = true
            chasing = false
            goal = at
            if actorCount == 1 {
                cast[0].pin(at)
            } else {
                carrier.pin(at)
            }
        }

        func act(_ act: Cue, direction: Int) {
            if !initialized || act == .none { return }
            carrier.stimulate()
            // Preserve a requested wave's direction even if the last actor in
            // the preceding gesture is still rolling. Shift all five beats by
            // the same amount instead of letting each wait for its own landing.
            var lead = 0.0
            if act == .wave && actorCount > 1 {
                for i in 0..<actorCount {
                    let order = direction < 0 ? actorCount - 1 - i : i
                    lead = max(lead, cast[i].readyIn - Double(order) * Scene.waveInterval)
                }
            }
            for i in 0..<actorCount {
                let order = direction < 0 ? actorCount - 1 - i : i
                let after: Double
                if act == .nap {
                    after = Double(order) * 0.12
                } else if act == .love {
                    after = Double(abs(i - 2)) * 0.079
                } else {
                    after = Double(order) * (act == .wave ? Scene.waveInterval : Scene.groupBeat)
                }
                cast[i].trigger(act, direction: direction, after: actorCount == 1 ? 0.0 : lead + after)
            }
            if act == .nap { lockedUntil = elapsed + 0.54 }
            performed?(act)
        }

        func tryExpression(_ expression: Int) {
            if !initialized || selection != 0 || (expression != 2 && expression != 3) { return }
            wake()
            petTime = 0
            lastPet = elapsed
            idleSince = elapsed
            cast[0].previewExpression(expression)
        }

        func wake() {
            lockedUntil = 0
            carrier.stimulate()
            for i in 0..<actorCount { cast[i].stimulate() }
        }

        func setTarget(_ p: Vec) {
            pinned = false
            chasing = false
            goal = fit(p)
        }

        func resetStage() {
            if onStage { setTarget(baseFoot) }
        }

        private func follow(_ pointer: Vec, _ idle: Double) {
            let focus = cast[actorCount / 2].foot - offsets[actorCount / 2]
            let gap = pointer - goal + Vec(0, currentUnit * 32.0)
            let far = gap.length > currentUnit * (actorCount == 5 ? 145.0 : 100.0)
            if pinned {
                pinned = false
                chasing = true
            }
            if idle < 0.075 && (far || chasing) {
                chasing = true
                let bias = velocity.limit(740.0 * currentUnit) * 0.045
                goal = near(pointer + bias, pointer - focus)
            } else if chasing {
                // Remove predictive lead exactly once after the pointer stops.
                goal = near(pointer, pointer - focus)
                chasing = false
            }
        }

        private func pet(_ pointer: Vec, _ delta: Vec, _ dt: Double) {
            let moved = delta.length / currentUnit
            if moved > 0 && moved < max(12.0, 660.0 * dt) && elapsed - lastPet > 1.52 {
                for i in 0..<actorCount {
                    let actor = cast[i]
                    let center = actor.foot - Vec(0, (heights[i] * 0.48 + actor.rise) * currentUnit)
                    if (pointer - center).length > 37.0 * currentUnit { continue }
                    petTime += moved
                    if petTime > 66.0 {
                        lastPet = elapsed
                        petTime = 0
                        act(.love, direction: delta.x < 0 ? -1 : 1)
                    }
                    return
                }
            }
            petTime = max(0.0, petTime - dt * 72.0)
        }

        func step(dt rawDt: Double, pointer: Vec, follow shouldFollow: Bool) {
            if !initialized || rawDt <= 0 { return }
            let dt = min(rawDt, 0.12)
            elapsed += dt
            let delta = pointer - cursor
            cursor = pointer
            velocity += (delta * (1.0 / dt) - velocity) * (1.0 - exp(-16.0 * dt))
            if (pointer - lastInput).length >= max(2.0, currentUnit * 2.8) {
                lastInput = pointer
                idleSince = elapsed
                if elapsed > lockedUntil { wake() }
            }
            if elapsed > lockedUntil {
                if shouldFollow && !onStage { follow(pointer, elapsed - idleSince) }
                pet(pointer, delta, dt)
            }
            let steps = Int(ceil(dt * 120.0))
            let part = dt / Double(steps)
            for _ in 0..<steps {
                if actorCount > 1 { carrier.advance(dt: part, desired: goal, pointer: pointer) }
                for i in 0..<actorCount {
                    cast[i].advance(dt: part, desired: goal + offsets[i], pointer: pointer)
                }
            }
        }

        /// Exact port of `Pocket.Overlay.SceneBounds(Scene)` from `Pocket/Windows.cs`.
        static func sceneBounds(for scene: Scene) -> CGRect {
            guard scene.count > 0 else { return .zero }
            var foot = scene.actor(0).foot
            var left = foot.x
            var right = foot.x
            var top = foot.y
            var bottom = foot.y
            for i in 1..<scene.count {
                foot = scene.actor(i).foot
                left = min(left, foot.x)
                right = max(right, foot.x)
                top = min(top, foot.y)
                bottom = max(bottom, foot.y)
            }
            // Full reach of the character and its particles, plus a filter border.
            // Round spans independently so fractional translation reuses the same surface.
            let u = scene.unit
            let reach: Double = scene.actor(0).maxRise > 80.0 ? 285.0 : 205.0
            let margin = 3
            let bx = Int(floor(left - 98.0 * u)) - margin
            let by = Int(floor(top - reach * u)) - margin
            let bw = Int(ceil(right - left + 196.0 * u + 1e-6)) + 2 * margin + 1
            let bh = Int(ceil(bottom - top + (reach + 32.0) * u + 1e-6)) + 2 * margin + 1
            return CGRect(x: bx, y: by, width: bw, height: bh)
        }

        var sceneBounds: CGRect {
            Scene.sceneBounds(for: self)
        }
    }
}
