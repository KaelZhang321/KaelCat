import Foundation
import CoreGraphics

// Port of `src/CompanionCoats.cs` (PawCursor 2.1, MIT): the red panda and the
// Cameo Maine Coon share the paw solver and reactions. All extra fur is part
// of the depth-tested surface, including on turns and during grooming.
extension Cat {
    static let redPanda = 12
    static let cameo = 13
    static let coatCount = cameo + 1

    static let cream: UInt32 = 0xff000000 | 0xfff4da
    static let espresso: UInt32 = 0xff000000 | 0x38202a
    static let apricotTip: UInt32 = 0xff000000 | 0xf69b6e
    static let pearl: UInt32 = 0xff000000 | 0xfffdfa

    static func usesChirp(_ id: Int) -> Bool {
        return id == 1 || id == redPanda
    }

    var isPlume: Bool { coat == Self.redPanda || coat == Self.cameo }

    // The underside of a resting brush follows the floor even as its
    // thickness changes. Tuck it close to the backbone during a somersault.
    func brushProfile() {
        for i in 0...Self.segments {
            let u = Double(i) / Double(Self.segments)
            let fluff = coat == Self.redPanda
                ? 6.2 + 3.55 * Ease.ramp(u, 0.0, 0.48) - 2.85 * Ease.ramp(u, 0.72, 1.06)
                : 5.6 + 4.2 * Ease.ramp(u, 0.0, 0.56) - 5.6 * Ease.ramp(u, 0.73, 1.08)
            plumeRadius[i] = fluff * (1.0 - 0.29 * p.tuck)
        }
    }

    func brushFrame() {
        for i in 0...Self.segments {
            let delta = tail[min(i + 1, Self.segments)] - tail[max(i - 1, 0)]
            tailTangent[i] = delta.unit(body.nose)
        }
    }

    func brushCoat(_ x: Double, _ y: Double, _ z: Double, _ index: Int, _ shadeIn: Double) -> UInt32 {
        // Follow the curved centreline. Sub-segment interpolation avoids
        // bands hopping between the individual spheres of the brush.
        let a = tail[index]
        let t = tailTangent[index]
        let local = V(x, y, z) - a
        let at = local.dot(t)
        var shade = shadeIn
        if index > 0 && index < Self.segments {
            let normal = (local - t * at).unit(V.Z)
            shade = -0.24 * normal.x - 0.62 * normal.y + 0.74 * normal.z - 0.58
        }
        let u = Ease.limit((Double(index) / Double(Self.segments)) + at * (1.0 / 52.0))
        if coat == Self.redPanda {
            let ring = abs(Ease.fraction(4.4 * u - 0.36) - 0.5)
            let rust = Self.blend(Self.rgb(0xb64027), Self.rgb(0x793126), Ease.ramp(u, 0.42, 1.0))
            let rings = Ease.ramp(ring, 0.26, 0.19) * Ease.window(u, 0.12, 0.16, 0.84, 0.91)
            return velvet(Self.blend(rust, Self.rgb(0xffb864), rings), shade)
        }
        let top = (local - t * at).dot(body.up) / plumeRadius[index]
        let warm = Ease.ramp(top, -1.25, 0.62) * Ease.ramp(u, 1.07, 0.58)
        return velvet(Self.blend(Self.pearl, Self.apricotTip, 0.14 + 0.80 * warm), shade)
    }

