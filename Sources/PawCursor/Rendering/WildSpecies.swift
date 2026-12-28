import Foundation
import CoreGraphics

// Port of tools/animals/WildGeometry.cs, SmallBodies.cs, MilkFrog.cs & MilkSigil.cs
// (PawCursor 2.3.0, MIT). Wild companions: milk frogs, snakes, geckos, frogs, insects.
extension Cat {
    static let wDetail = 65, wEye = 66, wBlack = 67, wLight = 68, wFoot = 69, wTip = 70, wSmile = 71
    static let wSoft = 72, wFlesh = 73, wGlove = 74, wBoot = 75, wStripe = 76, wTrim = 77, wLabel = 78
    static let wWing = 79, wCover = 80, snakeEdge = 92, spiralCount = 69

    var isPearLayout: Bool { animal?.gait == .pear }
    var isLemon: Bool { animal?.layout == .lemon }
    var isShorts: Bool { animal?.layout == .shorts }

    func wildSolve() {
        // Poses are local, so the same user gesture rotates the contact points,
        // clothes and pigment axes together through a full turn.
        squish = Ease.bound(1 + (p.scale - 1) * 0.65, 0.828, 1.138)
        wide = 1 / sqrt(squish)
        let camera = isPearLayout ? Axes.camera.turn(0, -0.233, 0) : Axes.camera
        body = camera.turn(p.yaw, p.pitch, p.roll)
        center = Axes.camera.transform(p.offset) + camera.up * p.pivot
        let pear = isPearLayout
        face = body.turn(p.look.x * (pear ? 0.55 : 0.81), p.look.y - (pear ? 0.082 : 0.13), p.look.z * (pear ? 0.44 : 0.79))
        let gait = animal?.gait ?? .stride
        if pear { headSize = 0.652 }
        else if isInsect { headSize = 0.77 }
        else if gait == .slither { headSize = 0.806 }
        else if gait == .creep { headSize = 0.824 }
        else { headSize = 1.017 }
        hips = place(p.hips); chest = place(p.chest); head = place(p.head)
        let lift = p.offset.y - min(hips.dot(camera.up) - (pear ? 19 : 8),
                                    min(chest.dot(camera.up) - (pear ? 13 : 8), head.dot(camera.up) - (pear ? 10 : 12)))
        if lift > 0 {
            let d = camera.up * lift
            center += d; head += d; chest += d; hips += d
        }
        let delta = p.chest - p.hips
        length = max(1, delta.length)
        forward = delta.unit(V.Z)
        across = V.Y.cross(forward).unit(V.X)
        back = forward.cross(across).unit(V.Y)
        stand = pear ? 1 : 0
        for i in 0..<4 {
            let loc = p.foot(i)
            var pt = place(loc)
            let floor = (pear && i < 2 ? 3.32 : 1.45) + p.offset.y
            pt += camera.up * max(0, floor - pt.dot(camera.up))
            pawCenters[i] = pt; paws[i] = pt
            mounts[i] = i < 2 ? chest : hips
            knees[i] = V.mix(pt, mounts[i], 0.5)
            pawAxes[i] = body
        }
    }

    func wildBuild() {
        yarnRadius = 0
        if isPearLayout { milkFrog() } else { littleBuild() }
        garment()
        if p.stretch > 0.06 {
            yarnRadius = 9.45 * Ease.ramp(p.stretch, 0.06, 0.42)
            yarnPos = aboveFloor(place(V(0, yarnRadius + 0.2, 44)), yarnRadius)
            ball(yarnPos, Float(yarnRadius), Self.yarnPart)
        }
    }

