import Foundation

// Port of tools/animals/Geometry.cs + JointClearance.cs (PawCursor 2.3, MIT).
// All geometry is written to Cat's ordinary depth and part buffers.
extension Cat {
    var isBird: Bool { animal?.gait == .waddle }
    var isMustelid: Bool { animal?.group == "mustelid" }
    var isWild: Bool { animal?.muzzle == .smooth }
    var isPear: Bool { animal?.gait == .pear }
    var isInsect: Bool { animal?.gait == .bee || animal?.gait == .butterfly || animal?.gait == .ladybird }
    var isHam: Bool { animal?.ham != nil }

    func shapePose() {
        guard let a = animal else { return }
        // Never move a support point merely to change a body's proportions.
        // Scale torso height away from the bearing feet, keep wrist targets.
        let wake = Ease.ramp(p.head.y, 29.0, 48.0) * (1.0 - p.tuck)
        let down = a.drop * wake
        p.hips.y -= down * Ease.ramp(p.hips.y, 13.0, 23.0)
        p.chest.y -= down * 0.94
        p.head.y -= down
        if p.groom != 0 {
            let i = p.groom > 0 ? 0 : 1
            var f = p.foot(i)
            f.y -= down * abs(p.groom)
            p.put(i, f)
        }
        if a.ham != nil { hamsterPose() }
        if a.tail == .plume {
            let raised = Ease.ramp(p.tailRise, 0.13, 0.92)
            p.tailRise -= 0.62 * raised * (1.0 - p.tuck)
            p.bend *= 0.68
            p.tailSide += 0.19 * raised
            p.hook *= 0.84
            p.tiltTip *= 0.59
        }
    }

    func corkscrew() {
        guard let a = animal else { return }
        // A curled tail starts just above the pelvis even in a sitting pose.
        // The free end spirals towards one flank. Keep the sleeping wrap.
        let w = Ease.ramp(p.head.y, 28.0, 45.0) * (1.0 - p.tuck)
        if w <= 0 { return }
        let sway = a.wag * (0.16 * sin(beat * 8.5) + 0.09 * sin(beat * 5.3))
        let away = body.transform(across.cross(V.Y)) * (-1)
        let side = body.transform(across)
        let turn = 0.41 + 0.49 * stand + sway
        let outwards = away * cos(turn) + side * sin(turn)
        let root = hips + away * 10.7 + side * (stand * 5.9) + body.up * 2.25
        let bend = 4.16 + 0.26 * sin(beat * 3.4)
        let r = a.length / bend
        for i in 0...Self.segments {
            let t = Double(i) / Double(Self.segments)
            let angle = bend * t - 0.14
            let q = root + outwards * (r * (sin(angle) + 0.13954))
                + body.up * (r * (0.990216 - cos(angle))) + side * (t * t * 7.0)
            tail[i] = V.mix(tail[i], q, w)
        }
    }

    func furTail() {
        guard let a = animal else { return }
        if a.ham != nil {
            hamsterTail()
            return
        }
        if a.tail == .none { return }
        if a.tail == .bob {
            var q = hips - body.nose * (14.0 + 3.0 * stand) + body.up * (4.0 + 1.65 * p.tailRise)
            q += Axes.camera.up * max(0, a.fluff - q.dot(Axes.camera.up))
            round(q, a.fluff, Self.tailPart + Self.segments)
            return
        }
        if a.tail == .curl { corkscrew() }
        // Arc-length based pigments share the same taper on a curved tail.
        for j in 0...Self.segments {
            let t = Double(j) / Double(Self.segments)
            let form: Double
            if a.tail == .curl {
                form = 0.58 + 0.42 * Ease.window(t, -0.1, 0.38, 0.71, 1.04) - 0.18 * t
            } else {
                form = 0.28 + 0.72 * pow(max(0, sin(.pi * t)), 0.67)
            }
            let r = a.fluff * form
            let dy = p.offset.y + r - tail[j].dot(Axes.camera.up)
            if dy > 0 { tail[j] += Axes.camera.up * (dy * Ease.limit(p.ground)) }
            round(tail[j], r, Self.tailPart + j)
        }
    }

