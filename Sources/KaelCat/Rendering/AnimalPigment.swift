import Foundation

// Port of tools/animals/Pigment.cs + Looks.StartLook/BaseColour (PawCursor 2.3, MIT).
extension Cat {
    static func baseColour(_ id: Int, _ k: Int) -> UInt32 {
        switch k {
        case 0: return rgb(furs[id])
        case 1: return rgb(id == redPanda ? 0xfff4da : id == 4 ? 0xf3f4f5 : 0xffedcf)
        case 2: return rgb(marks[id])
        case 3: return rgb(irises[id])
        case 4: return id == redPanda ? espresso : rgb(0xfff5e8)
        default: return rgb(id == redPanda ? 0xffb864 : id == 3 ? 0xf48c45 : marks[id])
        }
    }

    func startLook(_ id: Int) {
        Outfits.ensureSize()
        if let overrideLook = lookOverride {
            look = overrideLook
        } else {
            look = id >= 0 && id < Outfits.saved.count ? Outfits.saved[id] : PetLook.original(id)
        }
        tintBlush = look.isBlush(id)
        overlayPaint = look.colour(id, 8)
        bellyPaint = look.colour(id, 1)
        patternPaint = look.colour(id, 2)
        footPaint = look.colour(id, 4)
        tipPaint = look.colour(id, 5)
        hatPaint = look.colour(id, 6)
        neckPaint = look.colour(id, 7)
        originalSkin = look.printType == .natural && look[0] == 0 && look[1] == 0
            && look[2] == 0 && look[4] == 0 && look[5] == 0
        coat = AnimalBook.rig(id)
    }

    // Constant work per pose. The hot loop reads material IDs from the
    // visibility buffer; a far-side patch cannot bleed through a limb.
    func animalPalette() {
        guard let a = animal else { return }
        fur = a.coat
        stripe = a.detail
        seam = a.edge
        iris = a.iris
        pupil = a.ink
        lid = a.ink
        border = a.edge
        peach = a.inner
        muzzle = a.cream
        shadeLo = a.edge
        shadeHi = Self.rgb(0xfff8ea)
        nativeColours()
        velvetHiK = 0.21
        velvetLoK = 0.24
        eyeSize = a.eye + 0.21 * p.spark
        eyeRSq = eyeSize * eyeSize
        invEyeR = 1.0 / eyeSize
        eyeOpen = Ease.limit(p.open * (1.0 - 1.15 * p.happy))
        let pr = eyeSize - 1.08 + 0.52 * Ease.bound(p.pupil, -0.6, 1.0)
        pupilRSq = pr * pr
        uNarrowSq = 1
        glintSq = (1.60 + 0.34 * max(0, p.pupil)) * Ease.ramp(eyeOpen, 0.18, 0.78)
        glint2Sq = 0.47 * Ease.ramp(eyeOpen, 0.31, 0.91)
        irisX = Ease.bound(p.gazeX, -1.0, 1.0) * 0.85
        irisY = Ease.bound(p.gazeY, -1.0, 1.0) * 0.78
        let turn = 0.056 * irisX
        let eyeY = (isBird ? 0.35 : 1.1) + irisY * 0.53
        let h = sqrt(1.0 - eyeY * eyeY / 256.0)
        leftEye = V(20.8 * h * sin(0.49 + turn), eyeY, 17.2 * h * cos(0.49 + turn))
        rightEye = V(20.8 * h * sin(turn - 0.49), eyeY, 17.2 * h * cos(turn - 0.49))
        brow = body.transform(back)
        bodyFwd = body.transform(forward)
        bodyAcr = body.transform(across)
        invLen = 1.0 / length
        invHead = 1.0 / headSize
        let ya = beat * 2.6
        yarnCa = cos(ya)
        yarnSa = sin(ya)
        invYarnR = 1.0 / max(1.0, yarnRadius)
        for j in 0...Self.segments {
            let t = Double(j) / Double(Self.segments)
            var col = fur
            if a.tail == .bob {
                col = muzzle
            } else if a.bands > 0 {
                col = (t > 0.89 || Ease.fraction(t * a.bands + 0.32) < 0.41) ? stripe : fur
            } else if a.tail == .plume {
                col = Self.blend(fur, muzzle, Ease.ramp(t, 0.685, 0.79))
            } else if a.tail == .curl {
                col = Self.blend(fur, muzzle, Ease.ramp(t, 0.75, 0.96))
            }
            if look[5] != 0 && a.bands == 0 {
                col = Self.blend(col, tipPaint, a.tail == .bob ? 1.0 : Ease.ramp(t, 0.68, 0.77))
            }
            tailBase[j] = col
        }
    }

