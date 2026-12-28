import Foundation

// Port of tools/animals/Patterns.cs (PawCursor 2.3, MIT): native palette
// overrides, accessory materials and printed coat patterns.
extension Cat {
    func nativeColours() {
        if look[0] != 0 {
            fur = look[0]
            seam = Self.blend(fur, Self.rgb(0x342036), 0.65)
            border = seam
            shadeLo = Self.blend(fur, Self.rgb(0x241c37), 0.69)
            shadeHi = Self.blend(fur, Self.rgb(0xfffbef), 0.86)
        }
        if look[1] != 0 { muzzle = bellyPaint }
        if look[2] != 0 {
            if look.isLining(coat) { peach = patternPaint } else { stripe = patternPaint }
        }
        if look[3] != 0 {
            iris = look[3]
            if coat == 0 { lid = iris }
        }
        if look[5] != 0 && coat == 3 { apricot = tipPaint }
    }

    func accessoryColour(_ id: Int, _ shade: Double) -> UInt32 {
        var col: UInt32
        switch id {
        case Self.buttonFootPart: col = footPaint
        case Self.nosePinkPart: col = Self.blend(peach, seam, 0.24)
        case Self.hatClothPart: col = hatPaint
        case Self.hatDarkPart: col = Self.blend(hatPaint, Self.rgb(0x3b213e), 0.27)
        case Self.hatTrimPart: col = Self.blend(hatPaint, Self.rgb(0xfff8da), 0.59)
        case Self.hatLightPart: col = Self.rgb(0xfff3b8)
        case Self.trimPart: col = Self.blend(neckPaint, Self.rgb(0xfff4dc), 0.59)
        case Self.neckDarkPart: col = Self.blend(neckPaint, Self.rgb(0x341e34), 0.42)
        case Self.charmPart: col = Self.rgb(0xffc341)
        default: col = neckPaint
        }
        return Self.blend(col, shade > 0 ? Self.rgb(0xfff8eb) : Self.rgb(0x24162f), abs(shade) * 0.23)
    }

    static func ellipse(_ x: Double, _ y: Double, _ rx: Double, _ ry: Double) -> Double {
        return (x * x) / (rx * rx) + (y * y) / (ry * ry)
    }

    func printedFace(_ x: Double, _ y: Double, _ z: Double, _ cin: UInt32) -> UInt32 {
        if originalSkin { return cin }
        var c = cin
        let ax = abs(x)
        if animal == nil && z > 0 {
            if coat == Self.redPanda {
                if look[0] != 0 { c = Self.blend(fur, Self.rgb(0xfff4df), 0.09 * Ease.ramp(y, 0.0, 14.0)) }
                if look[1] != 0 || look[0] != 0 || look[2] != 0 {
                    if Self.ellipse(ax - 10, y - 1, 6.8, 6.4) < 1
                        || (abs(ax - 10.1 + 0.31 * y) < 3.1 && y < 1 && y > -11) {
                        c = patternPaint
                    }
                    if Self.ellipse(ax, y + 6.6, 9.28, 7.6) < 1
                        || Self.ellipse(ax - 9.8, y - 9.3 + 0.21 * (ax - 9.8), 4.5, 2.45) < 1
                        || (ax - 0.23 * y > 12.5 && y < 7) {
                        c = bellyPaint
                    }
                }
            } else if look[1] != 0 && y < -3.4 + 0.018 * x * x && ax < 15.6 {
                c = bellyPaint
            }
        }
        // A printed mask goes underneath the cheek ovals. This keeps an
        // edited blush visible even when it happens to match the coat.
        if tintBlush && look.printType != .cheeks && z > 3 && y < 0 && ax > 7 && ax < 18,
           let a = animal {
            for mark in a.marks where mark.pigment == 4 && mark.includes(ax, y) {
                return patternPaint
            }
        }
        switch look.printType {
        case .natural: return c
        case .splash:
            if (Self.ellipse(x - 10, y - 5, 10.3, 12.4) < 1 && z > 1)
                || (Self.ellipse(x + 15, y + 4, 4.25, 3.5) < 1 && z > 1) {
                return overlayPaint
            }
        case .cap:
            if y > 6.5 + 0.023 * ax * ax || (z < 0 && y > 5) { return overlayPaint }
            if y > 3.7 + 0.023 * ax * ax && z > 0 { return bellyPaint }
        case .tips:
            if Self.ellipse(ax - 9, y - 8.3, 3.35, 1.89) < 1 && z > 1 { return overlayPaint }
        case .saddle:
            if (y > 6.87 - 0.022 * ax * ax && ax > 2 + 0.22 * y) || (z < 0 && y > 0) { return overlayPaint }
        default: break
        }
        if z < 1.5 { return c }
        switch look.printType {
        case .blaze:
            if y < 14 && ax < 1.2 + 0.038 * (y + 1) * (y + 1) { return bellyPaint }
            if y < -0.5 && ax < 7 - y { return bellyPaint }
            if ax > 5 && Self.ellipse(ax - 12, y - 2, 6.9, 7) < 1 { return overlayPaint }
        case .socks:
            if y < -4.9 + 0.15 * ax || Self.ellipse(x, y + 2, 5.3, 4.2) < 1 { return overlayPaint }
        case .domino:
            if Self.ellipse(ax - 10, y - 0.5 + 0.17 * (ax - 10), 8.25, 7.85) < 1 { return overlayPaint }
            if y > 8 && ax < 11 && y < 11 { return bellyPaint }
        case .freckles:
            if Self.ellipse(ax - 10.4, y + 5.3, 1.35, 1.22) < 1
                || Self.ellipse(ax - 14, y + 3.7, 1.23, 1.25) < 1
                || Self.ellipse(ax - 14.3, y + 7.2, 1.13, 1.2) < 1
                || Self.ellipse(x, y - 9.63, 2.8, 2.7) < 1 {
                return overlayPaint
            }
        case .cheeks:
            if animal?.ham != nil {
                return Self.blend(c, overlayPaint, felt(Self.ellipse(ax - 13.7, y + 5.27, 4.42, 2.65), 0.81) * Ease.ramp(z, 1.0, 6.0))
            }
            if Self.ellipse(ax - 13.6, y + 4.84, 4.14, 3.14) < 1 { return overlayPaint }
            if y > 9.4 && Self.ellipse(ax - 4.8, y - 12.28, 2.3, 3.79) < 1 { return overlayPaint }
        case .bib:
            if Self.ellipse(ax - 8.1, y - 0.2, 10.7, 11.2) < 1 || (y < -0.25 && ax < 16) { return bellyPaint }
            return fur
        case .ring:
            if (Self.ellipse(ax - 10, y, 9, 8.25) < 1 && Self.ellipse(ax - 10, y, 7, 6.3) > 1)
                || (abs(y - 10.5) < 1.4 && ax < 6) {
                return overlayPaint
            }
        default: break
        }
        return c
    }

