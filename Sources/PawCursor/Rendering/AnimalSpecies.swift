import Foundation

// Placeholder hooks for species whose bodies arrive in later port phases
// (mustelids, perching birds/ducks, wild snakes/geckos/frogs/
// insects, milk frog). Homster bodies are ported in this file; remaining species still use placeholders.
extension Cat {
    var ham: HamsterShape? { animal?.ham }

    func hamsterPose() {
        guard let shape = ham else { return }
        let original = p.headCenter
        let normal = Ease.ramp(p.head.y, 23, 42) * (1 - p.tuck)
        let seated = Ease.ramp(p.hips.y, 23, 14)
        // Shorten the torso without moving a planted paw or the contact point of a swat.
        p.hips.z *= Ease.mix(1, shape.body, normal)
        p.chest.z *= Ease.mix(1, shape.body, normal)
        p.hips.y -= normal * 4.33 * (1 - seated)
        p.chest.y -= normal * (4.6 + 1.2 * seated)
        p.head.y -= normal * (9.53 - 0.52 * seated)
        p.head.z -= normal * ((1 - shape.body) * 15 - 1.42 * (1 - seated))
        if p.groom != 0 {
            let i = p.groom > 0 ? 0 : 1
            p.put(i, p.foot(i) + (p.headCenter - original) * abs(p.groom))
        }
    }

    func hamsterTail() {
        guard let a = animal, let h = ham else { return }
        if a.tail == .nub {
            let root = hips - body.nose * (h.width - 0.45 + stand * 0.42) - body.up * 1.4
            round(aboveFloor(root, a.fluff), a.fluff, Self.tailPart + Self.segments)
            return
        }
        let origin = hips - body.nose * 11
        let sideways = body.side * (0.33 * sin(beat * 3.2) + 0.22)
        for j in 0...Self.segments {
            let t = Double(j) / Double(Self.segments)
            let r = a.fluff * (1 - 0.64 * t)
            let q = origin + (sideways * t - body.nose) * (t * a.length) - body.up * (sin(t * 1.9) * 9)
            tail[j] = aboveFloor(q, r)
            round(tail[j], r, Self.tailPart + j)
        }
    }

    func hamsterTorso() {
        guard let h = ham else { return }
        let thick = h.width * (1 - 0.12 * p.tuck)
        let loft = look.long ? 1.95 * (1 - 0.45 * p.tuck) : 0
        for i in 0...6 {
            let t = Double(i) / 6.0
            let r = thick * (0.962 + 0.068 * sin(t * 4.35)) + loft * (1 - 0.53 * t)
            let q = V.mix(hips, chest, t)
            let depth = r * (0.96 + 0.024 * stand)
            let lift = q.dot(Axes.camera.up) - p.offset.y
            let low = min(r * 0.943, max(lift - 0.38, r * 0.51))
            let high = r * 0.957 + 0.45 * loft
            let half = (low + high) * 0.5
            oval(q + Axes.camera.up * (high - half), body, r, half, depth, Self.trunkPart)
        }
        round(V.mix(chest, head, 0.48), 14.86, Self.trunkPart)
        if !look.long { return }
        // A halo of locks starts inside the fur, flows along the rib cage, then hangs towards the paws.
        let up = Axes.camera.up
        let back = body.nose * (-1)
        let volume = 1 - 0.49 * p.tuck
        for n in [-1, 1] {
            let fn = Double(n)
            for j in 0..<6 {
                let u = Double(j) / 5.0
                let t = 0.84 * max(0, 1 - u * 2.18)
                let a = max(0, u - 0.42) * 2.42
                let outwards = body.side * (fn * cos(a)) + back * sin(a)
                let root = V.mix(hips, chest, t)
                let r = thick * (0.965 + 0.05 * sin(t * 4.35)) + loft
                let swish = 0.51 * sin(3.7 * beat - u * 4 + fn)
                let fall = 6.62 + 3.64 * u + 2.05 * cos(Double(j) * 3.45) + swish
                let start = root + outwards * (r * 0.71) + up * 6.26
                var end = root + outwards * (r + volume * (0.93 + 1.07 * cos(Double(j) * 3.73)))
                    + back * ((5.8 - 4.5 * u) * (1 - 0.57 * stand)) - up * (fall * volume)
                end += up * max(0, 5.92 + p.offset.y - end.dot(up))
                let axis = (start - end).unit(up)
                let lateral = axis.cross(outwards).unit(body.nose)
                let frame = Axes(lateral, axis, lateral.cross(axis))
                let mid = V.mix(start, end, 0.456) + outwards * 1.15
                let half = (end - start).length * 0.52
                oval(mid, frame, 6.94 * volume, half + 1.89, 5.32 * volume, Self.trunkPart)
                oval(V.mix(mid, end, 0.68), frame, 4.94 * volume, half * 0.55 + 1.78, 3.45 * volume, Self.trunkPart)
            }
        }
    }

