import Foundation
import CoreGraphics

extension Pocket {
    // Coordinates inside an original illustration are preserved. Only the joints are transformed.
    struct Joint {
        var a: Double
        var b: Double
        var c: Double
        var d: Double
        var x: Double
        var y: Double

        init(a: Double = 1, b: Double = 0, c: Double = 0, d: Double = 1, x: Double = 0, y: Double = 0) {
            self.a = a; self.b = b; self.c = c; self.d = d; self.x = x; self.y = y
        }

        init(_ px: Double, _ py: Double, _ degrees: Double, _ sx: Double, _ sy: Double, _ dx: Double, _ dy: Double) {
            let t = degrees * (Double.pi / 180.0)
            let cs = cos(t)
            let sn = sin(t)
            self.a = cs * sx
            self.b = sn * sx
            self.c = -sn * sy
            self.d = cs * sy
            self.x = px + dx - px * self.a - py * self.c
            self.y = py + dy - px * self.b - py * self.d
        }

        func with(_ m: Joint) -> Joint {
            return Joint(
                a: a * m.a + c * m.b,
                b: b * m.a + d * m.b,
                c: a * m.c + c * m.d,
                d: b * m.c + d * m.d,
                x: a * m.x + c * m.y + x,
                y: b * m.x + d * m.y + y
            )
        }

        func map(_ px: Double, _ py: Double) -> CGPoint {
            return CGPoint(x: a * px + c * py + x, y: b * px + d * py + y)
        }
    }

    enum Art {
        static let ink = PenKit.c(0x231b25)

        static func ease(_ a: Double, _ b: Double, _ v: Double) -> Double {
            return MathEx.smooth(a, b, v)
        }

