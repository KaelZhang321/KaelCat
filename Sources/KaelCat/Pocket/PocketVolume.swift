import Foundation
import CoreGraphics

extension Pocket.Art {
    // The front artwork is a material chart. At rest its coordinates are the exact
    // original drawing; under rotation each visible ray reads a different UV.
    static func onFace(_ kind: Pocket.Kind) -> Bool {
        return (kind.rawValue >= Pocket.Kind.white.rawValue && kind.rawValue <= Pocket.Kind.lens.rawValue)
            || kind == .faceTrim
    }

    struct View {
        let cosY: Double
        let sinY: Double
        let cosP: Double
        let sinP: Double
        let turn: Double
        let nod: Double

        init(id: Int, frame f: Pocket.Frame) {
            // Keep the face within the aperture of its costume. A scarf, beard,
            // visor and brim all have different clearance on the supplied sheet.
            var side = 0.905
            var up = 0.94
            let clampedYaw = Pocket.MathEx.clamp(f.yaw, -55.0, 55.0)
            let clampedPitch = Pocket.MathEx.clamp(f.pitch, -16.0, 16.0)
            self.turn = sin(clampedYaw * Double.pi / 180.0)
            self.nod = sin(clampedPitch * Double.pi / 180.0)

            switch id {
            case 0, 2, 3:
                // Leave room for the low, right-heavy mouth when looking down.
                let corner = Pocket.MathEx.smooth(0, 48, f.yaw) * Pocket.MathEx.smooth(-1, 13, f.pitch)
                let awe = id == 0 ? f.awe : (id == 2 ? 1.0 : 0.0)
                let grin = id == 0 ? f.grin : (id == 3 ? 1.0 : 0.0)
                side -= (0.075 + 0.19 * corner) * awe + 0.075 * grin
                up -= (0.13 + 0.35 * corner) * awe + 0.13 * grin
            case 5, 6:
                side = 0.51; up = 0.45
            case 7, 11:
                side = 0.57; up = 0.51
            case 9:
                side = 0.45; up = f.pitch < 0 ? 0.09 : 0.55
            case 13:
                side = 0.49; up = 0.18
            case 23:
                side = 0.35; up = 0.63
            case 20, 21, 22:
                side = 0.74
            case 31:
                side = 0.75
            case 32, 33:
                side = 0.39; up = 0.44
            case 34, 26:
                side = 0.838
            case 35:
                side = 0.68; up = f.pitch < 0 ? 0.06 : 0.46
            case 37, 38:
                side = 0.7; up = 0.53
            default:
                if id > 3 && id < 17 { side = 0.69; up = 0.68 }
            }

            let yaw = clampedYaw * side * (Double.pi / 180.0)
            let pitch = clampedPitch * up * (Double.pi / 180.0)
            self.cosY = cos(yaw)
            self.sinY = sin(yaw)
            self.cosP = cos(pitch)
            self.sinP = sin(pitch)
        }
    }

    // A lathed body under an orthographic camera. For each scanline the silhouette
    // gives the radius of a circular section. Depth is the front root of x²+z²=r².
    // Store camera-space positions, positive depth and a normal per covered sample.
    // Material lookup and lighting stay independent of the output size and monitor DPI.
    final class Body {
        private struct Sample {
            var x: Float
            var y: Float
            var z: Float
            var nx: Float
            var ny: Float
            var nz: Float
            var shade: Float
            var offset: Int
            var color: UInt32
            var lit: UInt32
        }

        private let core: Pocket.Piece
        private let id: Int
        private let w: Int
        private let h: Int
        private let density: Int
        private let fw: Int
        private let fh: Int
        private let centerX: Float
        private let centerY: Float
        private let ry: Float
        private let fx: Int
        private let fy: Int
        private let radius: [Float]
        private var front: [Sample]
        private let face: PixelBuffer
        private let frame: PixelBuffer
        private let decals: [Pocket.Piece]

        private var previous = Pocket.Frame()
        private var previousPrint = Pocket.Frame()
        private var initialized = false
        private var litAngle: Double = 0
        private var contact: Double = 0
        private var cachedImage: CGImage?