    func hamsterFeet() {
        for i in 0..<4 {
            let side: Double = i % 2 == 0 ? 1 : -1
            let q = paws[i]
            let a = (i < 2 ? chest : hips) + body.side * (side * (i < 2 ? 10 : 12))
            var hinge = V.mix(a, q, 0.49) + body.side * (side * 6.75) - body.up * 4
            if i < 2 && side * p.groom > 0 { hinge = knees[i] + body.side * (side * 3) }
            if i < 2 && (q - a).length > 19 { hinge = V.mix(hinge, knees[i] + body.nose * 2, 0.72) }
            for j in 0...12 {
                let t = Double(j) / 12.0
                round(V.quad(a, hinge, q, t), (i < 2 ? 9.25 : 11.75) * (1 - t) + 3.92 * t, Self.legPart + i)
            }
            let basis = pawAxes[i]
            var paw = pawCenters[i] + basis.nose * (i < 2 ? 1.3 : 1.9)
            if i >= 2 { paw += body.side * (side * 4.19 * (1 - p.tuck)) }
            oval(paw, basis, i < 2 ? 4.95 : 5.45, 4.1, i < 2 ? 6.6 : 7.31, Self.tipPart + i)
            for k in -1...1 {
                round(paw + basis.nose * (5.35 - Double(abs(k)) * 0.6) + basis.side * (Double(k) * 2.69), 1.77, Self.buttonFootPart)
            }
        }
    }

    func snack() {
        let n = Ease.ramp(p.cradle.y, 0.54, 0.928)
        if n < 0.06 { return }
        let middle = V.mix(paws[0], paws[1], 0.5) + body.nose * 5.65 + body.up * 2.23
        let f = body.turn(0.119, -0.323, 0.16 * sin(beat * 11.43))
        oval(middle, f, 3.92 * n, 5.47 * n, 2.13 * n, Self.seedPart)
        oval(middle + f.nose * (2.04 * n), f, 1.03 * n, 4.51 * n, 0.59 * n, Self.seedLinePart)
    }

    func hamsterFace() {
        guard let a = animal else { return }
        let r = Posture.skullRadii * headSize
        oval(head, face, r.x, r.y * 1.034, r.z, Self.skullPart)
        let compact = 1 - p.tuck * 0.26
        for n in [-1, 1] {
            let fn = Double(n)
            earPair(n)
            let cheek = a.cheek * (1 - 0.51 * Ease.limit(fn * p.groom))
            let c = head + face.project(fn * 12.2, -5.6, 5.4) * headSize
            oval(c, face, (8.82 + cheek) * headSize * compact, (8.74 + 0.44 * cheek) * headSize, 11 * headSize, Self.skullPart)
            if look.long {
                let span = (1 - 0.72 * Ease.limit(fn * p.groom)) * compact
                for i in 0..<3 {
                    let fi = Double(i)
                    let y = 1.42 - fi * 2.9
                    let root = c + face.project(fn * (9.37 - 0.65 * fi - 0.59 * fi * fi), y, -0.25) * headSize
                    let brush = face.turn(fn * (0.83 - 0.06 * fi), -0.24, fn * (-0.22 - 0.105 * fi))
                    oval(root, brush, 6.82 * span, 4.36 * span, 5.05 * span, Self.skullPart)
                    oval(root + brush.side * (fn * (3.29 - 0.53 * fi) * span) - face.up * 0.91, brush,
                         4.51 * span, 2.96 * span, 3.97 * span, Self.skullPart)
                }
            }
            let pad = head + face.project(fn * 2.83, -5.76, 15.26) * headSize
            oval(pad, face, 5.12 * headSize, 4.69 * headSize, (3.49 + a.nose * 0.46) * headSize, Self.skullPart)
        }
        let pulse = 0.28 * sin(beat * 22) * Ease.ramp(p.open, 0.15, 0.9)
        let tip = head + face.project(0, -3.14 + pulse, 18.79 + a.nose * 0.46) * headSize
        oval(tip, face, 2.24 * headSize, 1.56 * headSize, 1.66 * headSize, Self.nosePinkPart)
    }