    func wildCollar(_ pos: inout V, _ collar: inout Axes, _ r: inout Double, _ s: inout Double,
                    _ front: inout V, _ axis: inout V, _ side: inout V) {
        if isPearLayout {
            pos = V.mix(chest, head, 0.266)
            s = 0.682
            r = 15.37
        } else {
            var k = isInsect ? 0.31 : 0.37
            if animal?.gait == .slither { k = 0.29 }
            pos = V.mix(chest, head, k)
            s = isInsect ? 0.61 : 0.71
            r = isInsect ? 12.7 : animal?.gait == .slither ? 11.4 : animal?.gait == .creep ? 13.7 : 17.77
            if !isInsect {
                axis = V.mix(axis, body.up, 0.23).unit(body.up)
                side = body.side.reject(axis).unit(body.side)
                front = axis.cross(side).unit(body.nose)
                collar = Axes(side, axis, front)
            }
        }
    }

    func chain(_ start: V, _ middle: V, _ end: V, _ root: Double, _ tip: Double, _ material: Int, _ samples: Int) {
        for i in 0...samples {
            let t = Double(i) / Double(samples)
            round(V.quad(start, middle, end, t), Ease.mix(root, tip, t), material)
        }
    }

    func line3(_ a: V, _ b: V, _ radius: Double, _ code: Int) {
        let axis = (b - a).unit(body.up)
        let side = body.side.reject(axis).unit(body.up.reject(axis).unit(body.nose))
        oval((a + b) * 0.5, Axes(side, axis, axis.cross(side)), radius, (b - a).length * 0.5 + radius, radius, code)
    }

    func wildPaint(_ q: V, _ id: Int, _ shade: Double) -> UInt32 {
        guard let a = animal else { return fur }
        var c: UInt32
        switch id {
        case Self.wEye: c = iris
        case Self.wSmile, Self.wBlack: return pupil
        case Self.wLight: return Self.rgb(0xfffdf3)
        case Self.wDetail: c = patternPaint
        case Self.wFoot: c = footPaint
        case Self.wTip: c = tipPaint
        case Self.wSoft: c = bellyPaint
        case Self.wStripe: c = fur
        case Self.wTrim: c = Self.blend(patternPaint, bellyPaint, 0.58)
        case Self.wLabel: c = overlayPaint
        default: c = isPearLayout ? pearColour(q, id) : littleColour(q, id)
        }
        var k = isPearLayout ? 0.31 : 0.247
        if id == Self.wEye { k *= 0.76 }
        return Self.blend(c, shade > 0 ? Self.rgb(0xfffcdf) : a.edge, abs(shade) * k)
    }
}

// MARK: - Little bodies (snake, gecko, frog, insects)

extension Cat {
    func littleBuild() {
        switch animal?.gait ?? .stride {
        case .slither: snakeBody()
        case .creep: geckoBody()
        case .leap: frogBody()
        default: insectBody()
        }
        littleHead()
    }

    func snakeBody() {
        guard let a = animal else { return }
        let motion = Ease.limit(p.cradle.z)
        let basePoint = V.mix(hips, hips + body.side * (p.cradle.x * 8.56), motion)
        for k in 0...Self.spiralCount {
            let t = Double(k) / Double(Self.spiralCount)
            let r = 8.63 - 0.73 * Ease.ramp(t, 0, 0.39) - 6.23 * Ease.ramp(t, 0.71, 1.06)
            var q: V
            if t < 0.245 {
                let u = t / 0.245
                let jaw = head - face.nose * 3.21 - face.up * 1.4
                let ctrl = chest * 2 - (jaw + basePoint) * 0.5
                q = V.quad(jaw, ctrl, basePoint, u)
            } else {
                let u = (t - 0.245) / 0.755
                let ang = (u * 1.08 - 0.12) * Ease.tau
                let radius = 1.7 + 21.75 * Ease.ramp(u, 0, 0.38) + 7.3 * u
                let above = 2.93 * Ease.pulse(u, 0.26, 0.28) - 1.1 * Ease.ramp(u, 0.5, 0.86)
                let coil = hips + body.project(sin(ang) * radius, above, -0.868 * cos(ang) * radius)
                let trail = hips + body.project((cos(u * 8.18) * p.cradle.x - sin(u * 8.18) * p.cradle.y) * (8.56 + 1.82 * u), 0, -57.24 * u)
                let wag = (0.91 + 0.19 * p.tiltTip) * sin(beat * 4.19)
                q = V.mix(coil, trail, motion) + body.project(4.3 * wag, 2.4 * wag, 0.3) * Ease.ramp(u, 0.84, 1)
                q -= body.up * (4.56 * Ease.ramp(u, 0.76, 1))
            }
            q = aboveFloor(q, r)
            snakePath[k] = q
            if k > 0 { round(V.mix(snakePath[k - 1], q, 0.5), r + 0.018, Self.snakeEdge + k) }
            round(q, r, Self.snakeEdge + k)
        }
        var taste = Ease.window(Ease.fraction(beat / 2.75), 0.045, 0.137, 0.186, 0.312) * Ease.ramp(eyeOpen, 0.05, 0.65)
        taste = max(taste, Ease.limit(1.53 * p.mouth + max(p.slapL, p.slapR)))
        if taste > 0.045 {
            let a0 = head + face.project(0, -3.24, 15.1)
            let b0 = a0 + face.project(1.06 * taste * sin(beat * 18), -1.9 * taste, 8.3 * taste)
            line3(a0, b0, 0.778, Self.wFoot)
            for j in [-1, 1] {
                line3(b0, b0 + face.project(1.97 * Double(j), -0.62, 2.76) * taste, 0.56, Self.wFoot)
            }
        }
        _ = a
        paws[0] = head + face.project(0, -2.32, 16)
        paws[1] = paws[0]
    }