        private static func sameUV(_ a: Pocket.Frame, _ b: Pocket.Frame, _ id: Int) -> Bool {
            // Idle breathing, moving joints and dust don't change the surface print.
            return abs(a.lookX - b.lookX) < 0.003 && abs(a.lookY - b.lookY) < 0.003 &&
                (id != 0 || (a.awe == b.awe && a.grin == b.grin)) &&
                abs(a.lid - b.lid) < 0.0009 && abs(a.drowse - b.drowse) < 0.002 &&
                abs(a.wow - b.wow) < 0.002 && abs(a.blush - b.blush) < 0.002 &&
                abs(a.beat - b.beat) < 0.002 && abs(a.sway - b.sway) < 0.002 &&
                ((id != 26 && id != 34 && id != 35) || abs(a.bend - b.bend) < 0.3) &&
                (id != 4 || (a.cheer == 0 && b.cheer == 0) || a.time == b.time)
        }

        init(model: Pocket.Figure, costume: Int) {
            self.id = costume
            var foundCore: Pocket.Piece?
            var foundDecals = [Pocket.Piece]()
            for p in model.pieces {
                if p.kind == .core { foundCore = p }
                if Pocket.Art.onFace(p.kind) { foundDecals.append(p) }
            }
            guard let corePiece = foundCore, !foundDecals.isEmpty else {
                fatalError("Missing body or UV layers for costume \(costume).")
            }
            self.core = corePiece
            self.decals = foundDecals
            let cw = corePiece.pixels.width
            let ch = corePiece.pixels.height
            self.w = cw
            self.h = ch
            let dens = Int((Double(cw) / corePiece.width).rounded(.toNearestOrEven))
            self.density = dens

            var left = 180.0, top = 180.0, right = 0.0, bottom = 0.0
            for p in foundDecals {
                left = min(left, p.x)
                top = min(top, p.y)
                right = max(right, p.x + p.width)
                bottom = max(bottom, p.y + p.height)
            }
            if costume == 0 {
                // Both expression plates live on this one orange surface.
                // Allow for a raised brow and for the lower tip of the tongue.
                left = min(left, 70.0)
                top = min(top, 76.0)
                right = max(right, 119.0)
                bottom = max(bottom, 146.0)
            }
            // Padding covers brow raises, angled mouths, blinks and glasses bounce.
            let densD = Double(dens)
            let fxVal = Int(floor((left - 7.0) * densD))
            let fyVal = Int(floor((top - 8.0) * densD))
            let fwVal = Int(ceil((right + 7.0) * densD)) - fxVal
            let fhVal = Int(ceil((bottom + 8.0) * densD)) - fyVal
            self.fx = fxVal
            self.fy = fyVal
            self.fw = fwVal
            self.fh = fhVal

            let faceBuf = PixelBuffer(width: fwVal, height: fhVal)
            faceBuf.context.interpolationQuality = .medium
            faceBuf.context.translateBy(x: CGFloat(-fxVal), y: CGFloat(-fyVal))
            faceBuf.context.scaleBy(x: CGFloat(dens), y: CGFloat(dens))
            self.face = faceBuf
            self.frame = PixelBuffer(width: cw, height: ch)

            let src = corePiece.pixels.pixels
            let cX = Float(corePiece.pinX * densD)
            let cY = Float(corePiece.pinY * densD)
            self.centerX = cX
            self.centerY = cY
            let cx = cX - Float(corePiece.x * densD)
            let cy = cY - Float(corePiece.y * densD)

            var half = [Float](repeating: 0, count: ch)
            var largest: Float = 0
            var highest: Float = 0
            for y in 0..<ch {
                var mass: UInt32 = 0
                let row = y * cw
                for x in 0..<cw {
                    mass += src[row + x] >> 24
                }
                if mass == 0 { continue }
                half[y] = Float(mass) / 510.0
                highest = max(highest, abs(Float(y) + 0.5 - cy) + 0.5)
                largest = max(largest, half[y])
            }

            // All costume balls and hood openings have analytical radii. The original
            // round-bottom sprout has a flatter base, so retain its authored profile.
            var sprout = costume < 4 || (costume >= 17 && costume <= 24)
            if abs(Double(largest) - 54.0 * densD * corePiece.factor) > 2.1 { sprout = false }
            let round = costume >= 25
            var ryVal = Float(densD * corePiece.factor * (round ? 59.5 : sprout ? 50.95 : 46.0))
            if abs(highest - ryVal) > 2.8 { ryVal = highest }
            var rxVal = Float(densD * corePiece.factor * (round ? 59.5 : sprout ? 54.0 : 49.0))
            if abs(largest - rxVal) > 2.8 { rxVal = largest }
            self.ry = ryVal

            var rad = [Float](repeating: 0, count: ch + 1)
            var samples = [Sample]()
            samples.reserveCapacity(cw * ch)

            for y in 0..<ch {
                let dy = (Float(y) + 0.5 - cy) / ryVal
                let band = sqrt(max(0.0001, 1.0 - dy * dy))
                let r = sprout ? max(half[y], 0.001) : rxVal * band
                // Radius of the material chart before latitude foreshortening.
                rad[y] = (sprout && band > 0.14) ? r / band : rxVal
                var slope: Float = 0
                if sprout && y >= 3 && y < ch - 3 {
                    slope = (half[y + 3] - half[y - 3]) / 6.0
                }
                let row = y * cw
                for x in 0..<cw {
                    let at = row + x
                    let rgba = src[at]
                    if rgba < 0x01000000 { continue }
                    let t = max(-1.0, min(1.0, (Float(x) + 0.5 - cx) / r))
                    let z = sqrt(max(0.0, 1.0 - t * t))
                    var nx = t * band
                    var nz = z * band
                    var ny = dy
                    if sprout {
                        let cs = 1.0 / sqrt(1.0 + slope * slope)
                        nx = t * cs
                        ny = -slope * cs
                        nz = z * cs
                    }
                    var occlusion: Float = 0
                    if sprout {
                        let cone = t * band / 0.46
                        let shadeVal = max(0.0, 1.0 - cone * cone) * max(0.0, 1.0 - (dy + 1.0) * 5.5)
                        occlusion = 0.104 * shadeVal
                    } else if costume < 17 || costume >= 32 {
                        occlusion = (1.0 - nz) * 0.068
                        if costume == 5 || costume == 6 || costume == 9 || costume == 13 || costume == 35 {
                            let lip: Float = costume == 35 ? -0.36 : costume == 13 ? -0.42 : costume == 9 ? -0.53 : -0.69
                            let fVal = min(1.0, max(0.0, 1.0 - (dy - lip) * 6.2))
                            occlusion += 0.13 * fVal * fVal
                        }
                    }
                    samples.append(Sample(
                        x: t * band, y: dy, z: z * band,
                        nx: nx, ny: ny, nz: nz,
                        shade: occlusion, offset: at, color: rgba, lit: 0
                    ))
                }
            }
            rad[ch] = rad[ch - 1]
            self.radius = rad
            self.front = samples
        }