        // Accessories pivot around their actual attachment points, not around the screen origin.
        static func animate(_ p: Piece, _ f: Frame, _ id: Int) -> Joint {
            let k = p.factor
            let direction: Double = p.pinX < 90.0 ? -1.0 : 1.0
            var x = 0.0, y = 0.0, angle = 0.0, sx = 1.0, sy = 1.0
            let joy = f.beat
            let sleepy = f.drowse
            let air = MathEx.sat(f.height / 30.0)
            let follow = f.bend
            let beat = f.sway
            let blink = MathEx.sat(f.lid)
            var faceX = f.lookX * k * 0.59
            var faceY = f.lookY * k * 0.49
            if id == 13 { faceY *= 0.25; faceX *= 0.6 }

            switch p.kind {
            case .leafL, .leafR, .leafC:
                let side: Double = p.kind == .leafL ? -1.0 : (p.kind == .leafR ? 1.0 : 0.0)
                // Alternating spring delays give each of the three leaves its own inertia.
                let spread = 3.3 * sin(f.time * 3.45) + 8.4 * f.landing - air * 7.1 + sleepy * 16.0 + 5.6 * joy
                angle = follow * (side == 0 ? 1.02 : 0.84) + side * spread + beat * 5.8
                angle += 1.6 * (sin(f.time * 4.2 + side * 0.93) - sin(side * 0.93))
                if id == 14 || id == 15 || id == 13 { angle *= 0.55 }
                sy = 1.0 - 0.075 * f.landing + 0.042 * air + 0.038 * f.wake

            case .white, .iris, .lens, .brow, .mouth:
                x = faceX
                y = faceY + 1.3 * k * sleepy
                if p.kind == .white || p.kind == .iris {
                    // Keep irises within their source whites. The glasses have their own layer.
                    let eyeRange = (id == 29 || id == 31 || id == 32 || id == 37) ? 0.48 : 0.89
                    if p.kind == .iris {
                        x += k * f.lookX * eyeRange
                        y += k * f.lookY * eyeRange * (1.0 - blink) * 0.74
                    }
                    sy = (1.0 - 0.94 * blink) * (1.0 + 0.061 * f.wow - 0.08 * f.blush) * (1.0 - 0.94 * ease(0.6, 0.862, blink))
                    y += blink * 1.22 * k
                    // The star eyes and their lids must clear the high right lip.
                    if id == 2 { y -= 4.25 * k }
                    if id == 3 { y -= 1.55 * k }
                    if id == 0 { y -= (4.25 * f.awe + 1.55 * f.grin) * k }
                } else if p.kind == .brow {
                    y -= k * (1.55 * f.wow + 0.8 * joy + (id == 3 ? 1.55 : 0.0))
                } else if p.kind == .lens {
                    y += min(1.7, abs(follow) * 0.058) * k
                } else {
                    x *= 0.87
                    if id == 2 {
                        // Wow's asymmetric mouth opens DOWN from the upper lip
                        // (y=103 in the drawing), not around the tongue at y=124.
                        // The lip stays clear of the eyes even at full expression.
                        let open = 0.91 + 0.054 * joy + 0.069 * f.wow - 0.105 * sleepy
                        return Joint(p.pinX, p.pinY - 21.0 * k, 1.05 * beat, 0.965, open, x, y + 5.0 * k)
                    }
                    if id == 3 {
                        return Joint(
                            p.pinX, p.pinY - 8.0 * k, 1.1 * beat, 1.0,
                            1.0 + 0.09 * joy + 0.06 * f.wow - 0.1 * sleepy, x, y + 2.45 * k
                        )
                    }
                    sy = 1.0 + joy * 0.15 + f.wow * 0.15 - sleepy * 0.14
                    y += k * (f.wow - 0.65 * joy)
                    angle = 1.45 * beat
                    if id == 4 { sy += f.cheer * 0.16 * sin(f.time * 16.0) }
                }

            case .faceTrim:
                x = faceX
                y = faceY + 1.3 * k * sleepy

            case .rabbitEyes:
                sy = 1.0 - 0.92 * blink
                x = 4.7 * faceX
                y = 2.7 * faceY

            case .earL, .earR:
                angle = follow * 0.48 + direction * (5.7 * joy + 3.9 * air + 8.4 * sleepy + 4.9 * f.landing)
                if id == 4 { angle *= 0.33; y = 1.4 * beat }
                if id == 23 { angle += direction * sin(f.time * 3.0) * 2.25 }

            case .bell:
                angle = MathEx.clamp(-follow * 0.96 + 6.0 * beat + 2.5 * sin(f.time * 4.6), -22.0, 22.0)

            case .hat:
                angle = MathEx.clamp(follow * 0.43 + beat * 3.5, -10.0, 10.0) * k
                y = (-1.8 * air - 2.9 * f.wake + 1.25 * f.landing) * k
                if id == 17 || id == 35 { y = 0; angle *= 0.35 }

            case .tie, .lapel:
                angle = -0.52 * follow + 4.2 * beat
                sy = 1.0 + 0.097 * air + 0.061 * joy

            case .wingL, .wingR:
                let flap = sin(f.time * (13.0 + 5.2 * joy))
                angle = direction * (flap * (6.1 + 19.0 * air + 9.0 * joy) + 0.32 * follow) * (1.0 - sleepy)
                sx = 1.0 + 0.13 * flap * (1.0 - sleepy)

            case .tail:
                angle = sin(f.time * 3.16) * (6.0 + 3.2 * joy) - follow * 0.56
                if id == 32 || id == 33 { angle *= -1.0 }

            case .toyL, .toyR:
                angle = MathEx.clamp(follow * 0.55 - direction * beat * 11.0 + direction * joy * 6.0, -19.0, 19.0)
                y = -1.5 * joy

            case .handL, .handR:
                let extent: Double = id == 30 ? 60.0 : id == 16 ? 28.0 : id == 34 ? 32.0 : 13.0
                angle = -direction * (joy * 0.87 + air * 0.33 + f.tuck * 0.36) * extent + beat * extent * 0.29
                if id == 30 {
                    angle = direction * (joy * 0.95 + air * 0.24 + f.tuck * 0.27) * extent + beat * extent * 0.28
                }
                y = -joy * (id == 23 ? 1.1 : 3.1)

            case .shoeL, .shoeR:
                angle = direction * air * (10.0 + 8.0 * f.tuck) + beat * air * 5.0
                x = -direction * air * (1.0 + f.tuck * 1.8)
                y = -air * (1.7 + 2.6 * f.tuck + direction * beat * 0.9)

            case .flame:
                angle = 5.3 * sin(f.time * 11.6) + 4.0 * sin(f.time * 6.24) + 0.36 * follow
                sy = 1.0 + sin(f.time * 9.6) * 0.067

            case .light:
                if id != 15 {
                    let s = 1.0 + 0.24 * joy + 0.2 * f.wake
                    sx = s; sy = s
                }

            case .star:
                angle = follow * 0.52 + beat * 16.0
                let s = 1.0 + 0.14 * joy
                sx = s; sy = s

            case .fluff:
                angle = -follow * 0.65 + beat * 4.0
                y = 1.6 * f.landing - 1.8 * air

            case .badge:
                angle = 0.24 * follow

            default:
                break
            }
            return Joint(p.pinX, p.pinY, angle, sx, sy, x, y)
        }

