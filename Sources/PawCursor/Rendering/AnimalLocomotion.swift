import Foundation

/// Locomotion travel cycles + species movement state machine (2.3 parity pass).
/// During support each planted foot moves backward by the distance travelled,
/// so paws stay on the ground instead of sliding.
enum AnimalLocomotion {
    private static func s(_ t: Double) -> Double { sin(t * .pi * 2) }
    private static func c(_ t: Double) -> Double { cos(t * .pi * 2) }

    /// Support foot trajectory: x lateral, z fore/aft home position, phase in cycles,
    /// support fraction of cycle, stride length, swing lift height.
    static func contact(_ x: Double, _ z: Double, _ phase: Double, _ support: Double, _ length: Double, _ height: Double) -> V {
        let t = Ease.fraction(phase)
        let advance = length * (support * 0.5 - t)
        if t <= support { return V(x, 0, z + advance) }
        let f = (t - support) / max(0.05, 1 - support)
        let lift = sin(f * .pi)
        return V(x, height * lift * lift, z + advance + length * Ease.smooth(f))
    }

    /// Travel cycle for non-cat gaits. Returns false when the species uses the shared cat walk/run.
    static func travel(_ a: Creature, _ p: inout Posture, phase: Double, gallop: Double, length: Double) -> Bool {
        let t = Ease.fraction(phase)
        let g = Ease.limit(gallop)

        if a.group == "mustelid" {
            let hunt = a.kind == "weasel"
            let speed = Ease.smooth(g)
            let width = hunt ? 7.06 : 7.87
            let half = hunt ? 21.78 : 19.51
            let wave = s(t), pulse = -c(2 * t)
            let gather = 0.5 + 0.5 * c(t - 0.91)
            let air = Ease.window(t, 0.224, 0.366, 0.454, 0.601)
            let load = Ease.pulse(t, 0.187, 0.116) + 0.74 * Ease.pulse(t, 0.642, 0.109)
            let height = a.bounce * (pulse * 0.57 * (1 - speed) + speed * (air * 2.97 - load * 0.91))
            let sway = wave * (hunt ? 2.63 : 2.34) * (1 - 0.71 * speed)
            let span = half + speed * (4.65 * air - 3.79 * gather)
            p = Posture.stand()
            p.hips = V(sway, 19.26 + height + speed * 2.13 * s(t - 0.31), -span)
            p.chest = V(-0.83 * sway, 18.31 + height + speed * 2.09 * s(t + 0.15), span - 2)
            let chin = (hunt ? 29.61 : 31.67) + height + 1.19 * s(2 * t - 0.12) + 2.87 * speed * gather
            p.head = V(-0.62 * sway, chin, span + 14.74 + 1.78 * air * speed)
            p.cradle = V(-1.28 * sway, 2.51 + (hunt ? 6.65 : 8.72) * gather * speed, 0.23 * speed)
            p.tail(0.076 + 0.059 * s(t * 2 - 0.14), -0.13 - 0.26 * s(t - 0.14), -0.445, 0.31 * c(t - 0.19))
            p.earL = 0.09 * pulse + 0.17 * speed
            p.earR = 0.065 * pulse + 0.18 * speed
            p.look = V(0.056 * c(t), 0.02 + 0.048 * s(2 * t - 0.17), -0.042 * wave)
            p.hipTilt = 0.072 * wave
            p.chestTilt = -0.046 * wave
            for i in 0..<4 {
                let front = i < 2
                let sign: Double = i % 2 == 0 ? 1 : -1
                let slow: Double = i == 0 ? 0 : (i == 1 ? 0.5 : (i == 2 ? 0.618 : 1.118))
                let fast: Double = i == 0 ? 0.451 : (i == 1 ? 0.419 : (i == 2 ? 0.997 : 1.026))
                let cycle = Ease.mix(slow, fast, speed)
                let q = contact(sign * (front ? 9.2 : width), front ? span * 0.72 : -span * 0.78, t - cycle,
                                Ease.mix(0.56, 0.31, speed), length * 0.42, 5.2 + 6.8 * speed)
                p.put(i, q)
            }
            return true
        }

        if a.ham != nil || a.gait == .scurry {
            // Fast four-beat scurry with weight shifting before each diagonal pair.
            p = Moves.locomotion(g * 0.4, t, length * 0.55)
            let sway = s(t), pulse = -c(2 * t)
            p.hips.x += 1.47 * sway
            p.chest.x -= 1.14 * sway
            p.hips.y += a.bounce * pulse * 0.92
            p.chest.y += a.bounce * pulse * 0.53
            p.head.y += a.bounce * sin(.pi * 2 * (t * 2 - 0.12))
            p.head.z -= 1.2 + g * 1.1
            p.spreadL += 0.075 * sway
            p.spreadR -= 0.065 * sway
            p.look.z += 0.052 * sway
            let support = Ease.mix(0.62, 0.38, g)
            let stepL = length * 0.24
            p.bl = contact(8.5, -13, t, support, stepL, 3.6 + 2.4 * g)
            p.br = contact(-8.5, -13, t + 0.5, support, stepL, 3.6 + 2.4 * g)
            p.fl = contact(8.5, 15, t + 0.25, support, stepL, 3.6 + 2.4 * g)
            p.fr = contact(-8.5, 15, t + 0.75, support, stepL, 3.6 + 2.4 * g)
            return true
        }

        if a.gait == .waddle {
            // Waddle with real foot contact (webbed feet never slide during stance).
            let side = c(t - 0.25), bounce = 0.5 - 0.5 * c(2 * t)
            let support = Ease.mix(0.59, 0.43, g)
            p.bl = contact(10, 2, t, support, length * 0.5, 6.5 + 2.6 * g)
            p.br = contact(-10, 2, t + 0.5, support, length * 0.5, 6.5 + 2.6 * g)
            p.hips = V(side * 2.2, 18.5 + a.bounce * bounce, -2.5)
            p.chest = V(side * 3.7, 34 + a.bounce * bounce, 3.2)
            p.head = V(side * 5.3, 55 + a.bounce * (0.5 - 0.5 * c(t * 2 - 0.14)), 5.1 + 2 * g)
            p.fl = V(24 + 4 * side, 21 + 5 * side, 4.5 - 6 * c(t))
            p.fr = V(-24 + 4 * side, 21 - 5 * side, 4.5 + 6 * c(t))
            p.look = V(0.046 * s(t), 0.06 * s(2 * t), -0.125 * side)
            p.chestTilt = 0.12 * side
            p.hipTilt = 0.07 * side
            return true
        }

        if a.gait == .bound {
            // Rabbit bound: hind feet load first, forefeet absorb a moment later.
            let air = Ease.window(t, 0.235, 0.49, 0.50, 0.73)
            let load = Ease.pulse(t, 0.185, 0.15) + 0.62 * Ease.pulse(t, 0.79, 0.13)
            let rear = Ease.mix(0.32, 0.24, g)
            let front = Ease.mix(0.30, 0.23, g)
            let stagger = 0.014
            let thrust = a.bounce * (1 + 0.40 * g)
            p = Posture.stand()
            p.bl = contact(10, -12, t, rear, length * 0.72, 11 + g * 8)
            p.br = contact(-10, -12, t - stagger, rear, length * 0.72, 11 + g * 8)
            p.fl = contact(8.4, 15, t - 0.65, front, length * 0.72, 9 + g * 8)
            p.fr = contact(-8.4, 15, t - 0.65 - stagger, front, length * 0.72, 9 + g * 8)
            p.hips = V(0.55 * s(t), 27 + thrust * air - 2.1 * load, -13 - 3.1 * air)
            p.chest = V(0.45 * s(t), 28 + thrust * air + 3.2 * s(t - 0.035) - 3 * load, 12 + 2.8 * air)
            p.head = V(0, 51 + thrust * air + 3.4 * s(t - 0.11) - 3.2 * load, 20 + 3 * air)
            p.look = V(0.025 * s(t), 0.085 - 0.125 * s(t - 0.06), 0.034 * s(t))
            p.earL = 0.27 * air + 0.08 * s(t - 0.20) + 0.19 * load
            p.earR = 0.29 * air + 0.09 * s(t - 0.26) + 0.17 * load
            p.spreadL = 0.064 * load
            p.spreadR = 0.084 * load
            return true
        }

        if a.gait == .stride {
            p.head.y += a.bounce * (1 - 0.46 * g) * c(2 * t - 0.15)
            p.chest.y += a.bounce * 0.7 * c(t * 2 - 0.01)
            p.earL += 0.07 * s(t * 2 - 0.21)
            p.earR += 0.07 * s(t * 2 - 0.26)
            p.tailSide += 0.20 * a.wag * s(t - 0.24)
            return true
        }

        if a.muzzle == .smooth {
            // Wild gaits: pear (frog hop), slither (snake), creep (gecko), leap (frog), flying insects.
            switch a.gait {
            case .slither:
                let glide = Ease.mix(0.6, 1.4, g)
                p.cradle.z = 0.85
                p.cradle.x = 0.55 * sin(.pi * 2 * t * glide)
                p.cradle.y = 0.45 * cos(.pi * 2 * t * glide)
                p.hips.x += 3.2 * sin(.pi * 2 * t * glide - 0.6)
                p.chest.x += 3.6 * sin(.pi * 2 * t * glide)
                p.head.x += 3.2 * sin(.pi * 2 * t * glide + 0.5)
                p.head.y += 1.2 * sin(.pi * 2 * t * 2)
                p.look.z += 0.05 * sin(.pi * 2 * t * glide)
                return true
            case .creep:
                let sw = sin(.pi * 2 * t)
                p.cradle.z = 0.42
                p.cradle.x = 0.5 * sw
                p.hips.x += 3.5 * sw
                p.chest.x -= 2.8 * sw
                p.head.x += 1.6 * sin(.pi * 2 * t * 2 - 0.4)
                p.hips.y += 1.2 * abs(c(.pi * 2 * t))
                p.fl = contact(13, 15, t, 0.52, length * 0.35, 4.2)
                p.fr = contact(-13, 15, t + 0.5, 0.52, length * 0.35, 4.2)
                p.bl = contact(13, -13, t + 0.5, 0.52, length * 0.35, 4.2)
                p.br = contact(-13, -13, t, 0.52, length * 0.35, 4.2)
                return true
            case .pear, .leap:
                let air = Ease.window(t, 0.22, 0.36, 0.56, 0.72)
                let load = Ease.pulse(t, 0.16, 0.11)
                p.offset.y += (a.gait == .pear ? 13 : 19) * air * (0.4 + 0.6 * g)
                p.hips.y -= 3.5 * load
                p.chest.y -= 2.4 * load
                p.cradle.z = air * 0.5
                p.fl.y += 7 * air
                p.fr.y += 7 * air
                return true
            case .bee, .butterfly, .ladybird:
                p.cradle.z = 0.9
                p.offset.y += 18 + 4.5 * sin(.pi * 2 * t * 2)
                p.yaw += 0.06 * sin(.pi * 2 * t)
                p.head.y += 1.2 * sin(.pi * 2 * t * 3)
                p.hips.x += 1.8 * sin(.pi * 2 * t)
                return true
            default:
                return false
            }
        }

        if a.kind == "parrot" || a.kind == "sparrow" || a.kind == "crow" {
            // Perching birds hop with alternating wing assist and head bob.
            let hop = abs(sin(.pi * 2 * t))
            p.hips.y += 4.5 * hop
            p.chest.y += 5.2 * hop
            p.head.y += 3.5 * hop
            p.offset.y += 3.0 * hop
            p.fl.y += 6 * hop
            p.fr.y += 6 * hop
            p.open = max(p.open, 0.2 * hop)
            return true
        }

        return true
    }