        private func stamp(_ p: Pocket.Piece, _ m: Pocket.Joint, _ opacity: Double) {
            if opacity <= 0.001 { return }
            guard let img = p.pixelsImage else { return }
            let p0 = m.map(p.x, p.y)
            let p1 = m.map(p.x + p.width, p.y)
            let p2 = m.map(p.x, p.y + p.height)
            let ink = face.context
            if opacity >= 0.999 {
                ink.drawImageParallelogram(img, topLeft: p0, topRight: p1, bottomLeft: p2)
            } else {
                ink.saveGState()
                ink.setAlpha(CGFloat(opacity))
                ink.drawImageParallelogram(img, topLeft: p0, topRight: p1, bottomLeft: p2)
                ink.restoreGState()
            }
        }

        private static func layer(_ plate: Pocket.Figure, _ kind: Pocket.Kind) -> Pocket.Piece {
            for part in plate.pieces {
                if part.kind == kind { return part }
            }
            fatalError("Missing expression layer \(kind)")
        }

        private func expressMouth(_ neutral: Pocket.Piece, _ f: Pocket.Frame, _ plate: Pocket.Figure, _ pose: Int, _ strength: Double) {
            let isWow = pose == Pocket.Shelf.starEyes
            let lip = Body.layer(plate, .mouth)
            let m = Pocket.Art.animate(lip, f, pose)
            if strength >= 0.997 {
                stamp(lip, m, 1.0)
            } else if strength <= 0.003 {
                stamp(neutral, Pocket.Art.animate(neutral, f, 0), 1.0)
            } else {
                Pocket.Art.Lip.tween(face.context, rest: Pocket.Art.animate(neutral, f, 0), target: m, wow: isWow, t: strength)
            }
        }