    func geckoBody() {
        guard let a = animal else { return }
        let v = (chest - hips).unit(body.nose)
        let ac = body.up.cross(v).unit(body.side) * (-1)
        let u = v.cross(ac).unit(body.up)
        let axis = Axes(ac, u, v)
        let center0 = V.mix(hips, chest, 0.43)
        oval(center0, axis, 12.42, 10.74, 20.91, Self.trunkPart)
        chain(hips, center0, chest, 10.71, 9.21, Self.trunkPart, 7)
        chain(chest, V.mix(chest, head, 0.48), head, 9.73, 9.09, Self.trunkPart, 5)
        var prev = hips
        let wave = p.cradle.x, step = p.cradle.y
        for i in 0...Self.segments {
            let t = Double(i) / Double(Self.segments)
            let phase = t * 4.57
            let wag = -(wave * cos(phase) - step * sin(phase)) * 7.5
            let shift = (1 - p.cradle.z) * 12.54 * sin(beat * 1.58 + t * 0.85)
            let r = a.fluff * (0.784 + 0.332 * sin(t * .pi * 1.61)) * (1 - 0.78 * Ease.ramp(t, 0.49, 1))
            var q = hips + body.project(t * (wag + shift), -2.4 * t + 1.68 * sin(beat * 3.12) * t * t, -a.length * t)
            q = aboveFloor(q, r)
            if i > 0 { round(V.mix(prev, q, 0.48), r, Self.tailPart + i) }
            round(q, r, Self.tailPart + i)
            prev = q
        }
        for i in 0..<4 { webFoot(i, true) }
    }

    func frogBody() {
        oval(V.mix(hips, chest, 0.43), body, 18.55, 15.87, 20.52, Self.trunkPart)
        chain(chest, V.mix(chest, head, 0.5), head, 14.72, 13.25, Self.trunkPart, 5)
        let inflate = Ease.limit(0.075 + 0.098 * sin(beat * 3.26) + p.mouth * 0.83 + p.call * 0.34 + p.earL * 0.34)
        let throat = V.mix(chest, head, 0.24) + body.nose * (7.99 + inflate * 1.78) - body.up * 2.9
        oval(throat, body, 12.19 + 1.02 * inflate, 9.27 + 3.2 * inflate, 8.7 + 4.98 * inflate, Self.wSoft)
        for i in 0..<4 { webFoot(i, false) }
    }

