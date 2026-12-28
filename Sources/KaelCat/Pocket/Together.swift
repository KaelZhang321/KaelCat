import Foundation
import CoreGraphics

// The cat has its own ground contact and gait. Only Bubu ever receives the
// cursor destination. Its projected jump height drives the gaze, never the root.
extension Kitten {
    func startTogether(_ groundX: Double, _ groundY: Double, _ side: Int) {
        let root = V(groundX, 0, groundY / Axes.below)
        reset(root, .zero, 0)
        path.landAt(root, facing: Double(side) * 0.88, carryVel: .zero)
        path.cursor = root + Pursuit.forward(path.yaw) * 116.0
        x = groundX
        y = groundY
        pairVelocity = .zero
        pairLook = 0; pairTilt = 0; pairLift = 0; pairReact = 0
        pairDelay = 0.13
        pose.yaw = path.yaw
        restRight = side < 0
    }

    func followFriend(
        _ rawDt: Double,
        _ target: Pocket.Vec,
        _ foot: Pocket.Vec,
        _ side: Int,
        _ holdPosition: Bool,
        _ rise: Double,
        _ tick: Double,
        _ cue: Pocket.Cue,
        _ asleep: Bool
    ) {
        guard rawDt.isFinite && rawDt > 0 else { return }
        let dt = min(0.06, rawDt)
        step += dt
        let here = path.center
        let goal = V(target.x, 0, target.y / Axes.below)
        let ray = goal - here
        let gap = ray.length
        let crouched = action == "sit" || action == "sleep" || action == "lieDown"
        let needStep = !holdPosition && gap > (crouched ? 13.0 : 2.1)
        if needStep && crouched {
            change("idle", 0.29)
            pairDelay = 0.21
        }
        if !needStep && path.speed < 4.0 && abs(Ease.delta(Double(side) * 0.88 - path.yaw)) < 0.05 {
            pairDelay = 0.075
        }
        pairDelay -= dt
        let stop = holdPosition || pairDelay > 0 || !needStep
        // Look first. Never drag a resting pose, even for one frame. Let the
        // braking distance shrink as soon as the leader changes its direction.
        var cap = min(985.0, min(gap * 8.9, sqrt(gap * 4420.0)))
        if ray.x * Double(side) < 0 && gap < 125.0 { cap = min(cap, 96.0) }
        let desired = stop ? V.zero : ray.unit(V.Z) * cap
        let accel = desired.dot(pairVelocity) < 0 ? 26.0 : 16.0
        pairVelocity = V.mix(pairVelocity, desired, Ease.follow(accel, dt))
        if stop || pairVelocity.dot(ray) <= 0 { pairVelocity = .zero }
        let ds = pairVelocity.length * dt
        if ds > gap * 0.61 { pairVelocity = pairVelocity * (gap * 0.61 / ds) }
        if pairVelocity.length > 0 { path.center += pairVelocity * dt }
        path.travel = (path.center - here) / dt
        let actualSpeed = path.travel.length
        let strideNeeded = actualSpeed > 1.0
        let backing = path.travel.x * Double(side) < -1.0 && abs(path.travel.x) > 0.65 * actualSpeed && gap < 125.0
        var face = Double(side) * 0.88
        if actualSpeed > 18.0 && !backing {
            let running = atan2(path.travel.x, path.travel.z)
            face = face + Ease.delta(running - face) * Ease.ramp(actualSpeed, 18.0, 100.0)
        }
        let rotation = Ease.delta(face - path.yaw)
        if crouched && abs(rotation) > 0.08 {
            change("idle", 0.18)
            pairDelay = 0.14
        }
        let turn = (action == "sit" || action == "sleep" || action == "lieDown" || pairDelay > 0)
            ? 0.0
            : Ease.bound(rotation * Ease.follow(13.0, dt), -9.0 * dt, 9.0 * dt)
        path.yaw = Ease.delta(path.yaw + turn)
        path.turnRate = turn / dt
        path.pivoting = abs(rotation) > 0.05
        path.speed = Ease.mix(path.speed, actualSpeed, Ease.follow(24.0, dt))
        path.curb = max(path.speed, 14.0 * abs(path.turnRate))
        path.screenSpeed = path.curb
        path.cursor = V(foot.x, 0, foot.y / Axes.below)

        if strideNeeded || needStep || path.pivoting || path.speed > 2.0 || holdPosition {
            rest = 0
            trackGait(dt)
            if (strideNeeded || path.pivoting) && action == "idle" { change("walk", 0.12) }
        } else {
            rest += dt
            if rest > 0.62 || asleep {
                if !Kitten.orientedRest(action) { restRight = side < 0 }
                if asleep { change("sleep", 0.9) }
                else { change("sit", 0.43) }
            } else {
                change("idle", 0.18)
            }
        }

        age += dt
        var targetBody = basePose(dt)
        if restRight && Kitten.orientedRest(action) { targetBody = targetBody.mirror() }
        body = (blend > 0 && age < blend) ? Posture.mix(previous, targetBody, Ease.smooth(age / blend)) : targetBody
        var p = body

        let affection = cue == .love ? Ease.window(tick, 0.095, 0.36, 0.93, 1.48) : 0.0
        let focus = cue == .cheer ? Ease.window(tick, 0.05, 0.29, 0.63, 1.22) : 0.0
        let safePat = cue == .pop && rest > 0.01 && !asleep && !path.pivoting
        let beat = safePat ? Ease.window(tick, 0.27, 0.39, 0.65, 0.86) : 0.0
        let gaze = Ease.bound((foot.x - x) / 72.0, -1.0, 1.0)
        pairLook = Ease.mix(pairLook, gaze, Ease.follow(15.0, dt))
        pairLift = Ease.mix(pairLift, Ease.limit((rise + y - foot.y) / 104.0), Ease.follow(16.0, dt))
        pairTilt = Ease.mix(pairTilt, 0.27 * affection * Double(side) - 0.13 * focus * Double(side), Ease.follow(16.0, dt))
        pairReact = Ease.mix(pairReact, affection, Ease.follow(17.0, dt))
        let engaged = (1.0 - p.snooze) * (1.0 - 0.62 * Ease.ramp(path.speed, 55.0, 220.0))
        if beat > 0 {
            Moves.swat(&p, paw: side > 0 ? 1 : 2, t: Ease.limit((tick - 0.25) / 0.56), facing: path.yaw, moving: beat * 0.74)
        }
        p.look.x += engaged * 0.38 * pairLook
        p.look.y -= engaged * (0.28 * pairLift + 0.13 * focus)
        p.look.z += engaged * pairTilt
        p.gazeX += engaged * 0.76 * pairLook
        p.gazeY += engaged * (0.32 + 0.58 * pairLift)
        p.happy += pairReact * engaged
        p.hearts += pairReact * 0.92 * engaged
        p.blush += pairReact * 0.81 * engaged
        p.spark += focus * engaged
        p.earL += 0.15 * pairLift
        p.earR += 0.18 * pairLift
        p.head.y += engaged * (2.6 * focus + 2.2 * pairLift)
        p.tailRise += 0.18 * pairLift
        path.sway(&p, dt: dt, influence: engaged * 0.64)
        enliven(&p, dt)
        feet.plant(&p, path: path, dt: dt, swat: beat > 0 ? (side > 0 ? 1 : 2) : 0, stationary: !strideNeeded, lifted: asleep, carry: 0)
        p.yaw += path.yaw
        pose = p
        state = action
        x = path.center.x
        y = path.center.z * Axes.below
    }
}