        private func paintUV(_ f: Pocket.Frame) {
            face.clear()
            var eyes: Pocket.Piece?
            let closed = Pocket.Art.ease(0.58, 0.865, f.lid)
            let strength = id == Pocket.Shelf.classic ? max(f.awe, f.grin) : 0.0
            let pose = f.awe > f.grin ? Pocket.Shelf.starEyes : Pocket.Shelf.toothSmile
            // Read only the needed face layers. The root, skin, lighting,
            // contacts, leaf springs and gaze continue on the same actor.
            let plate: Pocket.Figure? = strength > 0 ? Pocket.Wardrobe.get(pose) : nil

            for p in decals {
                let eye = p.kind == .white || p.kind == .iris
                if !eye, let e = eyes {
                    if closed > 0 {
                        Pocket.Art.lids(face.context, e, f, Pocket.Art.animate(e, f, id), closed)
                    }
                    eyes = nil
                }
                if p.kind == .white { eyes = p }
                if eye && closed >= 1.0 { continue }
                let m = Pocket.Art.animate(p, f, id)
                if let pl = plate, p.kind == .iris, pose == Pocket.Shelf.starEyes {
                    let gold = Pocket.Art.ease(0.08, 0.82, strength)
                    if gold < 1.0 { stamp(p, m, 1.0) }
                    stamp(Body.layer(pl, .iris), m, gold)
                } else if let pl = plate, p.kind == .mouth {
                    if pose == Pocket.Shelf.toothSmile {
                        let brow = Body.layer(pl, .brow)
                        let lift = Pocket.Joint(90.0, 86.0, 0, 1.0, 1.0, 0, -3.0 * (1.0 - strength))
                        stamp(brow, lift.with(Pocket.Art.animate(brow, f, pose)), Pocket.Art.ease(0.05, 0.86, strength))
                    }
                    expressMouth(p, f, pl, pose, strength)
                } else {
                    stamp(p, m, 1.0)
                }
            }
            if let e = eyes, closed > 0 {
                Pocket.Art.lids(face.context, e, f, Pocket.Art.animate(e, f, id), closed)
            }
            face.context.flush()
        }

        @inline(__always)
        private static func mix(_ a: UInt32, _ b: UInt32, _ t: Int) -> UInt32 {
            // Pairs of packed 8-bit channels, bilinear filtering in premultiplied space.
            let mask: UInt32 = 0x00ff00ff
            let i = UInt32(256 - t)
            let j = UInt32(t)
            let lo = (((a & mask) &* i &+ (b & mask) &* j &+ 0x00800080) >> 8) & mask
            let hi = (((a >> 8) & mask) &* i &+ ((b >> 8) & mask) &* j &+ 0x00800080) & 0xff00ff00
            return lo | hi
        }

        @inline(__always)
        private static func bilinear(_ tex: UnsafePointer<UInt32>, _ width: Int, _ u: Float, _ v: Float) -> UInt32 {
            let x = Int(u)
            let y = Int(v)
            let tx = Int((u - Float(x)) * 256.0)
            let ty = Int((v - Float(y)) * 256.0)
            let p = tex + x + y * width
            return mix(mix(p[0], p[1], tx), mix(p[width], p[width + 1], tx), ty)
        }

        @inline(__always)
        private static func lit(_ c: UInt32, _ diffuse: Float, _ shine: Float, _ warm: Float, _ bounce: Float) -> UInt32 {
            let a = c >> 24
            let af = Float(a)
            let k = af * (1.0 / 255.0)
            let gloss = k * shine
            let red = Float((c >> 16) & 255) * diffuse + gloss + k * warm
            let green = Float((c >> 8) & 255) * diffuse + gloss * 0.962 + k * bounce * 0.86
            let blue = Float(c & 255) * diffuse + gloss * 0.92 + k * bounce
            let r: UInt32 = red <= 0 ? 0 : (red >= af ? a : UInt32(red))
            let g: UInt32 = green <= 0 ? 0 : (green >= af ? a : UInt32(green))
            let b: UInt32 = blue <= 0 ? 0 : (blue >= af ? a : UInt32(blue))
            return (a << 24) | (r << 16) | (g << 8) | b
        }

        // Camera-space soft key, broad fill, grazing rim and a small warm bounce
        // from the ground. The toy carries its print as it rolls, the light stays put.
        @inline(__always)
        private static func shade(_ s: Sample, _ cs: Float, _ sn: Float, _ floor: Float) -> UInt32 {
            let x = s.nx * cs - s.ny * sn
            let y = s.nx * sn + s.ny * cs
            let z = s.nz
            let ndl = 0.63 * z - 0.47 * x - 0.62 * y
            var d = 0.858 + 0.176 * ndl + 0.029 * z
            var highlight = 0.801 * z - 0.378 * x - 0.46 * y
            if highlight < 0 { highlight = 0 }
            highlight *= highlight; highlight *= highlight; highlight *= highlight
            highlight *= highlight
            let spec = highlight * (11.0 + 17.0 * highlight * highlight)
            var edge = 1.0 - z
            edge *= edge
            let rim = edge * (29.0 - 12.0 * y)
            let below: Float = y > 0 ? y * y : 0
            let contactVal = floor * below * below
            d -= contactVal * 0.076 + s.shade
            return lit(s.color, d, spec + rim, below * 20.0, edge * 7.0 + below * 3.8)
        }