    func webFoot(_ i: Int, _ gecko: Bool) {
        guard let a = animal else { return }
        let n: Double = i % 2 == 0 ? 1 : -1
        let front = i < 2
        let side = body.side * n
        let start = (front ? chest : hips) + side * (gecko ? 6.86 : 10.72)
        let foot = paws[i] + body.up * 0.69
        var bend = V.mix(start, foot, 0.45)
        if !gecko && !front {
            let extended = Ease.ramp((foot - start).dot(body.nose), -14, -32)
            let thigh = V.mix(hips + side * 17.23 + body.nose * 3.5 + body.up * 0.6, bend + side * 4.1, extended)
            oval(thigh, body.turn(n * -0.183, 0.32, 0), 8.77, 9.16, 13.53, Self.legPart + i)
            let heel = V.mix(foot, thigh, 0.39) + side * 3.6 - body.nose * 8.33
            chain(thigh, heel + side * 3.45, heel, 6.32, 4.59, Self.legPart + i, 6)
            chain(heel, foot + side * 2.27, foot, 4.42, 2.97, Self.legPart + i, 5)
        } else {
            bend += side * (gecko ? 9.11 : 7.68) + body.nose * (front ? -10.34 : 8.8)
            if front && p.groom * n > 0 { bend += body.nose * (18.13 * n * p.groom) }
            chain(start, bend, foot, gecko ? 4.95 : 5.76, gecko ? 1.92 : 2.38, Self.legPart + i, 12)
        }
        let pad = gecko && a.layout == .lagoon
        let lift = Ease.ramp(p.foot(i).y, 0.38, 6.75)
        let turn = (front ? 0.586 : 1.217) * n
        let ax = body.turn(turn, pad ? -0.17 * lift : 0, 0)
        let mid = foot + ax.nose * 1.29
        oval(mid, ax, 3.97, 1.81, 3.36, Self.wFoot)
        let count = gecko || !front ? 5 : 4
        for k in 0..<count {
            let t = Double(k) - Double(count - 1) * 0.5
            let peel = pad ? 0.42 * lift * (1 - 0.166 * abs(t)) : 0
            let f = ax.turn((gecko ? 0.53 : 0.42) * t, -peel, 0)
            var tip = mid + f.nose * ((gecko ? 7.45 : 6.48) - 0.64 * abs(t))
            tip = aboveFloor(tip, pad ? 1.41 : 1.62)
            line3(mid, tip, gecko ? 0.85 : 1.03, Self.wFoot)
            if gecko && !pad {
                oval(tip, f, 0.93, 0.96, 1.5, Self.wFoot)
                line3(tip, aboveFloor(tip + f.nose * 1.99 - f.up * 1.46, 0.54), 0.53, Self.wBlack)
            } else {
                oval(tip, f, pad ? 1.34 : 1.62, 1.21, pad ? 1.97 : 1.72, Self.wFoot)
            }
        }
    }