final class Together {
    let cat = Kitten()
    var crossing: Bool { vault }
    var lane: Int { laneDir }
    var catFoot: Pocket.Vec { Pocket.Vec(cat.x * unit, cat.y * unit) }

    private static let gap: Double = 121.0
    private static let standDist: Double = 128.0

    private var unit: Double = 1.0
    private var left: Double = 0
    private var right: Double = 0
    private var top: Double = 0
    private var bottom: Double = 0
    private var elapsed: Double = 0
    private var cueTime: Double = 0
    private var lastVault: Double = -2
    private var rehearsal: Double = 0

    private var wanted = Pocket.Vec.zero
    private var lastInput = Pocket.Vec.zero
    private var fixedPass = Pocket.Vec.zero
    private var restPoint = Pocket.Vec.zero

    private var laneDir: Int = 1
    private var vault: Bool = false
    private var preparing: Bool = false
    private var stage: Bool = false
    private var resting: Bool = false
    private var cue: Pocket.Cue = .none
    private var scene: Pocket.Scene!
    private var landCount: Int = 0
    private var passY: Double = 0

    func start(_ actors: Pocket.Scene, _ bounds: CGRect, _ pointer: Pocket.Vec, _ demo: Bool) {
        scene = actors
        unit = actors.unit
        stage = demo
        left = Double(bounds.minX) / unit
        right = Double(bounds.maxX) / unit
        top = Double(bounds.minY) / unit
        bottom = Double(bounds.maxY) / unit
        elapsed = 0; cueTime = 0; rehearsal = 0
        lastVault = -2
        cue = .none
        vault = false; preparing = false; resting = false
        let mid = (left + right) * 0.5
        laneDir = (!stage && pointer.x / unit < left + 240.0) ? -1 : 1
        var cx = stage ? (mid - 55.0) : (pointer.x / unit - Double(laneDir) * 181.0)
        cx = Ease.bound(cx, left + (laneDir < 0 ? 201.0 : 83.0), right - (laneDir > 0 ? 201.0 : 83.0))
        let cy = stage ? (top + (bottom - top) * 0.78) : Ease.bound(pointer.y / unit + 47.0, top + 138.0, bottom - 22.0)
        cat.startTogether(cx, cy, laneDir)
        wanted = Pocket.Vec(cx + Double(laneDir) * Together.gap, cy - 7.0)
        let a = scene.actor(0)
        a.reset(wanted * unit)
        a.maxRise = 132.0
        scene.setTarget(wanted * unit)
        lastInput = pointer
    }