    func printedBody(_ q: V, _ cin: UInt32) -> UInt32 {
        if animal?.ham != nil { return cin }
        if originalSkin { return cin }
        var c = cin
        let rel = q - hips
        let t = rel.dot(bodyFwd) * invLen
        let top = rel.dot(brow)
        let x = rel.dot(bodyAcr)
        if isBird {
            let b = body.inverse(q - V.mix(hips, chest, 0.42))
            if look.printType == .cheeks && b.z > 3 && Self.ellipse(abs(b.x) - 8, b.y + 4, 2.6, 2.8) < 1 { return patternPaint }
            if look.printType == .bib && b.z > 3 && Self.ellipse(b.x, b.y, 14, 16) > 1 && Self.ellipse(b.x, b.y, 17.36, 20) < 1 { return overlayPaint }
            if look.printType == .cap && b.y > 10 { return overlayPaint }
            if look.printType == .freckles && b.z > 0
                && (Self.ellipse(abs(b.x) - 6, b.y - 3, 2.2, 2.36) < 1 || Self.ellipse(b.x, b.y + 4.5, 2.2, 2.4) < 1) {
                return overlayPaint
            }
            return c
        }
        if animal == nil && coat == Self.redPanda && (look[0] != 0 || look[2] != 0 || look[4] != 0) {
            c = top < 2 ? footPaint : fur
        }
        if animal == nil && coat == Self.cameo && (look[0] != 0 || look[2] != 0) {
            c = Self.blend(fur, patternPaint, Ease.ramp(top, -3.0, 14.0))
        }
        if look[1] != 0 || look.printType == .socks || look.printType == .blaze {
            if top < -6.8 && t > 0.13 && abs(x) < 13.8 { return bellyPaint }
        }
        if look.printType == .splash
            && ((Self.ellipse(t - 0.29, top - 8, 0.39, 12) < 1 && x < 5)
                || (Self.ellipse(t - 0.89, top - 6, 0.29, 11.52) < 1 && x > 1)) {
            return overlayPaint
        }
        if look.printType == .saddle && top > -0.5 + 9.41 * (t - 0.25) * (t - 0.25) { return overlayPaint }
        if look.printType == .domino && top > 3 && t < 0.33 { return overlayPaint }
        if look.printType == .ring && top > 6.2 && t < 0.88 && Ease.fraction(3 * t + 0.55) < 0.44 { return overlayPaint }
        return c
    }

    func sockColour(_ q: V, _ leg: Int, _ c: UInt32) -> UInt32 {
        let r: Double
        if look.printType == .socks { r = 14 }
        else if let a = animal { r = max(9, a.socks) }
        else { r = 10 }
        let color: UInt32 = look[4] != 0 ? footPaint : (look.printType == .socks ? overlayPaint : bellyPaint)
        return Self.blend(color, c, Ease.ramp((q - paws[leg]).squared, r * r, (r + 2) * (r + 2)))
    }

    func printedTail(_ q: V, _ j: Int, _ shade: Double) -> UInt32 {
        let delta = tail[min(j + 1, Self.segments)] - tail[max(j - 1, 0)]
        let dist = (q - tail[j]).dot(delta) / max(delta.squared, 1.0)
        let t = Ease.limit((Double(j) + (j > 0 && j < Self.segments ? 2.0 : 1.0) * dist) / Double(Self.segments))
        let first: UInt32 = (coat == Self.redPanda || animal != nil || isPlume) ? fur : tailBase[j]
        let bands: Double = look.printType == .ring ? 6
            : coat == Self.redPanda ? 4.4
            : animal == nil ? 0 : (animal?.bands ?? 0)
        if bands > 0 {
            let ring = Ease.ramp(abs(Ease.fraction(t * bands + 0.32) - 0.5), 0.255, 0.193)
            return velvet(Self.blend(first, tipPaint, max(ring, Ease.ramp(t, 0.88, 0.92))), shade)
        }
        let end: UInt32 = (look.printType == .tips && look[5] == 0) ? overlayPaint : tipPaint
        return velvet(Self.blend(first, end, Ease.ramp(t, 0.66, 0.76)), shade)
    }
}