    func earTint(_ point: V, _ part: Int) -> UInt32 {
        guard let a = animal else { return fur }
        let k = part == Self.earLeftPart ? 1 : 0
        let u = earBasis[k].inverse(point - earOrigin[k]) / earScale
        let y = u.y / a.ear
        let x = u.x * (k == 1 ? 1.0 : -1.0)
        var baseInk = fur
        var inner = 0.0
        if a.ears == .point {
            let wave = 6.6 * (1.0 - y)
            if a.muzzle == .point {
                baseInk = Self.blend(fur, stripe, Ease.ramp(y, 0.55, 0.82))
            } else {
                baseInk = Self.blend(fur, stripe, 0.23 * Ease.ramp(y, 0.57, 0.9))
            }
            inner = Ease.ramp(abs(x + 1.65 * y) - wave, 0.3, -0.48)
                * Ease.window(y, 0.105, 0.24, 0.78, 0.87) * Ease.ramp(u.z, 0.0, 0.95)
        } else if a.ears == .round {
            baseInk = a.ham == nil ? stripe : Self.blend(fur, stripe, 0.70)
            inner = Ease.ramp(x * x / 31.0 + (y - 0.46) * (y - 0.46) / 0.25, 1.1, 0.74) * Ease.ramp(u.z, 0.2, 1.0)
        } else {
            if a.ears == .lop { baseInk = stripe }
            let mid = x * x / (a.ears == .lop ? 20.0 : 13.7) + (y - 0.55) * (y - 0.55) / 0.23
            inner = Ease.ramp(mid, 1.12, 0.78) * Ease.ramp(u.z, 0.2, 1.0)
        }
        if look.printType == .tips { baseInk = Self.blend(baseInk, overlayPaint, Ease.ramp(y, 0.53, 0.69)) }
        if look.printType == .splash && k == 1 { baseInk = overlayPaint }
        return Self.blend(baseInk, a.ham == nil ? peach : tipPaint, 0.92 * inner)
    }

    func facePattern(_ x: Double, _ y: Double, _ z: Double) -> UInt32 {
        guard let a = animal else { return fur }
        let ax = abs(x)
        if isMustelid { return mustelidMask(x, y, z) }
        if isPercher { return perchMask(x, y, z) }
        if a.ham != nil { return hamsterMask(x, y, z) }
        if a.kind == "duck" { return duckMask(x, y, z) }
        if z < 0.4 { return fur }
        var f = fur
        if a.mask == .cheeks {
            if y < -6.3 + 0.21 * ax + 0.007 * ax * ax || (ax < 5.6 && y < -1.9 - 0.1 * ax) { f = muzzle }
        } else if a.mask == .blaze {
            let threshold = -5.9 + 0.108 * ax + 2.7 * Ease.pulse(ax, 6.4, 5.8)
            if y < threshold || (y < 10 && ax < (1.05 + 0.009 * (y - 7) * (y - 7))) { f = muzzle }
            if a.muzzle == .button && y > threshold && y < threshold + 1.8 {
                f = Self.blend(fur, stripe, 0.61)
            }
        } else if a.mask == .bib {
            let q = (ax - 8.0) * (ax - 8.0) / 120.0 + (y + 0.9) * (y + 0.9) / 153.0
            if q < 1 || (y < 0.5 && y > -16 && ax < 17) { f = muzzle }
        } else if a.muzzle == .split && y < -2.6 && ax < 9 {
            f = muzzle
        }
        if z > 3 {
            for mark in a.marks where mark.includes(ax, y) {
                if mark.pigment == 3 || (mark.pigment == 4 && tintBlush) { f = patternPaint }
                else if mark.pigment == 0 { f = fur }
                else if mark.pigment == 1 { f = muzzle }
                else { f = a.paint(mark.pigment) }
            }
        }
        return f
    }

    func animalSmile(_ tx: Double, _ ty: Double, _ tz: Double, _ x: Double, _ f: UInt32) -> UInt32 {
        guard let a = animal else { return f }
        if isBird { return f }
        let small = a.muzzle == .split
        let dy = ty + (small ? 3.25 : 2.89)
        let wd = small ? 1.65 : 2.74
        if a.ham == nil && x < wd && dy < 1.42 && dy > -1.86
            && x * x / (wd * wd) + dy * dy / (small ? 1.45 : 2.76) - 0.19 * dy < 1 {
            if small { return Self.blend(peach, seam, 0.32) }
            return dy > 0.51 && abs(tx + 0.81) < 0.69 ? Self.blend(pupil, muzzle, 0.32) : pupil
        }
        if p.mouth > 0.09 && x < 5.6 && ty < -3.35 {
            let y = (ty + 7.06) / p.mouth
            if tx * tx * 0.055 + y * y * 0.064 < 1 {
                return y < -0.22 + 0.09 * tx * tx ? peach : Self.rgb(0x7c3537)
            }
        }
        if x < 3.95 && ty < -3.55 && ty > -7.8 {
            let arc = ty + 5.55 + 0.62 * p.smile - 0.286 * (x - 1.93) * (x - 1.93)
            if abs(arc) < 0.51 || (x < 0.46 && ty > -5.05) {
                return Self.blend(pupil, seam, 0.36)
            }
        }
        if ty < -1.4 && x > 8.4 {
            let d = (x - 13.6) * (x - 13.6) * 0.061 + (ty + 4.15) * (ty + 4.15) * 0.28
            if d < 1 { return Self.blend(f, Self.rgb(0xf78f93), (0.32 + 0.46 * p.blush) * (1.0 - d)) }
        }
        return f
    }