    func felt(_ d: Double, _ width: Double) -> Double {
        return Ease.ramp(d, 1.0 + width, 1.0 - width)
    }

    func hamsterBodyInk(_ q: V) -> UInt32 {
        guard let a = animal, let h = ham else { return fur }
        let d = q - hips
        let t = d.dot(bodyFwd) * invLen
        let x = d.dot(bodyAcr)
        let hh = d.dot(brow)
        let side = abs(x)
        let edge = look.long ? 1.32 : 1.0
        let border = -3.58 + (h.spine >= 3 ? 3.25 : 2.09) * cos(t * 8.21 + 0.6)
        let feather = 3.21 * edge
        let grad = Ease.ramp(hh, border - feather, border + feather)
        var c = Self.blend(muzzle, fur, grad)
        if h.spine > 0 { c = Self.blend(c, stripe, 0.235 * Ease.pulse(hh, border + 2.83, 4.05 * edge)) }
        switch a.stock {
        case .belt:
            let belt = abs(t - 0.455 + 0.046 * sin(0.24 * x) + 0.002 * hh)
            c = Self.blend(c, muzzle, Ease.ramp(belt, 0.341, 0.154))
        case .dapple, .splash:
            // Soft asymmetric saddle and shoulder spots defined in 3D.
            let back = Self.ellipse(t - 0.06 + 0.005 * hh, hh - 11.2, 0.543, 15.7) + (x - 9) * (x - 9) / 487
            let left = Self.ellipse(t - 0.74 + 0.005 * x, hh - 5.8, 0.412, 12.2) + (x + 13) * (x + 13) / 346
            let cap = Self.ellipse(t - 0.76, hh - 15, 0.223, 8.5) + (x - 12.3) * (x - 12.3) / 157
            let ink = felt(min(back, min(left, cap)), 0.369 * edge)
            c = Self.blend(c, stripe, ink * 0.95)
        case .pearl:
            c = Self.blend(c, stripe, 0.115 * Ease.pulse(t, 0.38, 0.6) * Ease.ramp(hh, -1, 5))
        default: break
        }
        if h.spine > 0 && hh > 1 && a.stock != .solid {
            let w = h.spine * (0.93 + 0.12 * Ease.pulse(t, 0.43, 0.65))
            let mask = Ease.ramp(side, w + 2.05 * edge, w * 0.38) * Ease.ramp(hh, 1, 8)
            c = Self.blend(c, stripe, mask * (a.stock == .pearl ? 0.41 : 0.92))
        }
        if look.printType == .belt {
            c = Self.blend(c, overlayPaint, Ease.ramp(abs(t - 0.51 + 0.003 * hh), 0.407, 0.213))
        }
        if look.printType == .dapple {
            let ea = Self.ellipse(t - 0.24, hh - 6, 0.334, 9.86) + (x + 15) * (x + 15) / 221
            let eb = Self.ellipse(t - 0.76, hh - 9, 0.34, 11.33) + (x - 13) * (x - 13) / 237
            c = Self.blend(c, overlayPaint, felt(min(ea, eb), 0.46 * edge))
        }
        return c
    }