    /// Mammal action expressions layered after the shared pose (play bow, shake off, rub, dig, listen).
    static func expression(_ a: Creature, _ p: inout Posture, state: String, t: Double) {
        let rabbit = a.gait == .bound
        let fox = a.group == "fox", dog = a.group == "shiba"
        let raccoon = a.group == "raccoon", mouse = a.ham != nil
        let rest = state == "idle" || state == "sit" || state == "loading"
        let sniff = mouse ? (a.ham?.sniff ?? 1) : 1

        if rest {
            let u = Ease.fraction(t / 4.2)
            let listen = Ease.window(u, 0.11, 0.19, 0.29, 0.45)
            if rabbit {
                p.spreadL += 0.39 * listen
                p.earR += 0.29 * Ease.pulse(u, 0.31, 0.13)
                p.look.z -= 0.097 * listen
                p.head.z += 0.58 * s(4.36 * t) * Ease.window(u, 0.32, 0.39, 0.67, 0.76)
            }
            if fox || dog {
                p.look.z += a.wag * (0.105 * s(t * 0.25) + 0.13 * listen)
                p.tailSide += a.wag * (dog ? 0.41 : 0.21) * s(t * (dog ? 1.56 : 0.42))
                p.earL += listen * 0.29
                p.earR -= listen * 0.103
                p.look.x += 0.13 * listen
                if dog && state == "sit" {
                    p.mouth += Ease.window(u, 0.37, 0.49, 0.79, 0.91) * (0.33 + 0.087 * s(2.9 * t))
                }
            }
        }

        if (dog || fox) && state == "knead" {
            // Play bow: brace forepaws, drop sternum while hindquarters stay high.
            let bow = Ease.window(t, 0.085, 0.55, 1.94, 2.49)
            let bob = s(2.3 * t)
            p = Moves.idle(t)
            p.hips.y += bow * 4.2
            p.hips.x += 1.7 * bow * s(t * 1.83)
            p.chest.y -= (13.25 - 0.82 * bob) * bow
            p.head.y -= (15.6 - 1.62 * bob) * bow
            p.head.z += 3.45 * bow
            p.look.y -= 0.124 * bow
            p.look.z += 0.095 * s(t * 0.92) * bow
            p.tailSide += bow * (dog ? 0.79 : 0.53) * s(t * (dog ? 2.63 : 1.46))
            p.tailRise += bow * 0.31
            p.smile = 0.8 * bow
            p.mouth = (dog ? 0.39 : 0.21) * bow
            for n in 0..<2 {
                let d = t - 0.047 * Double(n)
                let reach = Ease.window(d, 0, 0.33, 2.1, 2.55)
                p.put(n, V(Double(1 - 2 * n) * (10 + 2.34 * reach),
                           6.3 * (Ease.pulse(d, 0.146, 0.145) + Ease.pulse(d, 2.317, 0.207)),
                           17 + 13.41 * reach))
            }
            return
        }

        if (dog || fox) && state == "wash" {
            // Full-body shake-off after rain.
            let shake = Ease.window(t, 0.06, 0.35, 0.85, 1.26) + 0.67 * Ease.window(t, 1.22, 1.47, 1.75, 2.11)
            p = Moves.idle(t)
            p.head.x += 3.22 * shake * s(4.45 * t)
            p.look.x += shake * 0.39 * s(4.45 * t)
            p.look.z += shake * 0.28 * s(4.45 * t - 0.11)
            p.open *= 1 - 0.92 * shake
            p.chestTilt += 0.148 * shake * s(4.45 * t - 0.085)
            p.hipTilt += 0.099 * shake * s(4.45 * t - 0.221)
            p.earL += shake * 0.428 * s(4.45 * t - 0.156)
            p.earR -= shake * 0.385 * s(4.45 * t - 0.193)
            p.tailSide += 0.27 * shake * s(4.45 * t - 0.24)
            return
        }

        if raccoon && state == "knead" {
            // Rub paws together at chest height.
            p = Moves.sit(t, false)
            let hold = Ease.window(t, 0.046, 0.479, 2.07, 2.54)
            let rub = s(2.37 * t), sway = c(1.19 * t)
            p.head += V(1.4 * sway, -4.84, 2.45) * hold
            p.look.y += 0.194 * hold
            p.look.x *= 1 - 0.92 * hold
            for i in 0..<2 {
                let side: Double = i == 0 ? 1 : -1
                let q = V(5.6 * side + 1.96 * sway, 22.48 + side * 3.01 * rub, 25.25 + side * 2.27 * c(2.37 * t))
                p.put(i, V.mix(p.foot(i), q, hold))
            }
            p.curlFL = 0.405 * hold
            p.curlFR = 0.405 * hold
            return
        }

        if rabbit && state == "knead" {
            // Dig / scoop at the ground.
            p = Moves.idle(t)
            let down = Ease.window(t, 0.028, 0.404, 2.115, 2.584)
            p.head.y -= 10.74 * down
            p.head.z += 4.07 * down
            p.look.y += 0.197 * down
            p.chest.y -= 6.88 * down
            p.earL += 0.32 * down
            p.earR += 0.29 * down
            for j in 0..<2 {
                let u = Ease.fraction(t * 2.46 + 0.5 * Double(j))
                let scoop = Ease.window(u, 0.0, 0.24, 0.25, 0.581)
                p.put(j, V(Double(1 - 2 * j) * 9.4, 7.45 * down * scoop, 16 + down * (4.6 + 9.22 * s(u - 0.119))))
            }
            return
        }

        if (rabbit || raccoon) && state == "purr360" {
            // Happy spins: rabbit does two springy hops, raccoon bounces upright.
            if rabbit {
                let life = Ease.window(t, 0.08, 0.38, 2.15, 2.56)
                let pop = Ease.pulse(t, 0.64, 0.323) + 0.74 * Ease.pulse(t, 1.53, 0.34)
                let loaded = Ease.pulse(t, 0.279, 0.198) + Ease.pulse(t, 1.174, 0.195)
                let twist = pop * s((t - 0.58) * 1.14)
                p = Moves.idle(t)
                p.offset.y = 20 * pop
                p.yaw = 0.36 * twist
                p.roll = 0.1 * twist
                p.hips.y -= 5.2 * loaded
                p.chest.y -= 4.2 * loaded
                p.fl.y += 8.8 * pop
                p.fr.y += 7.6 * pop
                p.earL += 0.42 * pop + 0.2 * loaded
                p.earR += 0.38 * pop + 0.24 * loaded
                p.smile = life
            } else {
                let life = Ease.window(t, 0.08, 0.38, 2.15, 2.56)
                p = Posture.mix(Moves.idle(t), Moves.sit(t, false), life)
                let bob = s(t * 1.76)
                p.head.x += life * 2.4 * bob
                p.head.y += life * (2 + 1.2 * bob)
            }
        }

        _ = sniff
    }
}
