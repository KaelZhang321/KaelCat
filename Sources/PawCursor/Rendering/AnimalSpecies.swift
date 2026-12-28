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

    var mustelidPad: V { V(4.05, 3.47, 5.68) * (isFerret ? 1 : 0.94) }

    func mustelidBody() {
        guard let a = animal else { return }
        isFerret = a.kind == "ferret"
        let r = isFerret ? 11.85 : 10.83
        let w = Ease.bound(sqrt(40 / max(26, a.length)), 0.91, 1.13)
        // The lumbar arc is transported between the two grounded girdles.
        let bow = V.mix(hips, chest, 0.47) + body.transform(back) * (p.cradle.y * 2.0)
            + body.transform(across) * (2 * p.cradle.x)
        for i in 0...21 {
            let t = Double(i) / 21.0
            let scale = 1.055 - 0.143 * sin(.pi * t) - 0.085 * t
            let width = r * w * scale
            round(aboveFloor(V.quad(hips, bow, chest, t), width), width, Self.trunkPart)
        }
        for i in 0..<4 { mustelidLeg(i) }
        mustelidChin()
        // The neck follows the forward reach with its own, delayed flexion.
        let neck = V.mix(chest, head, 0.47) - body.nose * 2.13
        for i in 1..<10 {
            let t = Double(i) / 10.0
            let radius = r * Ease.mix(0.98 * w, 0.79, Ease.smooth(t))
            round(aboveFloor(V.quad(chest, neck, head, t), radius), radius, Self.trunkPart)
        }
        mustelidBrush()
        garment()
        // Skull, cheek, lip and muzzle are all in the moving face frame.
        let skull = Posture.skullRadii * headSize
        oval(head, face, skull.x, skull.y, skull.z, Self.skullPart)
        for n in [-1, 1] {
            let fn = Double(n)
            earPair(n)
            let tuft = a.cheek * (1 - Ease.limit(fn * p.groom))
            let cheek = head + face.project(fn * 13.26, -4.14, 4.18) * headSize
            oval(cheek, face, (6.5 + tuft) * headSize, 7.36 * headSize, 8.5 * headSize, Self.skullPart)
            let muzzleRoot = head + face.project(fn * 2.37, -4.34, 15.52) * headSize
            oval(muzzleRoot, face, (isFerret ? 5.96 : 5.34) * headSize, 4.62 * headSize,
                 (2.47 + a.nose) * headSize, Self.skullPart)
        }
        if isFerret {
            let nose = head + face.project(0, -2.74, 17.85 + a.nose) * headSize
            oval(nose, face, 2.83 * headSize, 1.66 * headSize, 1.48 * headSize, Self.nosePinkPart)
        }
        yarnRadius = 0
        if p.stretch > 0.06 {
            yarnRadius = 10.2 * Ease.ramp(p.stretch, 0.06, 0.42)
            yarnPos = aboveFloor(place(V(0, yarnRadius + 0.2, 43.2)), yarnRadius)
            ball(yarnPos, Float(yarnRadius), Self.yarnPart)
        }
    }

    func mustelidChin() {
        // Reserve a plane between each rising pad and the chin.
        var lift = 0.0
        let r = Posture.skullRadii * headSize
        let s = mustelidPad
        for i in 0..<2 {
            let g = i == 0 ? p.groom : -p.groom
            if g > 0 { continue }
            let d = head - pawCenters[i]
            if d.squared > 26 * 26 { continue }
            let n = d.unit(Axes.camera.up)
            let up = n.dot(Axes.camera.up)
            if up < 0.45 { continue }
            let u = face.inverse(n), v = pawAxes[i].inverse(n)
            let skull = V(r.x * u.x, r.y * u.y, r.z * u.z).length
            let pad = V(s.x * v.x, s.y * v.y, s.z * v.z).length
            lift = max(lift, (skull + pad + 0.18 - d.length) / up)
        }
        head += Axes.camera.up * lift
    }

    func mustelidLeg(_ i: Int) {
        let n: Double = i % 2 == 0 ? 1 : -1
        let front = i < 2
        let start = V.mix(front ? chest : hips, mounts[i], 0.67)
        let target = paws[i]
        var ctrl = V.mix(start, target, 0.49) + (knees[i] - V.mix(mounts[i], target, 0.50)) * 0.87
        if front && n * p.groom > 0 {
            // Arc around the muzzle and keep the elbow outside the bib.
            let outside = V.mix(start, target, 0.49) + body.project(11.45 * n, -6, 9.44)
            ctrl = V.mix(ctrl, outside, Ease.limit(n * p.groom))
        }
        let upper = (front ? 6.02 : 7.05) * (isFerret ? 1.02 : 0.91)
        for j in 0...11 {
            let t = Double(j) / 11.0
            let width = Ease.mix(upper, 3.14, Ease.smooth(t))
            let q = V.quad(start, ctrl, target, t)
            round(aboveFloor(q, width), width, j < 2 ? Self.trunkPart : Self.legPart + i)
        }
        var pad = pawCenters[i]
        let f = pawAxes[i]
        let size = isFerret ? 1.0 : 0.94
        let up = f.inverse(Axes.camera.up)
        let s = mustelidPad
        let sole = V(up.x * s.x, up.y * s.y, up.z * s.z).length
        let shift = Ease.ramp(p.foot(i).y, 4, 0) * Ease.limit(p.ground)
        pad -= Axes.camera.up * (max(0, min(1.8, pad.dot(Axes.camera.up) - p.offset.y - sole)) * shift)
        pawCenters[i] = aboveFloor(pad, sole)
        oval(pawCenters[i], f, s.x, s.y, s.z, Self.tipPart + i)
        for toe in -1...1 {
            let q = pawCenters[i] + f.project(2.02 * Double(toe), -0.36, 4.18 - 0.5 * Double(abs(toe))) * size
            round(aboveFloor(q, 1.68), 1.68 * size, Self.tipPart + i)
        }
    }

    func mustelidBrush() {
        guard let a = animal else { return }
        let end = look[5] != 0 ? tipPaint : Self.blend(stripe, fur, isFerret ? 0.11 : 0.29)
        for j in 0...Self.segments {
            let t = Double(j) / Double(Self.segments)
            let fluff = (0.78 + 0.22 * sin(.pi * t)) * (1 - 0.56 * Ease.ramp(t, 0.53, 1))
            let r = a.fluff * fluff * (1 + p.cradle.z * 0.25)
            tail[j] = aboveFloor(tail[j], r)
            tailBase[j] = Self.blend(fur, end, (isFerret ? 0.26 : 0.05) + (isFerret ? 0.74 : 0.95) * Ease.ramp(t, 0.15, 0.91))
            if j > 0 { round(V.mix(tail[j - 1], tail[j], 0.5), r, Self.tailPart + j) }
            round(tail[j], r, Self.tailPart + j)
        }
    }

    func mustelidMask(_ x: Double, _ y: Double, _ z: Double) -> UInt32 {
        // Feathered guard hair bands are in skull coordinates.
        let ax = abs(x)
        let front = Ease.ramp(z, -4.4, 8.1)
        if front <= 0 { return fur }
        let cap = Ease.ramp(y - 0.037 * ax * ax, -2.83, 9.2)
        var basePaint = Self.blend(fur, muzzle, isFerret ? cap * 0.79 : cap * 0.083)
        let band = Self.ellipse(ax - 10.1, y - 1.1 + 0.14 * (ax - 10.1), isFerret ? 9.55 : 8.17, isFerret ? 6.5 : 5.74)
        let mask = Ease.ramp(band, 1.5, 0.65)
        let bridge = Ease.ramp(ax, 8.3, 4.88) * Ease.window(y, -3.77, -1.32, 2.04, 4.7)
        let rim = max(mask, bridge * (isFerret ? 0.785 : 0.52))
        basePaint = Self.blend(basePaint, stripe, rim * (isFerret ? 0.96 : 0.67))
        let chin = Ease.ramp(y - 0.022 * ax * ax, -4.2, -7.21)
        let lip = Ease.ramp(Self.ellipse(ax, -y - 6.38, 9.11, 5.99), 1.26, 0.63)
        var white = max(chin, lip) * Ease.ramp(ax, 21.59, 16.7)
        if isFerret {
            white = max(white, 0.91 * Ease.ramp(Self.ellipse(ax - 10.45, y - 8.5, 5.75, 2.36), 1.29, 0.48))
        }
        return Self.blend(fur, Self.blend(basePaint, muzzle, white), front)
    }

    func mustelidBodyInk(_ q: V) -> UInt32 {
        let d = q - hips
        let t = d.dot(bodyFwd) * invLen
        let h = d.dot(brow)
        let side = abs(d.dot(bodyAcr))
        let rim = Ease.ramp(h, -0.7, 12) * Ease.ramp(t, 1.21, 0.86)
        let coatPaint = Self.blend(fur, stripe, rim * (isFerret ? 0.43 : 0.15))
        let pale = Ease.ramp(h + side * 0.21, -2.47, -7.65)
        let breast = Ease.ramp(t, 0.61, 1.11)
        return Self.blend(coatPaint, muzzle, pale * (isFerret ? 0.59 : 0.39) + breast * pale * (isFerret ? 0.41 : 0.61))
    }

    func birdBeak(_ flat: Bool) {
        guard let a = animal else { return }
        let open = Ease.limit(p.mouth)
        let tip = head + face.project(0, -3.8, 16.25) * headSize
        if flat {
            oval(tip + face.up * 0.2, face, 8.2 * headSize, 2.9 * headSize, a.nose * 0.82 * headSize, Self.beakPart)
            oval(tip - face.up * (0.9 + 1.9 * open), face, 7.3 * headSize, 1.7 * headSize, a.nose * 0.68 * headSize, Self.beakPart)
        } else {
            oval(tip + face.up * 0.6, face, 4.7 * headSize, 2.15 * headSize, a.nose * headSize, Self.beakPart)
            oval(tip - face.up * (1.1 + 2.5 * open), face, 3.65 * headSize, 1.65 * headSize, a.nose * 0.81 * headSize, Self.beakPart)
        }
        if open > 0.13 { oval(tip - face.up * (0.48 + open * 1.2), face, 3 * headSize, 1.5 * open, a.nose * 0.73, Self.tonguePart) }
        if a.ears == .tuft {
            for n in 0..<3 {
                let root = head + face.project(Double(n - 1) * 3.1, 15.3, -0.7) * headSize
                let basis = face.turn(0, -0.46 + p.earL, 0.52 - 0.46 * Double(n))
                oval(root + basis.up * (2.1 - Double(n) * 0.61), basis, 2.44, a.ear - Double(n) * 1.1, 2.6, Self.skullPart)
            }
        }
    }

    static let perchCover = 170, perchQuill = 172, perchTail = 184, perchLower = 189, perchFoot = 190, perchNail = 191, perchNostril = 192

    func perchFeather(_ basePoint: V, _ tip: V, _ fan: V, _ width: Double, _ thickness: Double, _ id: Int) {
        let delta = tip - basePoint, axis = delta.unit(body.nose)
        let cross = fan.reject(axis).unit(body.side.reject(axis).unit(body.up))
        let a = Axes(cross, cross.cross(axis), axis)
        oval(V.mix(basePoint, tip, 0.5), a, width, thickness, delta.length * 0.5 + 1.45, id)
    }

    func perchBody() {
        guard let a = animal else { return }
        let parrot = hookbill, sparrow = treeSparrow
        let spread = Ease.limit(p.cradle.z)
        perchWing = look[5] != 0 ? tipPaint : parrot ? fur : sparrow ? Self.blend(fur, a.accent, 0.54) : a.accent
        perchFlight = look[5] != 0 ? Self.blend(tipPaint, seam, 0.28) : a.accent
        perchThroat = Self.blend(pupil, fur, 0.16)
        perchBreast = parrot ? Self.blend(fur, muzzle, 0.74) : muzzle
        let spine = (chest - hips).unit(body.up), across0 = body.side.reject(spine).unit(body.side)
        let rot = Axes(across0, spine, spine.cross(across0))
        let rx: Double = sparrow ? 19.1 : parrot ? 17.85 : 17.32
        let ry = 14.76 + 0.5 * (chest - hips).length, rz: Double = sparrow ? 18.48 : 17.81
        let sky = rot.inverse(Axes.camera.up)
        let bound = V(sky.x * rx, sky.y * ry, sky.z * rz).length
        perchBreastOrigin = aboveFloor(V.mix(hips, chest, 0.53), bound)
        oval(perchBreastOrigin, rot, rx, ry, rz, Self.trunkPart)
        round(V.mix(chest, head, 0.44), 13.15, Self.trunkPart)
        for i in 0..<2 {
            perchWing_(i, spread)
            perchToes(i, parrot)
        }
        let lift = p.cradle.y
        let sweep = a.wag * sin(beat * 3.6) * 0.093
        let pitch = (sparrow ? 0.08 : parrot ? -0.29 : -0.19) + 0.26 * lift + 0.17 * spread
        let root = hips - body.nose * 7.15 + body.up * 1.74
        for j in -2...2 {
            let fj = Double(j)
            let len: Double = parrot ? 31.4 - 3.53 * abs(fj) : sparrow ? 21.45 - 1.2 * abs(fj) : 26.69 - 0.38 * abs(fj)
            let ax = body.turn(sweep - (0.112 + 0.082 * spread) * fj, pitch + 0.012 * abs(fj), 0)
            let start = root + body.side * (fj * 2.13)
            let end = aboveFloor(start - ax.nose * len, 2.14)
            perchFeather(start, end, body.side, parrot ? 3.17 : 3.51, 1.89, Self.perchTail + j + 2)
        }
    }

    func perchWing_(_ i: Int, _ spread: Double) {
        let sign: Double = i == 0 ? 1 : -1
        let side = body.side * sign
        let anchor = chest + side * 13.25 - body.up * 1.88
        var tip = place(p.foot(i))
        let lateral = (tip - chest).dot(side)
        if lateral < 18.68 { tip += side * (18.68 - lateral) }
        tip = aboveFloor(tip, 4.63)
        let sweep = Ease.limit(max(spread, Ease.ramp(lateral, 21, 36)))
        let folded = Ease.ramp((tip - chest).dot(body.nose), -3, -13) * (1 - sweep)
        tip -= body.nose * (folded * (treeSparrow ? 5.27 : 7.53))
        let flex = V.mix(anchor, tip, 0.45) + side * (5.84 - 3.82 * sweep) + body.nose * (1.31 + 2.44 * sweep)
        let margin = body.up * (0.95 - 0.68 * sweep) - body.nose * (0.48 + 0.52 * sweep)
        let chord = margin.reject((tip - flex).unit(side)).unit(body.nose * (-1))
        let delta = tip - anchor
        perchShoulder[i] = anchor
        perchSpan[i] = delta / max(1, delta.squared)
        let depth: Double = treeSparrow ? 6.31 : 5.85
        let span: Double = treeSparrow ? 5.23 : hookbill ? 7.38 : 8.35
        let fan: Double = treeSparrow ? 10.8 : hookbill ? 13.21 : 16.37
        perchFeather(anchor, flex, margin, 8.42, depth, Self.perchCover + i)
        for j in 0..<5 {
            let f = Double(j) / 4.0
            let basePoint = V.mix(anchor, flex, 0.48 + 0.29 * f) + chord * ((f - 0.5) * 7.4)
            var end = V.mix(tip, flex, f * f * (0.24 + 0.11 * sweep)) + chord * ((f - 0.35) * (11.53 + fan * sweep))
            end += delta.unit(side) * (2.14 + span * sweep) * (1 - 0.96 * f * f)
            end = aboveFloor(end, 3.52)
            perchFeather(basePoint, end, chord, 3.29 + 0.61 * (1 - sweep), 2.49 - 0.40 * f, Self.perchQuill + 6 * i + j)
        }
        perchFeather(anchor + body.nose * 1.59, flex + delta * 0.16 + side * 1.82, margin, 7.83, 5.57, Self.perchCover + i)
    }

    func perchToes(_ i: Int, _ parrot: Bool) {
        let sign: Double = i == 0 ? 1 : -1
        let fold = Ease.limit(1 - p.ground)
        let root = hips + body.side * (sign * 7.92) + body.nose * 2.78 - body.up * 4.41
        let basePoint = aboveFloor(paws[i + 2] - Axes.camera.up * 2.45 + body.nose * 2.52, 1.89)
        let ankle = aboveFloor(V.mix(root, basePoint, 0.63) - body.nose * 2.42, 2.79)
        line3(root, ankle, 2.8, Self.trunkPart)
        line3(ankle, basePoint, 1.78, Self.perchFoot)
        pawCenters[i + 2] = basePoint
        let axes = body.turn(sign * 0.209, fold * 0.64, 0)
        oval(basePoint, axes, 2.71, 1.73, 2.28, Self.perchFoot)
        for k in 0..<4 {
            let front = k < (parrot ? 2 : 3)
            let side: Double = parrot ? (k % 2 == 0 ? -3.18 : 3.18) : front ? Double(k - 1) * 5.13 : -0.37
            let reach: Double = front ? (parrot ? 8.85 : k == 1 ? 10.38 : 7.06) : parrot ? -6.55 : -5.86
            let end = aboveFloor(basePoint + axes.project(sign * side, -0.37, reach * (1 - 0.49 * fold)), 1.38)
            line3(basePoint, end, 1.26, Self.perchFoot)
            round(aboveFloor(end + axes.nose * (front ? 1.17 : -1.17) - axes.up * 0.28, 0.98), 0.97, Self.perchNail)
        }
    }

    func perchFace() {
        guard let a = animal else { return }
        let parrot = hookbill, sparrow = treeSparrow
        let skull = Posture.skullRadii * headSize
        oval(head, face, skull.x * (parrot ? 1.0 : sparrow ? 0.958 : 0.926), skull.y, skull.z, Self.skullPart)
        let opening = Ease.limit(p.mouth)
        let width: Double = parrot ? 6.23 : sparrow ? 4.33 : 4.53
        let height: Double = parrot ? 4.16 : sparrow ? 2.49 : 2.63
        let depth = a.nose * (parrot ? 1.46 : sparrow ? 1.45 : 1.88)
        let steps = parrot ? 16 : sparrow ? 8 : 12
        for j in 0...steps {
            let f = Double(j) / Double(steps)
            let x = width * (1 - 0.84 * f * f)
            let h = height * (1 - 0.817 * f)
            let drop: Double = parrot ? 7.36 * f * f : 1.45 * f
            let reach: Double = parrot ? sin(f * 1.84) : f
            let c = head + face.project(0, (parrot ? -1.64 : -2.23) - drop, 15.54 + reach * depth) * headSize
            let hook = parrot ? face.turn(0, 1.44 * f * f, 0) : face
            oval(c, hook, x * headSize, h * headSize, (parrot ? 2.14 : 1.92) * headSize, Self.beakPart)
        }
        for i in [-1, 1] {
            let nostril = head + face.project(Double(i) * width * 0.58, parrot ? 1.03 : -0.95, 17.89) * headSize
            round(nostril, 0.58, Self.perchNostril)
        }
        let bottom: Double = parrot ? -5.51 : -4.75
        let mandible = face.turn(0, 0.09 + 0.41 * opening, 0)
        let jaw = head + face.project(0, bottom, 15.11) * headSize
        let len = depth * (parrot ? 0.67 : 0.92)
        oval(jaw + mandible.nose * (len * 0.42), mandible, width * 0.82, parrot ? 2.35 : 1.56, len * 0.69, Self.perchLower)
        if opening > 0.12 {
            oval(jaw + mandible.nose * (len * 0.52) + mandible.up * 1.67, mandible, width * 0.62, opening, len * 0.51, Self.tonguePart)
        }
        // Eyes
        let opened = Ease.limit(p.open * (1 - 0.94 * p.happy))
        for n in [-1, 1] {
            let fn = Double(n)
            let eye = head + face.project(fn * (parrot ? 10.6 : 11.2) * headSize, 1.9 * headSize, 11.6 * headSize)
            let f = face.turn(fn * 0.30, -0.08, 0)
            let r = (parrot ? 4.2 : 3.5) * headSize
            if opened < 0.14 {
                for j in 0...8 {
                    let t = Double(j) / 4.0 - 1
                    round(eye + f.project(t * r * 0.85, 0.55 - 1.1 * t * t, 1.05), 0.56, Self.wBlack)
                }
            } else {
                oval(eye, f, r * 1.15, r * 1.26 * opened, 1.5, Self.skullPart)
                oval(eye + f.nose * 0.5, f, r, r * 1.08 * opened, 2.0, Self.wEye)
                let px = 0.78 * irisX - 0.22 * fn, py = 0.68 * irisY * opened
                oval(eye + f.project(px, py, 2.15), f, 0.62 * r, 0.72 * r * opened, 0.9, Self.wBlack)
                if opened > 0.5 { round(eye + f.project(px - 0.9, py + 1.2 * opened, 2.9), 0.9, Self.wLight) }
            }
        }
    }

    func perchMask(_ x: Double, _ y: Double, _ z: Double) -> UInt32 {
        let ax = abs(x)
        if hookbill {
            let cheeks = Self.ellipse(ax - 12.46, y + 4.96, 5.96, 4.63)
            let ring = Self.ellipse(ax - 9.7, y - 0.62, 6.78, 7.31)
            var c = Self.blend(fur, muzzle, 0.51 * Ease.ramp(y, 2, -10) * Ease.ramp(z, -7, 8))
            if z < 0.1 { return c }
            c = Self.blend(c, Self.blend(muzzle, Self.rgb(0xfff6da), 0.84), Ease.ramp(ring, 1.17, 0.82))
            return Self.blend(c, patternPaint, Ease.ramp(cheeks, 1.29, 0.64) * Ease.ramp(z, 1, 5))
        }
        if treeSparrow {
            let cap = Ease.ramp(y + 0.062 * ax * ax * 0.14 + 0.18 * z, 5, 7.15)
            let pale = Ease.ramp(z, -10, 1) * (1 - cap)
            var c = Self.blend(fur, muzzle, pale)
            if z < 0.21 { return c }
            let mask = Ease.ramp(Self.ellipse(ax - 10.41, y - 0.51, 9.21, 2.38), 1.15, 0.74)
            let chin = Ease.ramp(Self.ellipse(ax, y + 10.53, 4.91, 7.36), 1.37, 0.68)
            let patch = Ease.ramp(Self.ellipse(ax - 15.76, y + 5.32, 2.65, 3.17), 1.16, 0.73)
            let blush = Ease.ramp(Self.ellipse(ax - 11.39, y + 5.53, 3.91, 2.62), 1.34, 0.48)
            c = Self.blend(c, patternPaint, blush)
            return Self.blend(c, perchThroat, max(chin, max(patch, mask)) * 0.91 * Ease.ramp(z, 0.21, 7))
        }
        let feather = Self.blend(fur, perchWing, 0.47 * Ease.ramp(y, 7, 14))
        if z < 0.5 { return feather }
        let glint = Ease.ramp(Self.ellipse(ax - 14, y + 4.07, 6.58, 3.17), 1.43, 0.46)
        return Self.blend(feather, patternPaint, glint * 0.72 * Ease.ramp(z, 0.5, 8.5))
    }

    func perchInk(_ q: V, _ id: Int, _ light: Double) -> UInt32 {
        guard let a = animal else { return velvet(fur, light) }
        if id == Self.beakPart { return velvet(!hookbill && !treeSparrow ? Self.blend(footPaint, Self.rgb(0x8891ac), 0.17) : footPaint, light) }
        if id == Self.perchLower { return velvet(Self.blend(footPaint, pupil, 0.24), light) }
        if id == Self.perchNostril || id == Self.perchNail { return velvet(Self.blend(footPaint, pupil, 0.68), light) }
        if id == Self.tonguePart { return velvet(Self.rgb(0xbc5151), light) }
        if id == Self.perchFoot { return velvet(look[4] == 0 ? a.sole : Self.blend(a.sole, footPaint, 0.65), light) }
        if id == Self.trunkPart {
            let u = body.inverse(q - perchBreastOrigin)
            let bib = Self.ellipse(u.x, u.y + 1.31, treeSparrow ? 17.43 : 15.61, 19.62)
            var c = Self.blend(fur, perchBreast, Ease.ramp(bib, 1.25, 0.76) * Ease.ramp(u.z, 0.11, 7.26))
            if treeSparrow && u.z > 7 { c = Self.blend(c, perchThroat, Ease.ramp(Self.ellipse(u.x, u.y - 13.76, 5.37, 6.27), 1.17, 0.61)) }
            if !treeSparrow && !hookbill { c = Self.blend(c, muzzle, Ease.ramp(u.y, 9, -7) * 0.72) }
            return velvet(printedBody(q, c), light)
        }
        if id < Self.perchCover || id >= Self.perchLower { return velvet(fur, light) }
        var baseInk = perchFlight
        if id >= Self.perchTail {
            if (id - Self.perchTail) % 2 == 1 { baseInk = Self.blend(baseInk, hookbill ? perchWing : seam, 0.24) }
            let d = -(q - hips).dot(body.nose)
            if look.printType == .tips { baseInk = Self.blend(baseInk, overlayPaint, Ease.ramp(d, treeSparrow ? 18 : 24, treeSparrow ? 22 : 28)) }
        } else {
            let cover = id < Self.perchQuill
            let wing = cover ? id - Self.perchCover : (id - Self.perchQuill) / 6
            let t = (q - perchShoulder[wing]).dot(perchSpan[wing])
            if cover { baseInk = Self.blend(perchWing, fur, 0.48 * Ease.ramp(t, 0.65, -0.02)) }
            else if (id - Self.perchQuill) % 2 == 0 { baseInk = Self.blend(baseInk, seam, 0.29) }
            if treeSparrow {
                let bar = Ease.pulse(t, 0.41, 0.087) + Ease.pulse(t, 0.627, 0.081)
                baseInk = Self.blend(baseInk, muzzle, 0.89 * bar)
            } else if hookbill {
                baseInk = Self.blend(baseInk, perchFlight, Ease.ramp(t, 0.29, 0.70))
                baseInk = Self.blend(baseInk, muzzle, 0.82 * Ease.pulse(t, 0.46, 0.263))
            }
            if look.printType == .tips { baseInk = Self.blend(baseInk, overlayPaint, Ease.ramp(t, 0.69, 0.86)) }
        }
        return velvet(baseInk, light)
    }

    var isDrake: Bool { animal?.coat == Self.rgb(0x168670) }

    func duckBody() {
        let flight = 1 - Ease.limit(p.ground)
        duckCenter = V.mix(hips, chest, 0.31)
        duckNeck = (head - chest).unit(body.up)
        let shell = body.turn(0, -0.09 + 0.07 * flight, 0)
        oval(duckCenter, shell, 19.9, 16.54, 24.45, Self.trunkPart)
        oval(chest, body, 16.9, 15.54, 16.72, Self.trunkPart)
        round(V.mix(chest, head, 0.41), 13.76, Self.trunkPart)
        for i in -1...1 {
            let fi = Double(i)
            let feather = body.turn(0.31 * fi, 0.49 + 0.18 * p.cradle.y - 0.36 * flight, 0.075 * fi)
            let root = hips + body.project(-fi * 3.69, 1.5, -14.3)
            oval(root - feather.nose * (7.65 - 1.1 * abs(fi)), feather, 5.11, 4.13, 11.78, Self.trunkPart)
        }
        for i in 0..<2 {
            duckWing(i)
            duckFoot(i, flight)
        }
    }

    func duckWing(_ i: Int) {
        let side: Double = i == 0 ? 1 : -1
        let spread = Ease.limit(p.cradle.z)
        let root = V.mix(chest, hips, 0.33) + body.project(14.37 * side, 1.63, 3.1)
        let tip = paws[i] - body.up * 2.6
        let span = (tip - root).unit(body.nose * (-1))
        let length = max(4, (tip - root).length)
        let lateral = body.side * side
        let down = V.mix(body.up, body.nose, spread).reject(span).unit(lateral.cross(span).unit(body.up))
        let thick = down.cross(span).unit(lateral)
        duckShoulder[i] = root; duckSpan[i] = span; duckReach[i] = 1 / length
        let wing = Axes(thick, down, span)
        oval(V.mix(root, tip, 0.39) + lateral * 1.61, wing, 5.64 - 2.48 * spread, 8.83, 0.493 * length + 3.72, Self.legPart + i)
        for j in -1...1 {
            let fj = Double(j)
            let f = 3.86 + 1.15 * spread
            let start = V.mix(root, tip, 0.42) + down * (fj * f * 0.68) + lateral * 0.77
            let end = tip + down * (fj * f * 1.11) + span * ((spread * 4.61 + 1.21) * (1 - 0.22 * fj * fj))
            let line = (end - start).unit(span)
            let axis = Axes(thick, line.cross(thick).unit(down), line)
            oval(V.mix(start, end, 0.5), axis, 3.71 - 1.92 * spread, 3.55, 0.5 * (end - start).length + 1.25, Self.tipPart + i)
        }
    }

    func duckFoot(_ i: Int, _ flight: Double) {
        let n = i + 2, side: Double = i == 0 ? 1 : -1
        let lift = Ease.ramp(p.foot(n).y, 0, 6)
        let draw = Ease.ramp(flight, 0.24, 0.94)
        let ankle = paws[n] - Axes.camera.up * 1.8
        let upper = V.mix(hips, chest, 0.26) + body.project(side * 8, -5, 1.4)
        let hock = V.mix(upper, ankle, 0.56) - body.nose * 3.14 + body.side * side
        round(V.mix(upper, hock, 0.42), 5.16, Self.trunkPart)
        for j in 0..<5 { round(V.quad(upper, hock, ankle, 0.25 * Double(j)), 2.2, Self.legPart + n) }
        let foot = body.turn(side * 0.196, 2.83 * draw - 0.254 * lift * (1 - draw), 0)
        let pad = ankle + foot.nose * 3.91 - foot.up * 0.62
        pawCenters[n] = pad
        oval(pad, foot, 5.39, 1.73, 6.35, Self.tipPart + n)
        for j in -1...1 {
            let fj = Double(j)
            let toe = foot.turn(0.556 * fj, 0, 0)
            let q = ankle + toe.nose * 6.86 - foot.up * 0.69
            oval(q, toe, 1.87, 1.81, 7.04 - 0.52 * fj * fj, Self.tipPart + n)
            if j != 0 {
                let web = foot.turn(0.278 * fj, 0, 0)
                oval(ankle + web.nose * 7.38 - foot.up * 1.27, web, 2.82, 1.08, 4.49, Self.tipPart + n)
            }
        }
    }

    func duckFace() {
        let s = Posture.skullRadii * headSize
        oval(head, face, s.x, s.y, s.z, Self.skullPart)
        for n in [-1, 1] {
            oval(head + face.project(Double(n) * 13.35, -4.2, 5) * headSize, face, 7.78 * headSize, 7.12 * headSize, 8.01 * headSize, Self.skullPart)
        }
        if look.hat == .none {
            for j in 0..<2 {
                let crest = face.turn(0, -0.83 - 0.22 * Double(j), 0.25 - 0.48 * Double(j))
                oval(head + face.project(1.1 - 2.6 * Double(j), 15.76, -3.1) * headSize, crest, 2.85, 6.68 - Double(j) * 1.06, 2.82, Self.skullPart)
            }
        }
        let open = Ease.limit(p.mouth)
        let lower = face.turn(0, 0.34 * open, 0)
        let pivot = head + face.project(0, -5.12, 13.1) * headSize
        oval(pivot + lower.nose * (5.19 * headSize), lower, 7.62 * headSize, 1.82 * headSize, 7.34 * headSize, Self.beakPart)
        if open > 0.04 {
            oval(pivot + lower.nose * (6.1 * headSize) + lower.up * (1.37 * headSize), lower, 5.41 * headSize, 0.74 * headSize, 5.85 * headSize, Self.tonguePart)
        }
        oval(head + face.project(0, -2.99, 18.41) * headSize, face, 8.31 * headSize, 2.09 * headSize, 7.89 * headSize, Self.beakPart)
        oval(head + face.project(0, -2.86, 15.48) * headSize, face, 5.18 * headSize, 3.25 * headSize, 4.86 * headSize, Self.beakPart)
        // Eyes are drawn over the bill base.
        let opened = Ease.limit(p.open * (1 - 0.94 * p.happy))
        for n in [-1, 1] {
            let fn = Double(n)
            let eye = head + face.project(fn * 9.86, 1.94, 13.45) * headSize
            let f = face.turn(fn * 0.36, -0.08, 0)
            if opened < 0.14 {
                for j in 0...8 {
                    let t = Double(j) / 4.0 - 1
                    round(eye + f.project(t * 2.5, 0.55 - 1.1 * t * t, 1.1), 0.56, Self.wBlack)
                }
            } else {
                let size = 3.55 * headSize
                oval(eye, f, size * 1.15, size * 1.26 * opened, 1.5, Self.skullPart)
                oval(eye + f.nose * 0.5, f, size, size * 1.08 * opened, 2.0, Self.wEye)
                let px = 0.78 * irisX - 0.22 * fn, py = 0.68 * irisY * opened
                oval(eye + f.project(px, py, 2.15), f, 0.62 * size, 0.72 * size * opened, 0.9, Self.wBlack)
                if opened > 0.5 { round(eye + f.project(px - 0.9, py + 1.2 * opened, 2.9), 0.9, Self.wLight) }
            }
        }
    }

    func duckMask(_ x: Double, _ y: Double, _ z: Double) -> UInt32 {
        let ax = abs(x)
        var fill = fur
        if isDrake {
            fill = Self.blend(fur, Self.rgb(0x102c42), 0.31 * Ease.ramp(y, 5, 15))
            fill = Self.blend(fill, muzzle, Ease.ramp(y, -11.32, -13.47))
        } else {
            let chin = Ease.ramp(y - 0.021 * ax * ax, -5.19, -12.84)
            fill = Self.blend(fur, muzzle, chin * 0.87)
        }
        if z > 4 && ax > 7 && y < 0 {
            let ink = Ease.ramp(Self.ellipse(ax - 13.25, y + 5.6, 4.34, 2.4), 1.14, 0.17)
            fill = Self.blend(fill, patternPaint, ink * (isDrake ? 0.53 : 0.77))
        }
        return fill
    }

    func duckTorsoInk(_ q: V) -> UInt32 {
        let d = body.inverse(q - duckCenter)
        if isDrake {
            var plumage = Self.blend(muzzle, Self.rgb(0x667080), 0.51 + 0.29 * Ease.ramp(d.y, -3, 7))
            plumage = Self.blend(plumage, Self.rgb(0x273141), Ease.ramp(d.z, -16, -21))
            let bib = Ease.ramp(d.z + 0.78 * d.y, 12.32, 14.1)
            let chestnut = Self.blend(Self.rgb(0xb3613e), Self.rgb(0x803c2a), Ease.ramp(d.y, -12, 8))
            plumage = Self.blend(plumage, chestnut, bib)
            let radius = q - chest
            let h = radius.dot(duckNeck)
            let band = Ease.ramp(radius.squared - h * h, 364, 284)
            plumage = Self.blend(plumage, muzzle, band * Ease.ramp(h, 2.61, 3.81))
            return Self.blend(plumage, fur, band * Ease.ramp(h, 6.13, 7.43))
        }
        let warm = Ease.ramp(d.z * 0.48 - d.y - 0.018 * d.x * d.x, 1.47, 5.85)
        return Self.blend(fur, muzzle, warm)
    }

    func duckLimbInk(_ id: Int, _ q: V) -> UInt32 {
        let i = (id - Self.legPart) & 3
        guard let a = animal else { return fur }
        if i >= 2 {
            let tone = look[4] != 0 ? footPaint : a.sole
            return id < Self.tipPart ? Self.blend(tone, seam, 0.24) : Self.blend(tone, footPaint, 0.24 * Ease.ramp((q - pawCenters[i]).squared, 15, 76))
        }
        let u = (q - duckShoulder[i]).dot(duckSpan[i]) * duckReach[i]
        var baseInk = look[5] != 0 ? tipPaint : isDrake ? Self.rgb(0x786353) : Self.blend(tipPaint, Self.rgb(0xff9c22), 0.31)
        let end = look.printType == .tips ? overlayPaint : isDrake ? Self.rgb(0x383a4e) : Self.blend(baseInk, muzzle, 0.43)
        if isDrake {
            let border = Ease.window(u, 0.46, 0.51, 0.8, 0.87)
            baseInk = Self.blend(baseInk, muzzle, border)
            baseInk = Self.blend(baseInk, look[5] != 0 ? tipPaint : Self.rgb(0x3c5da8), Ease.window(u, 0.52, 0.56, 0.74, 0.792))
        }
        return Self.blend(baseInk, end, Ease.ramp(u, 0.84, 0.98))
    }

    func duckBillInk(_ q: V) -> UInt32 {
        let d = face.inverse(q - head) * invHead
        var tone = Self.blend(footPaint, seam, 0.21 * Ease.ramp(d.y, -4.03, -6.2))
        let slit = Ease.ramp(abs(d.y + 4.4 - 0.0076 * d.x * d.x), 0.64, 0.27)
        tone = Self.blend(tone, Self.rgb(0x903c26), slit * 0.74)
        if d.y > -2.3 && d.z > 16 {
            let spot = Ease.ramp(Self.ellipse(abs(d.x) - 2.86, d.z - 19.54, 0.825, 1.32), 1.38, 0.52)
            tone = Self.blend(tone, seam, spot * 0.78)
        }
        return tone
    }
}