    func earPair(_ side: Int) {
        guard let a = animal else { return }
        let shape = a.ears
        if shape == .none || shape == .tuft { return }
        let fs = Double(side)
        var spread = side > 0 ? p.spreadL : p.spreadR
        var fold = side > 0 ? p.earL : p.earR
        let rest = Ease.ramp(p.head.y, 38.0, 22.0)
        var baseX: Double = shape == .long ? 8.6 : shape == .lop ? 15.4 : shape == .round ? 14.0 : 12.2
        var baseY: Double = shape == .long ? 10.5 : shape == .lop ? 10.0 : 9.0
        if a.ham != nil {
            baseX = 14.6
            baseY = 10.34
        }
        var part = a.spread + spread * 0.78
        if shape == .long {
            fold += rest * 0.86 + 0.16 + 0.07 * sin(beat * 3.0 + fs * 0.43)
            part += 0.36 * p.tuck + rest * 0.19
        }
        if shape == .lop {
            part = 2.85 - part * 0.8 + 0.09 * sin(beat * 3.4 + 0.4 * fs)
            baseX = 17.0
            baseY = 11.5
            fold = 0.03 + 0.22 * fold + 0.14 * rest
        }
        let compact = 1.0 - 0.29 * p.tuck
        earScale = headSize * (1.0 - (shape == .long ? 0.74 : 0.58) * p.tuck)
        var axis = face.turn(0.0, -fold, -fs * part)
        let center = head + face.project(fs * baseX, baseY, shape == .lop ? 3.0 : -1.8) * headSize * compact
        // Once the head rests sideways long ears bend along the floor.
        // Rotate the ear frame, including its markings, as a single unit.
        if shape == .long || shape == .lop || shape == .point {
            let sky = Axes.camera.up
            let margin = shape == .point ? 3.1 : 6.5
            let gap = center.dot(sky) - p.offset.y
            let lower = Ease.bound((margin * earScale - gap) / (a.ear * 1.1 * earScale), -1.0, 0.7)
            let slope = axis.up.dot(sky)
            if slope < lower {
                let flatDir = axis.up.reject(sky).unit((face.nose * (-1)).reject(sky).unit(face.side))
                let upDir = flatDir * sqrt(max(0, 1.0 - lower * lower)) + sky * lower
                let newSide = axis.side.reject(upDir).unit(axis.nose.cross(upDir).unit(axis.side))
                axis = Axes(newSide, upDir, upDir.cross(newSide).unit(axis.nose))
            }
        }
        let k = side > 0 ? 1 : 0
        earOrigin[k] = center
        earBasis[k] = axis
        let id = side > 0 ? Self.earLeftPart : Self.earRightPart
        let radius = a.ear
        let scale = earScale
        if shape == .point {
            for i in 0...17 {
                let t = Double(i) / 17.0
                let r = (8.85 - 7.45 * pow(t, 1.33)) * scale
                let q = center + axis.project(-fs * t * 1.65, radius * t, -(1.3 + fold) * t * t) * scale
                oval(q, axis, r, 2.8 * scale, r * 0.66 + 1.02 * scale, id)
            }
        } else if shape == .round {
            oval(center + axis.up * (radius * 0.41 * scale), axis,
                 (a.ham != nil ? 0.83 * radius : 8.3) * scale, radius * 0.83 * scale, 4.8 * scale, id)
        } else {
            let width: Double = shape == .long ? 6.35 : 7.65
            oval(center + axis.up * (radius * 0.47 * scale), axis,
                 width * scale, radius * 0.65 * scale, 4.9 * scale, id)
        }
    }

    func faceParts() {
        guard let a = animal else { return }
        let skull = Posture.skullRadii * headSize
        oval(head, face, skull.x, skull.y, skull.z, Self.skullPart)
        var sign = -1
        while sign <= 1 {
            earPair(sign)
            let fold = Ease.limit(p.groom * Double(sign) + p.tuck * 0.7)
            let f = a.cheek * (1.0 - fold)
            if f > 0.08 {
                let root = head + face.project(Double(sign) * 14.6, -4.6, 2.8) * headSize
                oval(root, face, (5.35 + f) * headSize, 7.4 * headSize, 9.3 * headSize, Self.skullPart)
                if a.muzzle == .point {
                    for j in 0...7 {
                        let t = Double(j) / 7.0
                        let feather = root + face.project(
                            Double(sign) * (3.7 + f * 1.95) * t, 2.8 * t, -1.2 * t
                        ) * headSize
                        round(feather, headSize * (4.8 - 3.9 * t) * (1.0 - 0.42 * fold), Self.skullPart)
                    }
                }
            }
            sign += 2
        }
        if isBird {
            let open = Ease.limit(p.mouth)
            let tip = head + face.project(0.0, -3.8, 16.25) * headSize
            oval(tip + face.up * 0.6, face, 4.7 * headSize, 2.15 * headSize, a.nose * headSize, Self.beakPart)
            oval(tip - face.up * (1.1 + 2.5 * open), face, 3.65 * headSize, 1.65 * headSize, a.nose * 0.81 * headSize, Self.beakPart)
            if open > 0.13 {
                oval(tip - face.up * (0.48 + open * 1.2), face, 3.0, 1.5 * open, a.nose * 0.73, Self.tonguePart)
            }
            if a.ears == .tuft {
                for n in 0..<3 {
                    let fn = Double(n)
                    let root = head + face.project((fn - 1.0) * 3.1, 15.3, -0.7) * headSize
                    let basis = face.turn(0.0, -0.46 + p.earL, 0.52 - 0.46 * fn)
                    oval(root + basis.up * (2.1 - fn * 0.61), basis, 2.44, a.ear - fn * 1.1, 2.6, Self.skullPart)
                }
            }
        } else {
            let r = a.nose
            let w: Double = a.muzzle == .split ? 3.95 : 5.2
            for sd in [-1, 1] {
                let q = head + face.project(Double(sd) * w * 0.5, -4.85, 14.85) * headSize
                oval(q, face, w * headSize, 4.12 * headSize, (2.4 + r * 0.73) * headSize, Self.skullPart)
            }
        }
    }