    func torsoInk(_ q: V) -> UInt32 {
        guard let a = animal else { return fur }
        if isMustelid { return mustelidBodyInk(q) }
        if a.kind == "duck" { return duckTorsoInk(q) }
        if a.ham != nil { return hamsterBodyInk(q) }
        if isBird {
            let v = body.inverse(q - V.mix(hips, chest, 0.42))
            let d = v.x * v.x / 241.0 + (v.y + 0.6) * (v.y + 0.6) / 346.0
            return d < 1 && v.z > 2 ? muzzle : fur
        }
        let rel = q - hips
        let s = rel.dot(bodyFwd) * invLen
        let high = rel.dot(brow)
        if a.gait == .bound { return (high < -8 && s > 0.21) ? muzzle : fur }
        if high < (-10 + 4 * Ease.ramp(s, 0.4, 1.0)) && s > -0.05 && abs(rel.dot(bodyAcr)) < 13.4 {
            return muzzle
        }
        return fur
    }

    func limbInk(_ id: Int, _ q: V) -> UInt32 {
        guard let a = animal else { return fur }
        if a.kind == "duck" { return duckLimbInk(id, q) }
        let i = (id - Self.legPart) & 3
        if isBird {
            return i < 2 ? tipPaint : (look[4] != 0 ? footPaint : a.sole)
        }
        var skin = fur
        if a.ham != nil {
            let w = Ease.ramp((q - paws[i]).squared, 29.0, 212.0)
            let hair = w > 0 ? hamsterBodyInk(q) : fur
            let pad = look[4] != 0 ? footPaint : a.sole
            return Self.blend(pad, hair, w)
        }
        if look[4] != 0 || look.printType == .socks {
            skin = sockColour(q, i, skin)
        } else if a.socks > 0 {
            let d = q - paws[i]
            skin = Self.blend(a.sole, fur, Ease.ramp(d.squared, a.socks * a.socks, (a.socks + 2) * (a.socks + 2)))
        }
        if id >= Self.tipPart && legSole[i] > 0.12 {
            let v = pawAxes[i].inverse(q - pawCenters[i])
            if v.y < -0.9 {
                let ax = abs(v.x), z = v.z + 0.85
                if v.x * v.x / 6.8 + z * z / 4.55 < 1
                    || ((ax - 2.77) * (ax - 2.77) / 1.38 + (v.z - 2.84) * (v.z - 2.84) / 1.69 < 1)
                    || (v.x * v.x / 1.48 + (v.z - 3.94) * (v.z - 3.94) / 1.57 < 1) {
                    return Self.blend(peach, Self.rgb(0xe67372), 0.34)
                }
            }
        }
        return skin
    }

    func animalInk(_ x: Double, _ y: Double, _ z: Double, _ id: Int, _ light: Double) -> UInt32 {
        if id == Self.yarnPart { return yarnPigment(x, y, z, light) }
        if id == Self.seedPart || id == Self.seedLinePart {
            return velvet(id == Self.seedPart ? Self.rgb(0xa6642c) : Self.rgb(0xffdf94), light)
        }
        let q = V(x, y, z)
        if id == Self.skullPart {
            let t = face.inverse(q - head) * invHead
            return mask(t.x, t.y, t.z, light)
        }
        if isPercher { return perchInk(q, id, light) }
        var c: UInt32
        if id == Self.earLeftPart || id == Self.earRightPart {
            c = earTint(q, id)
        } else if id == Self.beakPart {
            c = animal?.kind == "duck" ? duckBillInk(q) : footPaint
        } else if id == Self.tonguePart {
            c = Self.rgb(0xb94538)
        } else if id == Self.trunkPart {
            c = printedBody(q, torsoInk(q))
        } else if id >= Self.tailPart && id <= Self.tailPart + Self.segments {
            if animal?.ham != nil {
                c = tipPaint
            } else {
                if (animal?.bands ?? 0) > 0 || look.printType == .tips {
                    return printedTail(q, id - Self.tailPart, light)
                }
                c = tailBase[id - Self.tailPart]
            }
        } else {
            c = limbInk(id, q)
        }
        return velvet(c, light)
    }
}