    func react(_ reaction: Pocket.Cue) {
        cue = reaction
        cueTime = 0
        if reaction != .nap { resting = false }
    }

    func chase() {
        rehearsal = 0.001
        resting = false
        scene.wake()
        scene.act(.pop, direction: laneDir)
    }

    func settle() {
        rehearsal = 0
        restPoint = Pocket.Vec((left + right) * 0.5 + Double(laneDir) * 57.0, top + (bottom - top) * 0.78 - 7.0)
        resting = true
    }

    func guide(_ dt: Double, _ pointer: Pocket.Vec, _ input: Bool) {
        elapsed += dt
        cueTime += dt
        let a = scene.actor(0)
        let b = a.foot * (1.0 / unit)
        let cx = cat.x
        let cy = cat.y
        if vault {
            if a.landings > landCount {
                laneDir = -laneDir
                lastVault = elapsed
                vault = false
                a.vault = false
                preparing = false
                if !stage && input {
                    wanted = Pocket.Vec(pointer.x / unit - Double(laneDir) * 61.0, pointer.y / unit + 37.0)
                    lastInput = pointer
                }
            } else {
                scene.setTarget(fixedPass * unit)
                return
            }
        }
        if stage && rehearsal > 0 {
            rehearsal += dt
            let t = rehearsal
            let mid = (left + right) * 0.5
            let run = (right - left) * 0.5 - 79.0
            if t < 1.27 { wanted = Pocket.Vec(mid + run, top + (bottom - top) * 0.765) }
            else if t < 3.65 { wanted = Pocket.Vec(mid - run, top + (bottom - top) * 0.775) }
            else if t < 5.88 { wanted = Pocket.Vec(mid + run, top + (bottom - top) * 0.74) }
            else { rehearsal = 0; settle() }
            lastInput = pointer
        } else if input && (pointer - lastInput).length > 4.0 * unit {
            resting = false
            lastInput = pointer
            var destX = pointer.x / unit
            let destY = pointer.y / unit
            if !stage { destX -= Double(laneDir) * 61.0 }
            wanted = Pocket.Vec(destX, stage ? (top + (bottom - top) * 0.77) : (destY + 37.0))
        }
        if resting { wanted = restPoint }
        var aimX = Ease.bound(wanted.x, left + 77.0, right - 77.0)
        let aimY = Ease.bound(wanted.y, top + 130.0, bottom - 30.0)
        let hasSpace = laneDir > 0 ? (cx >= left + 205.0) : (cx <= right - 205.0)
        let reverse = (aimX - cx) * Double(laneDir) < (stage ? -49.0 : -90.0)
        if !preparing && reverse && hasSpace && elapsed - lastVault > 0.7 && !resting {
            preparing = true
            passY = Ease.bound(cy - 7.0, top + 256.0, bottom - 30.0)
        }
        if preparing {
            let start = Pocket.Vec(cx + Double(laneDir) * Together.standDist, passY)
            if (start - b).length < 2.0 && a.phase == .ground && abs(cat.y - passY - 7.0) < 4.0 {
                vault = true
                a.vault = true
                fixedPass = Pocket.Vec(cx - Double(laneDir) * Together.standDist, passY)
                landCount = a.landings
                scene.setTarget(fixedPass * unit)
            } else {
                scene.setTarget(start * unit)
            }
            return
        }
        let extra = stage ? 0.0 : 18.0 * Ease.ramp(abs(aimX - b.x), 90.0, 430.0)
        let safe = cx + Double(laneDir) * (Together.gap + extra)
        if (aimX - safe) * Double(laneDir) < 0 { aimX = safe }
        scene.setTarget(Pocket.Vec(aimX, aimY) * unit)
    }

    func step(_ dt: Double) {
        guard dt.isFinite && dt > 0 else { return }
        let a = scene.actor(0)
        let b = a.foot * (1.0 / unit)
        var aimX = b.x - Double(laneDir) * Together.gap
        let want = wanted.x - Double(laneDir) * Together.gap
        let behind = (cat.x - want) * Double(laneDir)
        let noPass = laneDir > 0 ? (cat.x < left + 205.0) : (cat.x > right - 205.0)
        if !preparing && !vault && behind > 12.0 && (resting || noPass || behind < (stage ? 170.0 : 211.0)) && (b.x - cat.x) * Double(laneDir) < 139.0 {
            aimX = cat.x - Double(laneDir) * min(behind, 60.0)
        }
        if preparing || vault { aimX = cat.x }
        aimX = Ease.bound(aimX, left + (laneDir < 0 ? 202.0 : 82.0), right - (laneDir > 0 ? 202.0 : 82.0))
        let aimY = Ease.bound((preparing ? passY : b.y) + 7.0, top + 109.0, bottom - 22.0)
        cat.followFriend(dt, Pocket.Vec(aimX, aimY), b, laneDir, vault, a.rise, cueTime, cue, a.sleep > 0.65)
    }
}