    func hamsterMask(_ x: Double, _ y: Double, _ z: Double) -> UInt32 {
        guard let a = animal, let h = ham else { return fur }
        let u = abs(x)
        let isBrow = a.stock == .brows
        let spot = a.stock == .splash
        let edge = look.long ? 1.27 : 1.0
        var c = fur
        if h.spine > 0 && y > 1 && a.stock != .solid {
            let w = h.spine * (0.5 + 0.56 * Ease.ramp(y, 3, 12))
            c = Self.blend(c, stripe, Ease.ramp(u, w + 1.93 * edge, w * 0.36) * Ease.ramp(y, 1, 10) * (a.stock == .pearl ? 0.39 : 0.9))
        }
        let front = Ease.ramp(z, -5.45, 6.37)
        if front <= 0 { return c }
        // A single curved mask runs under both eyes and around the nose.
        let cheeks = -5.46 + 0.176 * u + 3.8 * Ease.ramp(u, 10, 2)
        let chin = Ease.ramp(y, cheeks + 2.18 * edge, cheeks - 1.86 * edge)
        c = Self.blend(c, muzzle, chin * front)
        if a.stock == .solid || a.stock == .pearl {
            c = Self.blend(c, stripe, 0.216 * Ease.ramp(u, 15.4, 20.4) * Ease.ramp(y, -2, 2) * front)
        } else if spot || a.stock == .dapple {
            let ea = Self.ellipse(x + 10.18 + 0.235 * y, y - 5.4, 9.86, 11.75)
            let eb = Self.ellipse(x - 11.37 + 0.17 * y, y - 11, 7, 6.9)
            let flank = Ease.ramp(z, -2.36, 8.2)
            let paint = felt(min(ea, eb), 0.369 * edge) * flank
            c = Self.blend(c, stripe, 0.935 * paint)
        } else if a.stock == .whiteface {
            c = Self.blend(c, muzzle, Ease.ramp(z, -0.5, 8.82))
        } else if h.size == .large {
            let line = abs(u - 17.2 - y * 0.43)
            c = Self.blend(c, stripe, 0.54 * Ease.ramp(line, 3.74, 0.32) * Ease.window(y, -6.3, -4.1, 1.1, 5.4) * front)
        }
        if isBrow || (spot && h.size == .small) {
            c = Self.blend(c, muzzle, felt(Self.ellipse(u - 9.5, y - 8.05 + 0.137 * (u - 9.5), 5.69, 2.85), 0.73) * front)
        }
        if look.printType == .brows {
            c = Self.blend(c, overlayPaint, felt(Self.ellipse(u - 9.52, y - 8.12 + 0.165 * (u - 9.52), 6.5, 3.51), 0.62) * front)
        }
        if look.printType == .dapple {
            c = Self.blend(c, overlayPaint, felt(Self.ellipse(x + 10, y - 6.7, 8.5, 8.5), 0.44 * edge) * front)
        }
        if look.printType == .belt {
            c = Self.blend(c, overlayPaint, felt(Self.ellipse(x, y - 10.2, 2.85, 5.04), 0.671) * front)
        }
        if y < -1.3 && z > 1.5 {
            c = Self.blend(c, peach, (0.43 + p.blush * 0.35) * front * Ease.ramp(Self.ellipse(u - 14, y + 5.41, 4.13, 2.32), 1.57, 0.06))
        }
        return c
    }

    func mustelidBody() {
        drawSpine()
        for n in 0..<4 { drawLeg(n) }
        faceParts()
    }
    func mustelidMask(_ x: Double, _ y: Double, _ z: Double) -> UInt32 { return fur }
    func mustelidBodyInk(_ q: V) -> UInt32 { return fur }

    func perchBody() {
        furTail()
        drawSpine()
        for n in 0..<4 { drawLeg(n) }
    }
    func perchFace() { faceParts() }
    func perchMask(_ x: Double, _ y: Double, _ z: Double) -> UInt32 { return fur }
    func perchInk(_ q: V, _ id: Int, _ light: Double) -> UInt32 { return velvet(fur, light) }

    func duckBody() {
        furTail()
        drawSpine()
        for n in 0..<4 { drawLeg(n) }
    }
    func duckFace() { faceParts() }
    func duckMask(_ x: Double, _ y: Double, _ z: Double) -> UInt32 { return fur }
    func duckTorsoInk(_ q: V) -> UInt32 { return fur }
    func duckLimbInk(_ id: Int, _ q: V) -> UInt32 { return fur }
    func duckBillInk(_ q: V) -> UInt32 { return footPaint }

    func wildSolve() {}
    func wildBuild() {}
    func wildCollar(_ center: inout V, _ collar: inout Axes, _ width: inout Double, _ r: inout Double) {}
    func wildPaint(_ q: V, _ id: Int, _ shade: Double) -> UInt32 { return velvet(fur, shade) }
}