        // Project attachment points using the same orientation as the printed face.
        // The shoes and the base stay planted until the spring has left the ground.
        static func attachment(_ p: Piece, _ f: Frame, _ id: Int, _ view: View) -> Joint {
            let local = animate(p, f, id)
            let side: Double = p.pinX < 90.0 ? -1.0 : 1.0
            let k = p.factor
            var z = 0.0, angle = 0.0, depth = 0.0, sx = 1.0, sy = 1.0, dx = 0.0, dy = 0.0
            let yaw = view.turn
            let loss = 1.0 - sqrt(1.0 - yaw * yaw)
            let nod = view.nod

            // A hood turns with the face but less than its inner print. Rim and
            // aperture share one pivot so the moving opening never leaves a gap.
            let dragon = id == 5 || id == 6
            let reach: Double
            if dragon { reach = 9.7 }
            else if id == 4 { reach = 4.4 }
            else if id == 8 { reach = 5.0 }
            else if id == 7 { reach = 8.2 }
            else if id == 9 { reach = 3.6 }
            else if id >= 10 && id <= 12 { reach = 9.1 }
            else if id == 14 { reach = 4.0 }
            else if id == 15 { reach = 6.0 }
            else if id == 16 { reach = 7.0 }
            else if id == 23 { reach = 2.0 }
            else if id == 34 { reach = 5.0 }
            else if id == 36 { reach = 4.8 }
            else if id == 39 { reach = 4.0 }
            else { reach = 0.0 }

            if p.kind == .opening || p.kind == .core {
                if reach == 0 { return local }
                let midY: Double
                if id == 8 { midY = 103 }
                else if id == 4 { midY = 80 }
                else if id == 7 { midY = 79 }
                else if id == 14 { midY = 71 }
                else if id == 15 { midY = 98 }
                else if id == 16 { midY = 75 }
                else if id == 23 { midY = 128 }
                else if id == 36 { midY = 86 }
                else if id == 39 { midY = 107 }
                else if id >= 10 && id <= 12 { midY = 113 }
                else { midY = 82 }
                return Joint(id == 39 ? 78.0 : 90.0, midY, 0, 1.0 - 0.135 * loss, 1.0, reach * yaw, reach * 0.6 * nod).with(local)
            }

            switch p.kind {
            case .hood:
                return Joint(
                    p.pinX, p.pinY, -yaw * (id >= 32 ? 2.5 : 1.1), 1.0, 1.0,
                    yaw * (id >= 32 ? 3.1 : 1.45), nod * 2.65 + (id == 32 || id == 33 ? 1.7 : 0.0)
                ).with(local)

            case .visor:
                z = reach + 1.4
                depth = 0.55
                if id >= 32 { z = 6.1 }
                dy = nod * (z * 0.72) + (id == 32 || id == 33 ? 1.7 : 0.0)
                if id == 9 { dy -= 1.35 + 4.0 * loss + 3.1 * max(0.0, -nod) }
                return Joint(
                    p.pinX, p.pinY, yaw * (id >= 32 ? -2.5 : 1.15),
                    1.0 - loss * (id >= 32 ? 0.11 : 0.245), 1.0, z * yaw, dy
                ).with(local)

            case .chest:
                return Joint(p.pinX, p.pinY, 0, 1.0 - 0.26 * loss, 1.0, yaw * (dragon ? 8.2 : 7.0), nod * 3.0).with(local)

            case .beard:
                return Joint(p.pinX, p.pinY, yaw * 1.04, 1.0 - 0.077 * loss, 1.0, yaw * 6.5, nod * 1.35).with(local)

            case .leafL, .leafR, .leafC:
                let center = p.kind == .leafC
                z = (center ? 5.3 : 1.8) * k + (id >= 4 && id <= 16 ? reach * 0.46 : 0.0)
                angle = yaw * (center ? 2.1 : -2.25)
                sx = 1.0 - loss * (center ? 0.36 : 0.49)
                sy = 1.0 - nod * (center ? 0.22 : 0.13)
                return Joint(
                    p.pinX, p.pinY, angle, sx, sy, z * yaw,
                    (dragon ? -3.9 : id == 8 ? 0.0 : (1.42 + loss * 2.35) * k) + nod * z * 0.65
                ).with(local)

            case .earL, .earR:
                z = id == 4 ? -6.0 : id == 23 ? -1.0 : -3.1
                depth = id == 23 ? 0.14 : 0.49
                sx = 1.0 - 0.42 * loss - 0.09 * side * yaw
                angle = yaw * 2.6

            case .wingL, .wingR, .tail:
                z = -7.0; depth = 0.48; sx = 1.0 - loss * 0.34

            case .tie, .lapel:
                z = (id >= 17 && id <= 19) ? 17.0 : id == 4 ? 7.0 : dragon ? 10.6 : 5.0
                depth = 0.51; sx = 1.0 - 0.38 * loss; angle = yaw * 3.1

            case .bell, .toyL, .toyR:
                z = id == 34 ? 4.0 : dragon ? 5.1 : 3.0; depth = 0.24; sx = 1.0 - loss * 0.21

            case .hat:
                if id == 35 {
                    return Joint(90.0, 88.0, 0, 1.0 - loss * 0.05, 1.0, yaw * 4.0, -1.8 - 3.5 * loss - 3.0 * max(0.0, -nod)).with(local)
                }
                if id == 17 {
                    return Joint(119.0, 65.0, yaw * 2.0, 1.0 - loss * 0.24, 1.0, 4.0 * yaw - loss * 9.0, 2.8 + 2.5 * yaw + loss * 4.0).with(local)
                }
                z = id == 23 ? 1.0 : 6.0
                depth = 0.37; sx = 1.0 - loss * 0.22; angle = yaw * 4.0

            case .fluff, .star:
                z = 2.0; depth = 0.32

            case .handL, .handR:
                if id == 32 || id == 33 {
                    return Joint(
                        p.pinX, p.pinY, side * (4.0 + loss * 9.0), 1.0 - 0.26 * loss, 1.0,
                        side * (1.5 + loss * 5.4), 0.9 + abs(nod) * 2.0
                    ).with(local)
                }
                z = id == 30 ? -1.0 : dragon ? 5.1 : 2.0
                depth = id == 30 ? 0.32 : 0.15
                sx = 1.0 - 0.27 * loss - side * yaw * 0.076

            case .nose:
                z = 24.0; depth = 1.0; sx = 1.0 - loss * 0.45

            default:
                return local
            }

            dx = z * yaw - loss * (p.pinX - 90.0) * depth
            dy = nod * (view.cosY * z - yaw * (p.pinX - 90.0) * depth)
            return Joint(p.pinX, p.pinY, angle, sx, sy, dx, dy).with(local)
        }