    func flippers() {
        // The upper arm follows the shoulder. Lower tips can reach a target
        // in front of the face during a wipe or land on the swat beat.
        for i in 0..<2 {
            let s: Double = i == 0 ? 1.0 : -1.0
            let root = chest + body.side * (13.5 * s) - body.up * 1.8
            let tip = paws[i]
            let stretch = (tip - root).length
            let wipe = Ease.limit(s * p.groom)
            var mid = V.mix(root, tip, 0.45) + body.side * (s * (5.0 + Ease.ramp(stretch, 19.0, 35.0) * 4.4 + wipe * 4.0))
            mid += body.nose * (8.0 * wipe) - body.up * (6.0 * wipe)
            for n in 0...15 {
                let u = Double(n) / 15.0
                round(V.quad(root, mid, tip, u), 6.7 - 3.3 * u * u, Self.legPart + i)
            }
            var foot = paws[i + 2] + body.nose * 3.9
            let h = foot.dot(Axes.camera.up)
            foot -= Axes.camera.up * min(1.3, max(0.0, h - p.offset.y - 3.55))
            pawCenters[i + 2] = foot
            oval(foot, body, 7.9, 3.72, 9.2, Self.tipPart + i + 2)
            round(V.mix(foot, hips, 0.39), 6.9, Self.legPart + i + 2)
        }
    }

    func aboveFloor(_ q: V, _ radius: Double) -> V {
        return q + Axes.camera.up * max(0.0, p.offset.y + radius - q.dot(Axes.camera.up)) * Ease.limit(p.ground)
    }

    func garment() {
        if look.hat != .none { headwear() }
        if look.collar == .none { return }
        guard let a = animal else { return }
        let shrink = (1.0 - 0.36 * p.tuck) * (1.0 - 0.09 * Ease.limit(p.groom * p.groom))
        let bell = look.collar == .bell
        let axis = (head - chest).unit(body.up)
        let acrossDir = body.side.reject(axis).unit(body.side)
        let front = axis.cross(acrossDir).unit(body.nose)
        var center = V.mix(chest, head, isBird ? 0.20 : 0.295)
        var collar = Axes(acrossDir, axis, front)
        var r: Double = (isBird ? 19.35
            : a.ham != nil ? max(18.7, a.ham!.width + 0.87 + (a.plush ? 1.6 : 0.0))
            : coat == Self.cameo ? 21.0 : 19.1) * shrink
        if isMustelid { r = (a.kind == "ferret" ? 13.9 : 12.85) * shrink }
        var width = r
        if isWild {
            wildCollar(&center, &collar, &width, &r)
        }
        let bow = look.collar == .bow
        oval(center, collar, width, (bell || bow ? 3.35 : 5.55) * shrink, width, Self.clothPart)
        var knot = aboveFloor(center + front * (width + 0.75) - axis * 2.2, 4.0)
        if bow {
            bowTie(knot + front * 0.7, collar, shrink, false)
        } else if look.collar == .bandana {
            for j in 0...10 {
                let t = Double(j) * 0.1
                let pnt = aboveFloor(knot + (front * (1.2 * t + 2.3 * sin(t * .pi)) - axis * (t * 10.0)) * shrink, 2.7)
                oval(pnt, collar, (13.0 - 11.0 * t) * shrink, 2.6 * shrink, 2.2 * shrink,
                     j == 7 || j == 8 ? Self.trimPart : Self.clothPart)
            }
        } else if bell {
            let ball = aboveFloor(knot - axis * 1.05, 3.65 * shrink)
            round(ball, 3.65 * shrink, Self.charmPart)
            round(ball + (axis * 0.82 + front * 2.94 - acrossDir * 1.2) * shrink, 0.89 * shrink, Self.trimPart)
        } else {
            knot = center + (front * 0.875 + acrossDir * 0.52) * width - axis * 1.2
            knot = aboveFloor(knot, 4.47 * shrink)
            round(knot, 4.47 * shrink, Self.trimPart)
            for i in 0...10 {
                let t = Double(i) / 10.0
                var pnt = knot + (acrossDir * (4.75 + 1.7 * sin(beat * 3.1)) + front * (isBird ? 2.46 : 4.88) - axis * 12.3) * shrink * t
                pnt += front * ((isBird ? 0.5 : 1.5) * sin(t * .pi) * shrink)
                oval(aboveFloor(pnt, 2.4 * shrink), collar, 3.56 * shrink, 2.3 * shrink, 1.81 * shrink,
                     i >= 6 && i <= 7 ? Self.trimPart : Self.clothPart)
            }
        }
    }