    func companionEars(_ sign: Int, _ fold: Double, _ spread: Double) {
        let s = Double(sign)
        let k = sign > 0 ? 1 : 0
        let panda = coat == Self.redPanda
        // Fold the ears into the coat on the way into a roll. The long tips
        // travel with the head instead of acting as a second floor contact.
        let h = headSize * (1.0 - 0.62 * p.tuck)
        let basePoint = head + face.project(s * (panda ? 13.9 : 12.2), panda ? 9.5 : 9.0, -2.0) * headSize * (1.0 - 0.36 * p.tuck)
        let frame = face.turn(0.0, -fold, -s * (spread + (panda ? 0.42 : 0.17)))
        earBasis[k] = frame
        earOrigin[k] = basePoint
        if panda {
            // A round, cream-edged cup with a dark inset. The pigment and
            // shell both pivot about the same point on an ear flick.
            oval(basePoint + frame.up * (5.0 * h), frame, 7.55 * h, 9.15 * h, 4.35 * h, Self.earPart)
            return
        }
        // Tall triangular ears with a fine tuft that flexes at the tip.
        for j in 0...20 {
            let u = Double(j) * 0.05
            let width = 9.1 - 7.2 * u + 1.75 * Ease.pulse(u, 0.68, 0.33)
            let q = basePoint + frame.project(s * u * 0.7, 20.5 * u, 0.0) * h
            oval(q, frame, width * h, 2.25 * h, (7.8 - 6.2 * u) * h, Self.earPart)
        }
        for i in 0...8 {
            let u = Double(i) / 8.0
            let lean = 2.4 + 1.5 * spread + 0.7 * sin(beat * 3.1 + 0.4 * s)
            let q = basePoint + frame.project(s * (0.7 + u * u * lean), 20.0 + 7.2 * u, -0.9 * u) * h
            oval(q, frame, (2.02 - 1.15 * u) * h, 1.55 * h, (1.65 - 1.04 * u) * h, Self.earPart)
        }
    }

    func earCoat(_ x: Double, _ y: Double, _ z: Double, _ shade: Double) -> UInt32 {
        let k = ((x - head.x) * face.side.x + (y - head.y) * face.side.y + (z - head.z) * face.side.z) > 0 ? 1 : 0
        let e = earBasis[k].inverse(V(x, y, z) - earOrigin[k]) * (invHead / (1.0 - 0.62 * p.tuck))
        if coat == Self.redPanda {
            let d = e.x * e.x / 23.0 + (e.y - 5.6) * (e.y - 5.6) / 34.0
            let inner = Self.blend(Self.espresso, Self.rgb(0x945045), Ease.ramp(e.y, 9.0, 1.0))
            return velvet(Self.blend(Self.cream, inner, Ease.ramp(d, 1.13, 0.78) * Ease.ramp(e.z, 1.5, 2.2)), shade)
        }
        var outer = Self.blend(Self.rgb(0xffdec1), stripe, Ease.ramp(e.y, 2.0, 21.0))
        outer = Self.blend(outer, Self.rgb(0xa14c39), Ease.ramp(e.y, 19.0, 25.0))
        let width = 5.4 - 0.265 * e.y
        let lining = Ease.ramp(abs(e.x) - width, 0.6, -0.5) * Ease.ramp(e.y, 1.0, 5.0) * Ease.ramp(e.z, 0.8, 1.85)
        return velvet(Self.blend(outer, Self.rgb(0xf68886), lining), shade)
    }

    func faceFluff(_ sign: Int) {
        let s = Double(sign)
        let h = headSize
        let panda = coat == Self.redPanda
        // Keep room between the cheek and the paw as it sweeps past.
        let fold = Ease.limit(p.groom * s) * 0.65 + 0.42 * p.tuck
        let reach = 1.0 - Ease.limit(fold)
        let cheek = head + face.project(15.4 * s, -4.0, 2.6) * h
        oval(cheek, face, (5.4 + 1.3 * reach) * h, 7.9 * h, 8.7 * h, Self.skullPart)
        if panda {
            // A short projecting snout. Keep the local face mask on it.
            oval(head + face.project(s * 2.25, -5.5, 14.0) * h, face, 5.4 * h, 4.4 * h, 4.9 * h, Self.skullPart)
            return
        }
        for i in 0..<2 {
            let ii = Double(i)
            let start = head + face.project((15.4 - 2.0 * ii) * s, -2.0 - 5.0 * ii, 1.8) * h
            for j in 0...10 {
                let u = Double(j) * 0.1
                let r = 5.5 - 4.55 * u
                let q = start + face.project(s * u * (10.7 - 1.1 * ii) * reach, -(3.3 + 2.2 * ii) * u * u, -1.9 * u) * h
                oval(q, face, r * h, r * h, 1.42 * r * h, Self.skullPart)
            }
        }
    }