    func insectBody() {
        let butterfly = animal?.gait == .butterfly, red = animal?.gait == .ladybird
        for k in 0..<4 { wingSize[k] = .zero }
        let flying = Ease.limit(p.cradle.z)
        let flap = sin(beat * (butterfly ? 14.62 : red ? 28.51 : 52.35))
        let flex = Ease.pulse(Ease.fraction(beat / 3.87), 0.22, 0.105)
        let raised = Ease.limit(flying + (red ? 0.105 : 0.51) * flex)
        let hull = V.mix(hips, chest, 0.145)
        let r = butterfly ? 6.32 : red ? 16.71 : 13.7
        oval(hull, body.turn(0, -0.179, 0), r, r * 0.89, butterfly ? 18.94 : 17.26, Self.trunkPart)
        round(chest, butterfly ? 8 : 11.29, Self.wStripe)
        chain(chest, chest + body.nose * 6.1 + body.up * 2.4, head, butterfly ? 6.3 : 8.9, 7, Self.wStripe, 7)
        for s in [-1, 1] {
            let side = Double(s)
            let k = side == 1 ? 0 : 1
            for i in 0..<3 {
                let pair = k + (i == 2 ? 2 : 0)
                let from = V.mix(hips, chest, 1.11 - 0.47 * Double(i)) + body.side * (side * (butterfly ? 4.65 : 7.43)) - body.up * 3.04
                var toe = paws[pair]
                if i == 1 {
                    let other = V.mix(paws[1 - k], paws[3 - k], 0.5)
                    toe = other + body.side * (side * 3.54 - 2 * (other - center).dot(body.side))
                    let support = Ease.limit(abs(p.groom) + max(p.slapL, p.slapR))
                    toe = V.mix(toe, aboveFloor(place(V(side * 16.2, 1.46, 0)), 1.46), support)
                }
                let knee = V.mix(from, toe, 0.59) + body.side * (side * (2.9 + 2.4 * raised)) + body.up * 3.41
                line3(from, knee, 1.36, Self.wFoot)
                line3(knee, toe, 1.23, Self.wFoot)
                oval(toe, body, 2.35, 1.44, 2.42, Self.wFoot)
            }
            if red {
                let open = Ease.ramp(raised, 0.04, 0.74)
                let baseWing = body.turn(-side * 0.29 * open, 0, side * 0.94 * open)
                let joint = hull + body.up * 3.44 + baseWing.side * (side * (7.52 + 6.91 * open))
                bugWing(k + 2, joint, baseWing, 10.28, 11.82, 17.74)
                if raised <= 0.23 { continue }
            }
            var fold = butterfly ? 1.015 : red ? -0.19 : 0.32
            var angle = fold + 0.28 * flex + flying * ((butterfly ? 0.585 : 0.61) * flap + (butterfly ? -0.43 : 0.14))
            if red { angle = -0.205 + flying * (0.246 + 0.308 * flap) }
            fold = 0
            let anchor = chest + body.side * (side * (red ? 7.41 : 3.62)) + body.up * (red ? 5.34 : butterfly ? 4.56 : 8.52)
            let f = body.turn(side * (butterfly ? 0.025 : 0.29), -0.12, side * angle)
            let spread = red ? Ease.ramp(raised, 0.23, 0.88) : 1
            let centerW = anchor + f.side * (side * (butterfly ? 18.62 : 12.96 * spread)) - f.nose * (butterfly ? 4.2 : 7.26)
            if butterfly {
                bugWing(k, centerW + f.nose * 4.61, f.turn(-0.355 * side, 0, 0), 20.18, 1.57, 14.75)
                bugWing(k + 2, centerW - f.nose * 13.42 - f.side * (side * 2.4), f.turn(0.46 * side, 0, 0), 15.36, 1.42, 11.81)
            } else {
                bugWing(k, centerW, f.turn(side * 0.292, 0, 0), 16.88 * spread, 1.59, 8.73 * spread)
                if !red { bugWing(k + 2, centerW - f.nose * 6.83 - f.side * (side * 4.3), f, 10.94, 1.53, 7.61) }
            }
        }
    }

    static func support(_ r: V, _ n: V) -> Double { V(n.x * r.x, n.y * r.y, n.z * r.z).length }

    func bugWing(_ i: Int, _ centerIn: V, _ rot: Axes, _ x: Double, _ y: Double, _ z: Double) {
        if x < 0.22 || z < 0.22 { return }
        var center = centerIn
        let wing = V(x, y, z), skull = V(14.4, 12.4, 12.64)
        let away = body.nose * (-1), lateral = body.side * (i % 2 == 0 ? 1 : -1)
        let delta = center - head
        var normal = away
        var best = -1000.0
        for k in 0..<8 {
            let axis: V
            if k == 0 { axis = away }
            else if k == 1 { axis = delta.unit(away) }
            else if k == 2 { axis = rot.up * (delta.dot(rot.up) > 0 ? 1 : -1) }
            else { axis = (away + lateral * (Double(k - 3) * 0.43) - body.up * 0.14).unit(away) }
            let gap = delta.dot(axis) - Self.support(skull, face.inverse(axis)) - Self.support(wing, rot.inverse(axis))
            if gap > best { normal = axis; best = gap }
            if gap > 0.66 { break }
        }
        if best < 0.66 { center += normal * (0.66 - best) }
        wings[i] = rot; hinges[i] = center; wingSize[i] = wing
        oval(center, rot, x, y, z, Self.wWing + i)
    }