    func bowTie(_ c: V, _ a: Axes, _ s: Double, _ onHead: Bool) {
        let fill = onHead ? Self.hatClothPart : Self.clothPart
        let light = onHead ? Self.hatTrimPart : Self.trimPart
        for n in [-1, 1] {
            let fn = Double(n)
            oval(c + a.side * (6.25 * s * fn), a.turn(0.0, 0.0, 0.14 * fn), 5.74 * s, 5.75 * s, 3.15 * s, fill)
            oval(c + a.side * (5.65 * s * fn) + a.nose * (2.63 * s), a.turn(0.0, 0.0, 0.27 * fn),
                 2.8 * s, 1.36 * s, 0.95 * s, onHead ? Self.hatDarkPart : Self.neckDarkPart)
            oval(c + a.side * (8.88 * s * fn) + a.nose * (2.0 * s) + a.up * (2.4 * s), a, 1.35 * s, 1.1 * s, 0.96 * s, light)
        }
        round(c + a.nose * (1.75 * s), 3.81 * s, light)
    }

    func headwear() {
        let small = (1.0 - 0.43 * p.tuck) * headSize
        let listen = 0.12 * p.spreadL - 0.13 * p.spreadR
        if look.hat == .leaf {
            let f = face.turn(0.0, -0.28, 0.45 + listen + 0.09 * sin(beat * 4.0))
            let sprout = head + face.up * (16.25 * headSize) + face.nose * (6.4 * (isWild ? headSize : 1.0))
            round(sprout, 2.56 * small, Self.hatDarkPart)
            oval(sprout + f.side * (3.3 * small) + f.up * (1.35 * small), f, 5.56 * small, 2.65 * small, 2.72 * small, Self.hatClothPart)
            let l = f.turn(0.0, 0.0, -1.06)
            oval(sprout - l.side * (3.15 * small) + l.up * (1.25 * small), l, 4.64 * small, 2.42 * small, 2.4 * small, Self.hatTrimPart)
            return
        }
        if look.hat == .ribbon {
            let f = face.turn(0.34, 0.16, -0.36 + listen)
            bowTie(head + face.project(10.6, 13.88, 9.3) * headSize, f, 0.76 * small, true)
            return
        }
        let longEar = animal?.ears == .long
        let beret = look.hat == .beret
        let size = small * (longEar ? 0.77 : (isBird ? 1.12 : 0.94))
        let brim = face.turn(-0.16, 0.16, beret ? 0.235 + listen : 0.035 + listen)
        let center = head + face.project(beret ? -2.2 : 0.0, 15.9, longEar ? 7.7 : 4.4) * headSize
        if beret {
            oval(center, brim, 11.0 * size, 2.9 * size, 9.14 * size, Self.hatDarkPart)
            oval(center + brim.up * (3.25 * size) - brim.side * (1.48 * size), brim,
                 13.18 * size, 5.95 * size, 10.94 * size, Self.hatClothPart)
            round(center + brim.up * (9.11 * size) - brim.side * (2.06 * size), 1.85 * size, Self.hatDarkPart)
            oval(center + brim.up * (3.8 * size) - brim.side * (5.8 * size) + brim.nose * (9.54 * size), brim,
                 1.92 * size, 1.86 * size, 1.3 * size, Self.hatLightPart)
        } else {
            let top = center + brim.up * (5.2 * size)
            oval(top, brim, 9.95 * size, 9.6 * size, 9.38 * size, Self.hatClothPart)
            oval(center + brim.up * (2.0 * size), brim, 11.98 * size, 4.04 * size, 11.3 * size, Self.hatTrimPart)
            oval(center + brim.up * (2.25 * size) + brim.nose * (10.8 * size), brim,
                 2.78 * size, 2.35 * size, 0.85 * size, Self.hatClothPart)
            round(top + brim.up * (9.85 * size) + brim.side * (1.84 * size + 0.67 * sin(beat * 4.0)), 4.64 * size, Self.hatLightPart)
        }
    }