        @inline(__always)
        private static func over(_ color: UInt32, _ printColor: UInt32, _ edge: Float) -> UInt32 {
            let a = printColor >> 24
            let inv = Float(255 - a) * (1.0 / 255.0)
            let light: Float = 0.89 + 0.11 * edge
            let rf = Float((color >> 16) & 255) * inv + Float((printColor >> 16) & 255) * light + 0.5
            let gf = Float((color >> 8) & 255) * inv + Float((printColor >> 8) & 255) * light + 0.5
            let bf = Float(color & 255) * inv + Float(printColor & 255) * light + 0.5
            let r = min(UInt32(255), rf <= 0 ? 0 : UInt32(rf))
            let g = min(UInt32(255), gf <= 0 ? 0 : UInt32(gf))
            let b = min(UInt32(255), bf <= 0 ? 0 : UInt32(bf))
            return 0xff000000 | (r << 16) | (g << 8) | b
        }

        private func project(_ v: View, relight: Bool) {
            let cp = Float(v.cosP)
            let sp = Float(v.sinP)
            let cy = Float(v.cosY)
            let sy = Float(v.sinY)
            let mr = centerY - Float(fy) - 0.5
            let mc = centerX - Float(fx) - 0.5
            let row0 = centerY - Float(core.y * Double(density)) - 0.5
            let radAngle = litAngle * Double.pi / 180.0
            let cs = Float(cos(radAngle))
            let sn = Float(sin(radAngle))
            let floorVal = Float(contact)

            let dst = frame.pixels
            let tex = UnsafePointer<UInt32>(face.pixels)
            let fhLim = Float(fh - 1)
            let fwLim = Float(fw - 1)
            let hLim = Float(h - 1)
            let faceW = fw
            let sampleCount = front.count

            front.withUnsafeMutableBufferPointer { buf in
                radius.withUnsafeBufferPointer { ring in
                    guard let src = buf.baseAddress, let ringPtr = ring.baseAddress else { return }
                    if relight {
                        for i in 0..<sampleCount {
                            src[i].lit = Body.shade(src[i], cs, sn, floorVal)
                        }
                    }
                    for i in 0..<sampleCount {
                        let s = src[i]
                        var pixel = s.lit
                        // Inverse pitch then yaw. The negative root is the hidden back
                        // of the surface, so its features can never shine through.
                        let y = cp * s.y - sp * s.z
                        let b = mr + y * ry
                        if b >= 0 && b < fhLim && s.color >= 0xff000000 {
                            let z = sp * s.y + cp * s.z
                            let az = sy * s.x + cy * z
                            let row = row0 + y * ry
                            if az > 0 && row >= 0 && row < hLim {
                                let j = Int(row)
                                let r = ringPtr[j] + (ringPtr[j + 1] - ringPtr[j]) * (row - Float(j))
                                let a = mc + (cy * s.x - sy * z) * r
                                if a >= 0 && a < fwLim {
                                    let printPixel = Body.bilinear(tex, faceW, a, b)
                                    if printPixel >= 0x01000000 {
                                        pixel = Body.over(pixel, printPixel, s.nz)
                                    }
                                }
                            }
                        }
                        dst[s.offset] = pixel
                    }
                }
            }
        }

        func render(f: Pocket.Frame, v: View, degrees: Double) -> CGImage? {
            let same = initialized && Body.sameUV(f, previousPrint, id)
            let angle = degrees.rounded(.toNearestOrEven)
            let ground = ((1.0 - Pocket.MathEx.sat(f.height / 21.0)) * 18.0).rounded(.toNearestOrEven) / 18.0
            let relight = !initialized || angle != litAngle || ground != contact
            if !relight && same && abs(f.yaw - previous.yaw) < 0.025 &&
                abs(f.pitch - previous.pitch) < 0.025, let img = cachedImage {
                return img
            }
            if !same {
                paintUV(f)
                previousPrint = f
            }
            litAngle = angle
            contact = ground
            project(v, relight: relight)
            previous = f
            initialized = true
            let img = frame.makeCGImage()
            cachedImage = img
            return img
        }
    }

    static func shape(_ model: Pocket.Figure, _ id: Int) -> Body {
        if let existing = model.surface { return existing }
        let body = Body(model: model, costume: id)
        model.surface = body
        return body
    }
}