    func littleHead() {
        guard let a = animal else { return }
        let frog = a.gait == .leap, snake = a.gait == .slither
        let r = frog ? 20.0 : isInsect ? 14.4 : 16.94
        let z = isInsect ? 12.64 : frog ? 14.3 : 15.64
        let y = isInsect ? 12.4 : frog ? 11.5 : 11.03
        littleWidth = r
        oval(head, face, r, y, z, Self.skullPart)
        if snake || !isInsect {
            oval(head - face.up * 2.47 + face.nose * 4, face, r * 0.91, y * 0.731, z * 0.829, Self.skullPart)
        }
        let opened = Ease.limit(p.open * (1 - 0.94 * p.happy))
        for n in [-1, 1] {
            let fn = Double(n)
            let x = fn * r * (frog ? 0.57 : isInsect ? 0.466 : 0.626)
            let h = frog ? 7.72 : isInsect ? 0.36 : 2.12
            let d = frog ? 5.53 : isInsect ? 10.9 : 11.45
            var eye = head + face.project(x, h, d)
            let f = face.turn(fn * (frog ? 0.19 : isInsect ? 0.239 : 0.469), -0.114, 0)
            if frog {
                oval(eye, f, 8.14, 8.12, 7.6, Self.skullPart)
                eye += f.nose * 6.19 + f.up * 0.247
            }
            let size = a.eye * (snake ? 0.98 : 1.02)
            if opened < 0.14 {
                for j in 0...10 {
                    let t = Double(j) / 5.0 - 1
                    let q = eye + f.project(t * size * 0.85, 0.75 - 1.35 * t * t, (frog ? 1.41 : 1.37) - t * t * 0.48)
                    round(q, 0.56, Self.wBlack)
                }
            } else {
                var ex = 0.78 * irisX, ey = 0.68 * irisY
                if p.dizzy > 0.02 {
                    ex += 1.1 * cos(beat * 15) * p.dizzy
                    ey += 1.05 * sin(beat * 15) * p.dizzy
                }
                if !frog && !isInsect { oval(eye, f, size * 1.17, size * 1.28 * opened, 1.57, Self.wSoft) }
                oval(eye + f.nose * 0.45, f, size, size * 1.08 * opened, 2.03, Self.wEye)
                let k = frog && a.layout == .tree ? 0.378 : a.gait == .creep ? 0.486 : 0.732
                let pupilAt = eye + f.project(ex - 0.225 * fn, ey * opened, 2.11)
                oval(pupilAt, f, k * size, 0.83 * size * opened, 1.04, Self.wBlack)
                if opened > 0.54 {
                    round(pupilAt + f.project(-0.84, 1.31 * opened, 0.93), 1.17, Self.wLight)
                    round(pupilAt + f.project(0.89, -1.22 * opened, 0.94), 0.537, Self.wLight)
                }
            }
            if isInsect {
                let q = 0.58 * sin(beat * 6.62 + fn)
                let root = head + face.project(fn * 6.9, 8.26, 3.87)
                let tip = root + face.project(fn * (6.76 + q), 10.85 + 0.81 * q, 3.16)
                chain(root, root + face.project(fn * 2.86, 10.21, 1.43), tip, 1.04, 0.776, Self.wTip, 12)
                round(tip, 2.11, Self.wTip)
            }
            if !isInsect {
                let front = frog ? 15.26 : 17.07
                oval(head + face.project(fn * 2.93, -0.3, front), face, 0.54, 0.608, 0.55, Self.wDetail)
            }
        }
        let smile = Ease.limit(0.44 + 0.64 * p.smile + 0.61 * p.happy)
        let opening = Ease.limit(p.mouth)
        let mid = isInsect ? -3.91 : -3.76
        let depth = isInsect ? 12.15 : frog ? 15.76 : 16.96
        let width = isInsect ? 2.95 : frog ? 7.3 : 4.14
        if opening > 0.11 {
            oval(head + face.project(0, mid, depth), face, width * 0.91, 0.53 + 2.9 * opening, 0.75, Self.wSmile)
        } else {
            for j in -8...8 {
                let t = Double(j) / 8.0
                let pt = head + face.project(width * t, mid + 1.79 * smile * t * t, depth - (frog ? 0.94 : 0.21) * t * t)
                round(pt, 0.481, Self.wSmile)
            }
        }
    }