        static func drawScene(_ g: CGContext, _ scene: Scene) {
            for i in 0..<scene.count {
                let f = scene.actor(i).read()
                draw(context: g, model: scene.model(i), frame: f, x: f.foot.x, y: f.foot.y, unit: scene.unit)
            }
        }

        static func sceneBounds(scene: Scene) -> CGRect {
            return Scene.sceneBounds(for: scene)
        }

        static func lids(_ g: CGContext, _ p: Piece, _ f: Frame, _ m: Joint, _ opacity: Double) {
            let spread = p.halfEyes
            let k = p.factor
            let r = min(spread * 0.62, 5.85 * k)
            let arc = (-0.62 + 1.14 * ease(0.42, 0.80, f.drowse)) * r * opacity
            let color = PenKit.fade(ink, opacity)
            let lineWidth = CGFloat(max(1.15, 2.9 * k))

            g.saveGState()
            g.setStrokeColor(color.cgColor)
            g.setLineWidth(lineWidth)
            g.setLineCap(.round)
            for i in stride(from: -1, through: 1, by: 2) {
                let cx = p.pinX + Double(i) * spread
                let cy = p.pinY
                let mid = m.map(cx, cy)
                let l = m.map(cx - r, cy)
                let t = m.map(cx + r, cy)
                // The lid occupies the eye centre line after the open eye has collapsed.
                let c1 = CGPoint(x: l.x + (mid.x - l.x) * 0.55, y: l.y + (mid.y - l.y) * 0.55 + CGFloat(arc))
                let c2 = CGPoint(x: t.x + (mid.x - t.x) * 0.55, y: t.y + (mid.y - t.y) * 0.55 + CGFloat(arc))
                g.move(to: l)
                g.addCurve(to: t, control1: c1, control2: c2)
                g.strokePath()
            }
            g.restoreGState()
        }