    func buildAnimal() {
        guard let a = animal else { return }
        if isWild {
            wildBuild()
            return
        }
        if isMustelid {
            mustelidBody()
            return
        }
        if !isPercher { furTail() }
        if a.ham != nil {
            hamsterTorso()
            hamsterFeet()
            snack()
        } else if isPercher {
            perchBody()
        } else if a.kind == "duck" {
            duckBody()
        } else if isBird {
            let belly = V.mix(hips, chest, 0.42)
            oval(belly, body, 20.0, 21.9, 18.15, Self.trunkPart)
            round(hips, 17.6, Self.trunkPart)
            round(chest, 16.9, Self.trunkPart)
            round(V.mix(chest, head, 0.48), 14.4, Self.trunkPart)
            flippers()
        } else {
            drawSpine()
            for n in 0..<4 { drawLeg(n) }
        }
        garment()
        if a.ham != nil {
            hamsterFace()
        } else if isPercher {
            perchFace()
        } else if a.kind == "duck" {
            duckFace()
        } else {
            faceParts()
        }
        yarnRadius = 0
        if p.stretch > 0.06 {
            yarnRadius = 10.2 * Ease.ramp(p.stretch, 0.06, 0.42)
            yarnPos = place(V(0, yarnRadius + 0.2, 43.2))
            yarnPos += Axes.camera.up * max(0.0, yarnRadius - yarnPos.dot(Axes.camera.up) + p.offset.y)
            ball(yarnPos, Float(yarnRadius), Self.yarnPart)
        }
    }

    // MARK: - JointClearance.cs

    static func eggDistance(_ point: V, _ size: V) -> Double {
        return sqrt(point.x * point.x / (size.x * size.x) + point.y * point.y / (size.y * size.y)
            + point.z * point.z / (size.z * size.z))
    }

    static func fromShell(_ local: V, _ size: V, _ direction: V, _ target: Double) -> V {
        let pos = V(local.x / size.x, local.y / size.y, local.z / size.z)
        let missing = target * target - pos.dot(pos)
        if missing <= 0 { return V.zero }
        let v = V(direction.x / size.x, direction.y / size.y, direction.z / size.z)
        let a = v.dot(v)
        let b = v.dot(pos)
        if a < 0.00000001 { return V.zero }
        return direction * ((sqrt(b * b + a * missing) - b) / a)
    }

    // A moving wrist may cross a cheek even with safe key poses. Project it
    // along the moving contact normal.
    func cheekClearance(_ i: Int) {
        let radii = Posture.skullRadii * headSize
        let point = face.inverse(pawCenters[i] - head)
        let side = body.side * (i % 2 == 0 ? 1.0 : -1.0)
        let up = Axes.camera.up
        let reach: Double = isHam ? 1.158 : 1.181
        if Self.eggDistance(point, radii) < reach {
            var n = (pawCenters[i] - head).unit(side)
            if i >= 2 {
                let kick = Ease.ramp(p.foot(i).y, 5.0, 20.0)
                n = V.mix(n, side, kick * 0.91)
            }
            let support = 1.0 - Ease.ramp(p.foot(i).y, 0.0, 6.0)
            n -= up * (min(0.0, n.dot(up)) * support)
            n = (n + side * 0.085).unit(side)
            let change = face.transform(Self.fromShell(point, radii, face.inverse(n), reach))
            paws[i] += change
            pawCenters[i] += change
            knees[i] += change * 0.49
        }
        if i < 2 {
            let elbow = face.inverse(knees[i] - head)
            let dir = (elbow + face.inverse(side * 6.0)).unit(V.Y * (-1))
            knees[i] += face.transform(Self.fromShell(elbow, radii, dir, 1.075))
        }
    }
}