    func littleColour(_ q: V, _ id: Int) -> UInt32 {
        guard let a = animal else { return fur }
        if id == Self.skullPart {
            let loc = face.inverse(q - head)
            let x = loc.x, y = loc.y, z = loc.z, u = abs(x)
            let frog = a.gait == .leap
            let front = Ease.ramp(z, 1, 7)
            var c = fur
            if !isInsect {
                let cheek = Ease.ramp(y, -3.46 + 0.008 * x * x, -5.87 + 0.008 * x * x)
                c = Self.blend(c, bellyPaint, cheek * Ease.ramp(z, -10, 3))
                if frog {
                    let dots = felt(Self.ellipse(u - 14.76, y + 2.34, 3.98, 1.86), 0.39)
                    c = Self.blend(c, tipPaint, dots * front)
                    let fleck = felt(Self.ellipse(u - 5.8, y - 8.2, 1.75, 1.58), 0.22)
                    c = Self.blend(c, patternPaint, fleck * 0.72 * front)
                } else {
                    let scale = Ease.ramp(y, 0.7, 6.3)
                    if a.layout == .leopard || a.layout == .corn {
                        let mark = min(Self.ellipse(u - 7.2, y - 7.88, 2.45, 1.88), Self.ellipse(u - 12.7, y - 5.75, 1.72, 2.25))
                        c = Self.blend(c, patternPaint, felt(mark, 0.36) * scale)
                    } else {
                        c = Self.blend(c, patternPaint, 0.7 * Ease.ramp(u, 10, 14) * Ease.pulse(y, 2.61, 3.73) * Ease.ramp(z, 13, 5))
                    }
                }
            } else if y < 0 && z > 0 {
                c = Self.blend(c, Self.rgb(0xff8f89), 0.617 * front * felt(Self.ellipse(u - 8.58, y + 4.66, 2.7, 1.4), 0.41))
            }
            if look.printType == .natural { return c }
            var ink = 0.0
            if look.printType == .splash { ink = felt(Self.ellipse(x - 7, y - 5.3, 4.65, 5.98), 0.23) }
            if look.printType == .cheeks { ink = felt(Self.ellipse(u - littleWidth * 0.632, y + (frog ? 1.86 : 4.26), 3.55, 1.75), 0.376) }
            if look.printType == .freckles {
                ink = felt(min(Self.ellipse(u - 4.62, y - 4.23, 1.12, 1.17),
                               min(Self.ellipse(u - 1.78, y - 5.6, 1.3, 1.46), Self.ellipse(u - 3.88, y - 7.59, 1.12, 1.09))), 0.26)
            }
            if look.printType == .saddle { ink = Ease.ramp(y, 4 + 0.024 * x * x, 6 + 0.024 * x * x) }
            if look.printType == .dapple { ink = felt(Self.ellipse(x + 4, y - 6.27, 5.85, 4.77), 0.28) }
            return Self.blend(c, overlayPaint, ink * front)
        }
        if id >= Self.snakeEdge {
            let j = id - Self.snakeEdge
            let v = q - snakePath[j]
            let h = v.dot(body.up)
            var c = fur
            let rings = a.layout != .vine
            var mark: Double
            if rings {
                mark = Ease.ramp(abs(Ease.fraction(Double(j) / (a.layout == .corn ? 9.0 : 7.85)) - 0.5), 0.215, 0.155)
            } else {
                mark = Ease.ramp(abs(Ease.fraction(Double(j) * 0.147) - 0.5), 0.23, 0.092) * Ease.pulse(h, 3.38, 4.42)
            }
            if look.printType == .ring { mark = Ease.ramp(abs(Ease.fraction(Double(j) / 8.51) - 0.5), 0.255, 0.189) }
            c = Self.blend(c, look.printType == .ring ? overlayPaint : patternPaint, mark)
            c = Self.blend(c, bellyPaint, Ease.ramp(h, -1.6, -4.49))
            return Self.blend(c, tipPaint, Ease.ramp(Double(j), 56, 64))
        }
        if id >= Self.tailPart && id <= Self.tailPart + Self.segments {
            let k = id - Self.tailPart
            let band = Ease.ramp(abs(Ease.fraction(Double(k) / 7.15) - 0.5), 0.252, 0.149)
            let col = Self.blend(fur, look.printType == .ring ? overlayPaint : patternPaint, band)
            return Self.blend(col, tipPaint, Ease.ramp(Double(k), 16, 23))
        }
        if id >= Self.wWing && id < Self.wWing + 4 {
            let k = id - Self.wWing
            let v = wings[k].inverse(q - hinges[k])
            let x = v.x / wingSize[k].x * (k % 2 == 0 ? 1 : -1), z = v.z / wingSize[k].z
            let uv = x * x + z * z
            if a.gait == .ladybird && k >= 2 {
                var spot = min(Self.ellipse(x - 0.29, z - 0.44, 0.32, 0.172),
                               min(Self.ellipse(x - 0.67, z + 0.076, 0.28, 0.18), Self.ellipse(x - 0.26, z + 0.56, 0.31, 0.189)))
                if (x + 0.653) * (x + 0.653) + z * z * 3.1 < 0.094 { spot = 0 }
                return Self.blend(bellyPaint, patternPaint, max(Ease.ramp(x, -0.54, -0.76), felt(spot, 0.18)))
            }
            if a.gait == .butterfly {
                let edge = Ease.ramp(uv, 0.55, 0.78)
                let baseCol = Self.blend(bellyPaint, fur, 0.73 * Ease.ramp(x, -0.24, -0.96))
                let veins = min(abs(z - 0.14 - 0.363 * x), abs(z + 0.144 + 0.379 * x))
                var c = Self.blend(baseCol, patternPaint, max(edge, 0.8 * Ease.ramp(veins, 0.072, 0.012)))
                if uv > 0.606 && uv < 0.886 && abs(Ease.fraction(z * 3.03) - 0.5) < 0.23 { c = Self.rgb(0xfff1cb) }
                return c
            }
            let fill = a.gait == .ladybird ? Self.rgb(0xc4e4dd) : bellyPaint
            return Self.blend(fill, Self.rgb(0xffffff), 0.16 + 0.65 * Ease.ramp(uv, 0.61, 0.96))
        }
        let pos = body.inverse(q - hips)
        let az = abs(pos.x)
        if isInsect {
            if a.gait == .bee {
                return abs(Ease.fraction((pos.z + pos.y * 0.19 + 2) * 0.0816) - 0.5) < 0.212 ? patternPaint : fur
            }
            if a.gait == .butterfly { return Ease.fraction(pos.z * 0.142) > 0.74 ? patternPaint : fur }
            return patternPaint
        }
        var speck = min(Self.ellipse(az - 5.9, pos.z - 0.8, 3.5, 3.91), Self.ellipse(az - 8.3, pos.z - 12.1, 2.63, 3.26))
        if a.gait == .leap {
            if a.layout == .tree { return Self.blend(fur, patternPaint, Ease.ramp(az, 11, 16) * Ease.ramp(pos.y, 11, 4)) }
            speck = min(speck, Self.ellipse(az - 17.83, pos.z - 2.52, 3.73, 5.46))
        }
        if look.printType == .saddle && pos.y > 3 && pos.z > -2 && pos.z < 12.4 { return overlayPaint }
        let inkSpots = felt(min(speck, Self.ellipse(az - 1.64, pos.z - 6.58, 2.21, 2.42)), 0.3) * Ease.ramp(pos.y, -2, 3)
        let col0 = Self.blend(fur, patternPaint, inkSpots)
        return Self.blend(col0, bellyPaint, Ease.ramp(pos.y, -2.83, -5.6))
    }
}