        static func draw(
            context g: CGContext,
            model id: Int,
            frame f: Frame,
            x: Double,
            y: Double,
            unit: Double,
            ground: Bool = true
        ) {
            let model = Wardrobe.get(id)
            g.saveGState()
            g.translateBy(x: CGFloat(x), y: CGFloat(y))
            g.scaleBy(x: CGFloat(unit), y: CGFloat(unit))

            let sy = 1.0 + 0.80 * (f.scaleY - 1.0)
            var sx = 1.0 + 0.80 * (f.scaleX - 1.0)
            if id >= 25 && id <= 29 { sx = min(1.162, sx) }
            var turn = f.tilt
            let shoe = (id == 5 || id == 6 || id == 7 || id == 14 || id == 23 || id == 30 || id == 32 || id == 33 || id == 36)
            if shoe { turn *= 0.41 + 0.59 * ease(0.0, 12.0, f.height) }
            let degrees = turn + f.spin
            let width = (model.right - model.left) * model.scale
            let height = (model.bottom - model.top) * model.scale
            let midX = model.midX
            let midY = model.midY
            let lean = MathEx.clamp(turn * 0.11, -2.0, 2.0)
            let root = Joint(midX, midY, degrees, model.scale * sx, model.scale * sy, lean - midX, -midY)
            let view = View(id: id, frame: f)

            var matrices = [Joint](repeating: Joint(), count: model.pieces.count)
            var support = -Double.greatestFiniteMagnitude
            // Project convex outlines onto the floor normal. Tilt, costume feet and squash
            // must all agree on the same lowest painted point. No vertical interpolation at rest.
            for i in 0..<model.pieces.count {
                let p = model.pieces[i]
                if onFace(p.kind) { continue }
                let m = root.with(attachment(p, f, id, view))
                matrices[i] = m
                for pt in p.hull {
                    support = max(support, m.b * Double(pt.x) + m.d * Double(pt.y) + m.y)
                }
            }
            var depth = MathEx.lerp(support, height * 0.5 * sy, ease(0.0, 21.0, f.height))
            depth = max(depth, support - 0.80 * f.height)
            if ground { shadow(g, w: width, f: f, sx: sx) }
            impact(g, f: f, width: width)
            let topY = -depth - f.height
            for i in 0..<model.pieces.count {
                var m = matrices[i]
                m.y += topY
                let p = model.pieces[i]
                if onFace(p.kind) { continue }
                let img = p.kind == .core ? shape(model, id).render(f: f, v: view, degrees: degrees) : dress(p)
                if let cg = img {
                    let p0 = m.map(p.x, p.y)
                    let p1 = m.map(p.x + p.width, p.y)
                    let p2 = m.map(p.x, p.y + p.height)
                    g.drawImageParallelogram(cg, topLeft: p0, topRight: p1, bottomLeft: p2)
                }
            }
            accent(g, f: f, width: width, h: height, midY: topY, id: id)
            g.restoreGState()
        }

        static func draw(_ g: CGContext, _ id: Int, _ f: Frame, _ x: Double, _ y: Double, _ unit: Double, ground: Bool = true) {
            draw(context: g, model: id, frame: f, x: x, y: y, unit: unit, ground: ground)
        }

        static func release() {
            Wardrobe.release()
            releaseShadow()
        }
    }
}