    func ruff() {
        // The mane belongs to the neck, so a head tilt doesn't pull the bib
        // across the forelegs. Compress the long fur when the chin tucks in.
        let open = Ease.ramp((head - chest).length, 15.0, 29.0) * (1.0 - 0.66 * p.tuck)
        let neck = V.mix(chest, head, 0.29) + body.nose * (2.8 * stand)
        round(neck, 15.6 + 2.9 * open, Self.trunkPart)
        for i in -1...1 {
            let fi = Double(i)
            let v = neck + body.project(fi * 9.0, -2.0, 9.0) * stand
            for j in 0...6 {
                let u = Double(j) / 6.0
                let q = v + body.project(fi * 6.8 * u, -(17.0 - 5.0 * abs(fi)) * u, 1.55 * u) * stand * open
                round(q, 7.9 - 6.1 * u, Self.trunkPart)
            }
        }
    }

    func pandaFace(_ x: Double, _ y: Double, _ z: Double) -> UInt32 {
        // Local face coordinates keep the mask on the front of the head.
        let red = Self.blend(fur, Self.rgb(0xe4682c), Ease.ramp(y, 1.0, 14.0))
        let cheek = Ease.ramp(x - 0.23 * y, 10.7, 15.0) * Ease.ramp(y, 11.0, 1.0) * Ease.ramp(z, -9.0, 2.0)
        var col = Self.blend(red, Self.cream, cheek)
        if z < 1.0 { return col }
        let front = Ease.ramp(z, 1.0, 8.0)
        let hood = (x - 10.0) * (x - 10.0) / 43.0 + (y - 1.0) * (y - 1.0) / 35.0
        let tear = Ease.ramp(abs(x - 10.1 + 0.31 * y), 4.6, 2.5) * Ease.ramp(y, 3.0, -1.0) * Ease.ramp(y, -13.0, -7.0)
        let mask = max(Ease.ramp(hood, 1.4, 0.65), tear)
        col = Self.blend(col, Self.rgb(0x702e27), mask * front)
        let bib = x * x / 86.0 + (y + 6.6) * (y + 6.6) / 58.0
        let sdx = x - 9.8
        let sdy = y - 9.3 + 0.21 * sdx
        let spot = sdx * sdx / 20.0 + sdy * sdy / 5.7
        return Self.blend(col, Self.cream, max(Ease.ramp(spot, 1.23, 0.70), Ease.ramp(bib, 1.26, 0.84)) * front)
    }

    func cameoFace(_ x: Double, _ y: Double, _ z: Double) -> UInt32 {
        // A pale silver base, with red tipping on the crown and temples.
        let sides = Ease.ramp(x, 10.0, 17.0) * Ease.ramp(y, -9.0, 6.0) * Ease.ramp(z, -1.0, 8.0)
        let part = Ease.ramp(x, 0.0, 5.0)
        let edge = 6.5 - 3.2 * part - 0.15 * z
        let cap = Ease.ramp(y, edge - 3.0, edge + 8.0)
        let backCap = Ease.ramp(z, 5.0, -5.0) * Ease.ramp(y, -9.0, 8.0)
        let tint = max(0.72 * sides, max(cap, backCap))
        let coatColor = Self.blend(Self.pearl, Self.apricotTip, tint)
        if z < 2.0 { return coatColor }
        let furrow = abs(x - 0.29 * (y - 6.0))
        let tufts = Ease.ramp(furrow, 2.3, 0.38) * Ease.ramp(y, 4.2, 10.8) * Ease.ramp(z, 1.0, 8.0)
        return Self.blend(coatColor, stripe, 0.52 * tufts)
    }

    func plumeBody(_ along: Double, _ high: Double) -> UInt32 {
        if coat == Self.redPanda {
            let backEdge = Ease.ramp(high + 0.65 - 3.2 * along, -3.2, 2.0)
            let chestColor = Self.blend(Self.espresso, Self.rgb(0x6b342d), Ease.ramp(along, 0.78, 1.94))
            return Self.blend(chestColor, fur, backEdge)
        }
        let saddle = Ease.ramp(high, -6.0, 14.0) * Ease.ramp(along, 1.35, 0.22)
        let bib = Self.blend(Self.rgb(0xffe9dc), Self.pearl, Ease.ramp(along, 0.45, 1.05))
        return Self.blend(bib, Self.apricotTip, saddle)
    }
}