import Foundation

// Faithful port of upstream v2.3.0 AnimalMotion (tools/animals/*.cs).
// All species functions operate on model-space Posture targets before cross-frame
// blending, foot planting and world yaw rotation.
enum SpeciesMotion {
    @inline(__always) static func S(_ t: Double) -> Double { sin(Ease.tau * t) }
    @inline(__always) static func C(_ t: Double) -> Double { cos(Ease.tau * t) }

    static func isBug(_ a: Creature) -> Bool {
        return a.gait == .bee || a.gait == .butterfly || a.gait == .ladybird
    }

    static func usesOwnStrike(_ a: Creature) -> Bool {
        return a.muzzle == .smooth || a.gait == .waddle || a.ham != nil || a.group == "mustelid"
    }

    static func flying(_ a: Creature, _ p: Posture) -> Bool {
        return (isBug(a) && p.cradle.z > 0.21) || (a.group == "birds" && p.ground < 0.5)
    }

    static func reach(_ a: Creature) -> Double {
        if a.group == "mustelid" { return 39 }
        if a.gait == .slither { return 41 }
        if a.gait == .waddle { return 27 }
        if a.ham != nil { return 32 }
        if isBug(a) { return 23 }
        return 36
    }

    static func wakeLift(_ a: Creature) -> Double {
        if a.gait == .slither { return 0 }
        if a.gait == .creep || a.gait == .pear { return 0.16 }
        if a.gait == .waddle || a.ham != nil { return 0.36 }
        return 1
    }

    static func contact(_ x: Double, _ z: Double, _ phase: Double, _ support: Double, _ length: Double, _ height: Double) -> V {
        let t = Ease.fraction(phase)
        let advance = length * (support * 0.5 - t)
        if t <= support { return V(x, 0, z + advance) }
        let u = (t - support) / (1 - support)
        let lift = sin(u * Double.pi)
        return V(x, height * lift * lift, z + advance + length * Ease.smooth(u))
    }

    static func cleanAction(_ input: Posture, _ state: String, _ age: Double) -> Posture {
        var p = Posture.stand()
        p.open = input.open; p.happy = input.happy; p.spinner = input.spinner
        p.spark = input.spark; p.snooze = input.snooze
        p.gazeX = input.gazeX; p.gazeY = input.gazeY
        p.look = input.look * 0.42
        p.smile = input.smile; p.blush = input.blush
        if state == "spinFall" {
            p.dizzy = Ease.window(age, 0.21, 0.64, 2.77, 3.42)
            p.stars = Ease.window(age, 0.84, 1.31, 2.47, 3.29)
            p.phase = age * 1.42; p.open = 1; p.happy = 0
            p.look = V(0.34 * S(age * 1.37), 0.05, 0.185 * C(age * 1.43)) * p.dizzy
        }
        if state == "roll" || state == "purr360" {
            p.open = 1; p.happy = state == "roll" ? 0.05 : 0.31
            p.look = V.zero; p.smile = 0.74
        }
        return p
    }

    // MARK: - Travel (locomotion layer)

    static func travel(_ a: Creature, _ p: inout Posture, phase: Double, gallop: Double, length: Double) {
        let t = Ease.fraction(phase)
        if a.group == "mustelid" { mustelidMove(a, &p, t, gallop, length); return }
        if a.group == "birds" { avianTravel(a, &p, t, gallop, length); return }
        if a.muzzle == .smooth {
            p = Posture.stand()
            if a.gait == .pear { pearPose(a, &p, t, true, gallop, length, "") }
            else { littleStride(a, &p, t, gallop, length) }
            return
        }
        if a.gait == .scurry {
            hamsterMove(a, &p, t, gallop)
            return
        }
        if a.gait == .stride {
            let scale = a.bounce * (1 - 0.46 * gallop)
            p.head.y += scale * C(2 * t - 0.15)
            p.chest.y += scale * 0.7 * C(t * 2 - 0.01)
            p.earL += 0.07 * S(t * 2 - 0.21); p.earR += 0.07 * S(t * 2 - 0.26)
            p.tailSide += 0.20 * a.wag * S(t - 0.24)
            return
        }
        p = Posture.stand()
        if a.gait == .waddle {
            let side = C(t - 0.25), bounce = 0.5 - 0.5 * C(2 * t)
            let step = Ease.mix(0.59, 0.43, gallop)
            p.bl = contact(10, 2, t, step, length, 6.5 + 2.6 * gallop)
            p.br = contact(-10, 2, t + 0.5, step, length, 6.5 + 2.6 * gallop)
            p.hips = V(side * 2.2, 18.5 + a.bounce * bounce, -2.5)
            p.chest = V(side * 3.7, 34 + a.bounce * bounce, 3.2)
            p.head = V(side * 5.3, 55 + a.bounce * (0.5 - 0.5 * C(t * 2 - 0.14)), 5.1 + 2 * gallop)
            p.fl = V(24 + 4 * side, 21 + 5 * side, 4.5 - 6 * C(t))
            p.fr = V(-24 + 4 * side, 21 - 5 * side, 4.5 + 6 * C(t))
            p.look = V(0.046 * S(t), 0.06 * S(2 * t), -0.125 * side)
            p.chestTilt = 0.12 * side; p.hipTilt = 0.07 * side
            return
        }
        let air = Ease.window(t, 0.235, 0.49, 0.50, 0.73)
        let load = Ease.pulse(t, 0.185, 0.15) + 0.62 * Ease.pulse(t, 0.79, 0.13)
        let rear = Ease.mix(0.32, 0.24, gallop)
        let front = Ease.mix(0.30, 0.23, gallop)
        let stagger = 0.014
        let thrust = a.bounce * (1 + 0.40 * gallop)
        p.bl = contact(10, -12, t, rear, length, 11 + gallop * 8)
        p.br = contact(-10, -12, t - stagger, rear, length, 11 + gallop * 8)
        p.fl = contact(8.4, 15, t - 0.65, front, length, 9 + gallop * 8)
        p.fr = contact(-8.4, 15, t - 0.65 - stagger, front, length, 9 + gallop * 8)
        p.hips = V(0.55 * S(t), 27 + thrust * air - 2.1 * load, -13 - 3.1 * air)
        p.chest = V(0.45 * S(t), 28 + thrust * air + 3.2 * S(t - 0.035) - 3 * load, 12 + 2.8 * air)
        p.head = V(0, 51 + thrust * air + 3.4 * S(t - 0.11) - 3.2 * load, 20 + 3 * air)
        p.look = V(0.025 * S(t), 0.085 - 0.125 * S(t - 0.06), 0.034 * S(t))
        p.earL = 0.27 * air + 0.08 * S(t - 0.20) + 0.19 * load
        p.earR = 0.29 * air + 0.09 * S(t - 0.26) + 0.17 * load
        p.spreadL = 0.064 * load; p.spreadR = 0.084 * load
    }

    private static func hamsterMove(_ a: Creature, _ p: inout Posture, _ t: Double, _ run: Double) {
        let sway = S(t), pulse = -C(2 * t)
        p.hips.x += 1.47 * sway; p.chest.x -= 1.14 * sway
        p.hips.y += a.bounce * pulse * 0.92; p.chest.y += a.bounce * pulse * 0.53
        p.head.y += a.bounce * S(t * 2 - 0.12)
        p.head.z -= 1.2 + run * 1.1
        p.spreadL += 0.075 * sway; p.spreadR -= 0.065 * sway
        p.look.z += 0.052 * sway
    }

    private static func hamsterRest(_ a: Creature, _ p: inout Posture, _ state: String, _ age: Double) {
        let sniffRate = a.ham?.sniff ?? 1
        if state == "knead" {
            p = Moves.sit(age + 0.07, false)
            let eat = Ease.window(age, 0.055, 0.352, 2.128, 2.53)
            let crunch = 0.71 * sin(age * 31)
            p.head.y -= (3.87 + 0.64 * crunch) * eat; p.head.z += 0.8 * eat
            p.look.x *= 1 - 0.95 * eat; p.look.y += 0.139 * eat
            p.fl = V.mix(p.fl, V(5.83, 28.28 + crunch, 26.82), eat)
            p.fr = V.mix(p.fr, V(-5.83, 28.28 - crunch, 26.82), eat)
            p.cradle.y = eat; p.mouth += eat * (0.13 + 0.11 * crunch)
            p.happy += eat * 0.236; p.earL += 0.13 * eat * sin(age * 9.11)
            return
        }
        if state != "idle" && state != "sit" && state != "loading" && state != "pet" { return }
        let t = age * sniffRate
        let u = Ease.fraction(t / 4.2)
        let sniff = Ease.window(u, 0.09, 0.15, 0.29, 0.34)
        let listen = Ease.window(u, 0.58, 0.69, 0.74, 0.83)
        let bob = sniff * sin(t * 33)
        p.head.y += bob * 0.58 + listen * 1.81
        p.head.z += sniff * 1.4 + 0.55 * bob
        p.look.y -= 0.13 * sniff + 0.09 * listen
        p.look.z += 0.135 * listen; p.earL += 0.24 * listen; p.earR += 0.17 * Ease.pulse(u, 0.78, 0.08)
        if state == "sit" {
            let nibble = Ease.window(u, 0.25, 0.37, 0.57, 0.67)
            let q = 0.7 * sin(32 * t)
            p.fl = V.mix(p.fl, V(5.81, 28.2 + q, 27.1), nibble)
            p.fr = V.mix(p.fr, V(-5.81, 28.2 - q, 27.1), nibble)
            p.cradle.y = nibble
            p.head.y -= 5.2 * nibble; p.head.z += 2.5 * nibble; p.look.y += 0.16 * nibble
            p.smile += 0.45 * nibble; p.happy += 0.42 * nibble
        }
    }

    // MARK: - Mustelids (Mustelids.cs)

    private static func mustelidMove(_ a: Creature, _ p: inout Posture, _ t: Double, _ run: Double, _ length: Double) {
        let hunt = a.kind == "weasel"
        let speed = Ease.smooth(run)
        let width = hunt ? 7.06 : 7.87
        let half = hunt ? 21.78 : 19.51
        let wave = S(t), pulse = -C(2 * t)
        let gather = 0.5 + 0.5 * C(t - 0.91)
        let air = Ease.window(t, 0.224, 0.366, 0.454, 0.601)
        let load = Ease.pulse(t, 0.187, 0.116) + 0.74 * Ease.pulse(t, 0.642, 0.109)
        let height = a.bounce * (pulse * 0.57 * (1 - speed) + speed * (air * 2.97 - load * 0.91))
        let sway = wave * (hunt ? 2.63 : 2.34) * (1 - 0.71 * speed)
        let span = half + speed * (4.65 * air - 3.79 * gather)
        p = Posture.stand()
        p.hips = V(sway, 19.26 + height + speed * 2.13 * S(t - 0.31), -span)
        p.chest = V(-0.83 * sway, 18.31 + height + speed * 2.09 * S(t + 0.15), span - 2)
        let chin = (hunt ? 29.61 : 31.67) + height + 1.19 * S(2 * t - 0.12) + 2.87 * speed * gather
        p.head = V(-0.62 * sway, chin, span + 14.74 + 1.78 * air * speed)
        p.cradle = V(-1.28 * sway, 2.51 + (hunt ? 6.65 : 8.72) * gather * speed, 0.23 * speed)
        p.tail(0.076 + 0.059 * S(t * 2 - 0.14), -0.13 - 0.26 * S(t - 0.14), -0.445, 0.31 * C(t - 0.19))
        p.earL = 0.09 * pulse + 0.17 * speed; p.earR = 0.065 * pulse + 0.18 * speed
        p.look = V(0.056 * C(t), 0.02 + 0.048 * S(t * 2 - 0.17), -0.042 * wave)
        p.hipTilt = 0.072 * wave; p.chestTilt = -0.046 * wave
        for i in 0..<4 {
            let front = i < 2
            let sign = i % 2 == 0 ? 1.0 : -1.0
            var slow = i == 0 ? 0.0 : (i == 1 ? 0.5 : (i == 2 ? 0.618 : 0.118))
            let fast = i == 0 ? 0.451 : (i == 1 ? 0.419 : (i == 2 ? 0.997 : 1.026))
            if i == 3 { slow += 1 }
            let cycle = Ease.mix(slow, fast, speed)
            let support = Ease.mix(0.622, front ? 0.263 : 0.243, speed)
            let clearance = front ? 4.58 + speed * 2.13 : 5.13 + speed * 3.84
            var q = contact(width * sign, front ? half - 1 : -half, t + cycle, support, length, clearance)
            if !front { q.x += sign * Ease.ramp(q.z, -14, -3) * 4.34 }
            p.put(i, q)
        }
    }

    private static func mustelidStand(_ a: Creature, _ t: Double, _ sit: Double) -> Posture {
        let hunt = a.kind == "weasel"
        let wave = S(t * (hunt ? 0.534 : 0.417))
        let d = hunt ? 1.42 : 0
        let breath = 0.52 + 0.42 * wave
        let width = hunt ? 7.06 : 7.87
        var p = Posture.stand()
        p.hips = V(0.58 * wave, 19.82 - 0.45 * d - 6.81 * sit, -20 - d + (9.6 + d) * sit)
        p.chest = V(-0.35 * wave, 19.58 - 0.63 * d + 7.79 * sit + breath, 17 + d - 6.23 * sit)
        p.head = V(0.41 * wave, 34.52 - d + 13.58 * sit + 1.05 * breath, 32 + d - 9.61 * sit)
        p.fl = V(width, 0, 19.91 - 0.63 * sit)
        p.fr = V(-width, 0, 19.91 - 0.63 * sit)
        p.bl = V(width + 4.1 * sit, 0, -20 + 16.24 * sit)
        p.br = V(-width - 4.1 * sit, 0, -20 + 16.24 * sit)
        p.cradle = V(0.34 * wave, 4.1 - 1.64 * sit, 0)
        p.tail(0.067 - 0.138 * sit, 0.24 + 1.03 * sit + 0.034 * wave, -0.64 - 0.17 * sit, 0.385 + 1.096 * sit)
        p.tiltTip = 0.14 * S(t * 0.716 - 0.081)
        p.smile = 0.21
        return p
    }

    private static func mustelidTall(_ a: Creature, _ t: Double, _ level: Double) -> Posture {
        let hunt = a.kind == "weasel"
        let breath = S(t * (hunt ? 0.49 : 0.42))
        let d = hunt ? 1.64 : 0
        var p = mustelidStand(a, t, 1)
        p.hips = V.mix(p.hips, V(0, 18.44 + d, -5), level)
        p.chest = V.mix(p.chest, V(0, 44.9 + 2 * d + 0.57 * breath, 0.82), level)
        p.head = V.mix(p.head, V(0.45 * breath, 65.51 + 3 * d + breath, 9.66), level)
        p.cradle.y *= 1 - 0.58 * level
        for i in 0..<2 {
            let sign = i == 0 ? 1.0 : -1.0
            let tucked = V(sign * 7.53, 28.59 + d + 0.65 * breath + sign * 0.55, 15.77)
            p.put(i, V.mix(p.foot(i), tucked, level) + V(sign * 2.71, 3.6, 5.43) * (4 * level * (1 - level)))
        }
        p.curlFL = 0.43 * level; p.curlFR = 0.43 * level
        p.tailSide -= 0.108 * level
        return p
    }

    private static func mustelidWash(_ a: Creature, _ p: inout Posture, _ t: Double) {
        let active = Ease.window(t, 0.046, 0.435, 1.98, 2.39)
        p = mustelidTall(a, t, 0.53 * active)
        let u = Ease.fraction(Ease.limit((t - 0.392) / 1.51) * 2)
        let lick = Ease.window(u, 0, 0.071, 0.15, 0.241)
        let high = Ease.window(u, 0.24, 0.455, 0.541, 0.86)
        let outside = Ease.window(u, 0.103, 0.358, 0.571, 0.972)
        let arc = Ease.pulse(u, 0.306, 0.151)
        p.head.y -= active * (4.32 + 1.3 * lick + 1.16 * high)
        p.look = V(0.139 - 0.134 * outside, 0.145 + 0.18 * lick, -0.231 * high) * active
        let az = 0.17 + 1.042 * outside, el = -0.44 + 0.963 * high
        let n = V(sin(az) * cos(el), sin(el), cos(az) * cos(el))
        let r = Posture.skullRadii
        let s = a.kind == "ferret" ? 0.897 : 0.841
        let local = Axes(V.X, V.Y, V.Z).turn(p.look.x, p.look.y, p.look.z)
        let bodySurface = V(r.x * n.x, r.y * n.y, r.z * n.z) * s
        let normal = V(n.x / r.x, n.y / r.y, n.z / r.z).unit(V.Z)
        let margin = 5.21 + 3.55 * arc + 3.18 * (1 - outside)
        let wrist = p.headCenter + local.transform(bodySurface + normal * margin) - V.Y * Posture.ankleHeight
        p.fl = V.mix(p.fl, wrist, active) + V(6.77, 0, 10.2) * (4 * active * (1 - active))
        p.groom = active; p.curlFL = 0.39 * active
        p.earL = 0.56 * high * active; p.earR = 0.18 * lick
        p.happy = (0.84 * high + 0.34 * lick) * active
        p.open = 1 - (0.958 * high + 0.48 * lick) * active
        p.mouth = 0.38 * lick * active; p.blush = 0.61 * active; p.smile = 0.73 * active
    }

    private static func mustelidHop(_ t: Double, _ start: Double, _ duration: Double) -> Double {
        let u = Ease.limit((t - start) / duration)
        return 4 * u * (1 - u)
    }

    private static func mustelidDance(_ a: Creature, _ p: inout Posture, _ t: Double) {
        let hunt = a.kind == "weasel"
        let first = mustelidHop(t, 0.32, 0.34)
        let second = mustelidHop(t, 0.825, 0.345)
        let third = mustelidHop(t, 1.414, 0.29)
        let lift = first + 0.81 * second + 0.597 * third
        let side = first - 0.81 * second + 0.597 * third
        let active = Ease.window(t, 0.063, 0.286, 1.86, 2.49)
        var crouch = 0.0
        for i in 0..<3 {
            let at = i == 0 ? 0.32 : (i == 1 ? 0.825 : 1.414)
            let dur = i == 0 ? 0.34 : (i == 1 ? 0.345 : 0.29)
            let end = at + dur
            crouch += 0.74 * Ease.pulse(t, at - 0.082, 0.083) + Ease.pulse(t, end + 0.078, 0.078)
        }
        p = mustelidStand(a, t, 0)
        p.offset.y = (hunt ? 9.25 : 15.88) * lift
        p.offset.x = (hunt ? 3.34 : 8.5) * side
        p.yaw = side * (hunt ? 0.286 : 0.56)
        p.roll = side * (hunt ? 0.051 : 0.143)
        p.hips += V(-2.67 * side, 1.54 * lift - 2.86 * crouch, 3.02 * lift)
        p.chest += V(1.43 * side, 0.23 * lift - 4.1 * crouch, -3.15 * lift)
        p.head += V(3.12 * side, 3 * lift - 4.25 * crouch, -4.16 * lift)
        p.cradle = V(2.78 * side, 4.1 + lift * (hunt ? 6.33 : 10.41) + 1.57 * crouch, active)
        p.look = V(0.17 * side, -0.096 * lift, 0.226 * side)
        p.fl += V(1.72 * lift, 8.65 * lift + 1.75 * side, -2.13 * lift)
        p.fr += V(-1.72 * lift, 8.65 * lift - 1.75 * side, -2.13 * lift)
        p.bl += V(2.24 * lift, 7.22 * lift, -2.41 * lift)
        p.br += V(-2.24 * lift, 6.13 * lift, -2.41 * lift)
        p.tail(0.37 * active, 0.26 - 0.46 * side, -0.31, 0.71 * C(1.79 * t) * active)
        p.happy = 0.34 * active; p.mouth = active * (hunt ? 0.169 : 0.53) + lift * 0.173
        p.blush = 0.61 * active; p.smile = 0.92 * active
        if hunt {
            let tall = Ease.window(t, 1.728, 2.012, 2.23, 2.577)
            var scan = mustelidTall(a, t, 0.83)
            scan.look.x = 0.51 * S((t - 1.93) * 1.02); scan.look.y = -0.09
            p = Posture.mix(p, scan, tall)
        }
    }

    private static func mustelidAct(_ a: Creature, _ p: inout Posture, _ state: String, _ t: Double, _ jump: Double) {
        let hunt = a.kind == "weasel"
        let sit = state == "sit" || state == "loading"
        let nap = state == "sleep" || state == "lieDown" || state == "wake"
        let raw = p
        let speed = hunt ? 1.16 : 0.94
        let twitch = S(t * 5.16 * speed)
        if state == "wash" || state == "earScratch" { mustelidWash(a, &p, t); return }
        if state == "purr360" { mustelidDance(a, &p, t); return }
        p = mustelidStand(a, t, sit ? 1 : 0)
        p.open = raw.open; p.smile = max(0.21, raw.smile)
        p.gazeX = raw.gazeX; p.gazeY = raw.gazeY; p.spinner = raw.spinner
        if state == "knead" || state == "peekBug" {
            let tall = Ease.window(t, 0.023, 0.51, 2.07, 2.57)
            p = mustelidTall(a, t, tall)
            let scan = 0.46 * Ease.window(t, 0.36, 0.58, 0.79, 1.02)
                - 0.49 * Ease.window(t, 0.915, 1.193, 1.386, 1.643)
                + 0.224 * Ease.window(t, 1.584, 1.784, 1.95, 2.139)
            p.chest.x += 2.55 * scan; p.head.x += 6.18 * scan
            p.look = V(scan, -0.14 * tall + 0.046 * twitch * tall, -0.35 * scan)
            p.head.z += 0.56 * tall * twitch; p.head.y += 0.414 * tall * twitch
            p.earL += 0.29 * Ease.pulse(t, 0.57, 0.12); p.earR += 0.33 * Ease.pulse(t, 1.186, 0.119)
            p.open = 1 - 0.92 * Ease.pulse(t, 1.485, 0.084)
            p.spark = 0.47 * tall
            return
        }
        if state == "pounce" || state == "startle" {
            let startled = state == "startle"
            let u = startled ? Ease.limit(t / 0.58) : jump
            let air = mustelidHop(u, 0.26, 0.52)
            let coil = Ease.pulse(u, 0.158, 0.133)
            let front = Ease.pulse(u, 0.802, 0.064), back = Ease.pulse(u, 0.87, 0.069)
            p.offset.y = raw.offset.y * (hunt ? 0.66 : 0.6)
            p.hips.y -= 2.73 * coil + 4.16 * back
            p.chest.y += 1.72 * air - 5.47 * coil - 4.31 * front
            p.head.y += 1.98 * air - 6.37 * coil - 4.86 * front
            p.hips.z -= 4.73 * air
            p.chest.z += 3.18 * air
            p.head.z += 6.95 * air
            p.fl.y = 9.31 * Ease.window(u, 0.216, 0.387, 0.554, 0.754); p.fr.y = p.fl.y
            p.bl.y = 6.42 * Ease.window(u, 0.301, 0.464, 0.743, 0.85); p.br.y = p.bl.y
            p.fl.z = 19.91 + 13.63 * air + 4.32 * front; p.fr.z = p.fl.z
            p.bl.z = -20 - 15.66 * air + 1.72 * back; p.br.z = p.bl.z
            p.pitch = raw.pitch * 0.51; p.pivot = 16
            p.look.y = raw.look.y * 0.89
            p.cradle.y = 4.12 + 3.77 * coil - 4.51 * air + 1.81 * back
            p.cradle.z = startled ? air : coil
            p.earL = 0.38 * air + 0.29 * front; p.earR = p.earL
            p.tail(0.173 * air, 0.23 * (1 - air), -0.34, 0.25 * S(1.51 * u))
            p.slapL = raw.slapL; p.slapR = raw.slapR; p.spark = raw.spark; p.smile = 0.64
            return
        }
        if state == "roll" || state == "spinFall" {
            let tumble = state == "spinFall"
            let cycle = tumble ? t * 1.39 : raw.pitch / Ease.tau
            let dizzy = tumble ? Ease.window(t, 0.168, 0.623, 2.76, 3.43) : 0
            let drop = tumble ? Ease.window(t, 1.143, 1.663, 2.69, 3.5) : 0.5 - 0.5 * C(cycle)
            let twist = tumble ? Ease.window(t, 0.079, 0.32, 1.2, 2.031) : 1
            let side = S(cycle) * twist
            p.cradle.x += 4.03 * side; p.cradle.y -= 2.2 * drop
            p.hips += V(-1.8 * side, -6.47 * drop, 1.7 * drop)
            p.chest += V(0.74 * side, -5.92 * drop, 1.21 * drop)
            p.head += V(6.41 * side, -13.2 * drop, 2.78 * drop)
            p.look = V(0.31 * side, 0.035 * drop, 0.363 * side + 0.164 * dizzy)
            p.chestTilt = 0.26 * side; p.hipTilt = -0.24 * side
            p.tail(0.175 * twist, 0.43 - 0.44 * side, -0.63, 0.83 * C(cycle - 0.13))
            p.dizzy = dizzy; p.phase = t * 1.473
            p.stars = tumble ? Ease.window(t, 1.12, 1.53, 2.52, 3.09) : 0
            p.happy = tumble ? 0 : 0.78 * drop; p.open = 1 - 0.15 * drop
            return
        }
        if nap {
            let curled = state == "wake" ? 1 - Ease.ramp(t, 0.27, 0.978) : Ease.ramp(raw.head.y, 52.5, 24)
            var bed = mustelidStand(a, t, 1)
            bed.hips = V(4, 12.5, -15)
            bed.chest = V(-5.2, 12.1 + 0.41 * C(0.35 * t), 11)
            bed.head = V(1.75, 19.86 + 0.48 * C(0.35 * t), 26.2)
            bed.look = V(0.739, 0.143, 0.161)
            bed.fl = V(10, 0, 13.52); bed.fr = V(-6.66, 0, 14.99)
            bed.bl = V(14, 0, -8.41); bed.br = V(-9.88, 0, -10.12)
            bed.cradle = V(-4.72, 1.7, 0)
            bed.tail(-0.113, 1.32, -0.18, 1.97)
            p = Posture.mix(p, bed, curled)
            if state == "wake" {
                let stretch = Ease.window(t, 0.88, 1.48, 1.82, 2.19)
                p.chest += V(0, -5.28, 1.99) * stretch
                p.head += V(0, -7.14, 5.36) * stretch
                p.hips.y += 3.51 * stretch
                p.cradle.y += 3.25 * stretch
                p.look.y -= 0.215 * stretch
                p.look.z += raw.look.z * Ease.window(t, 1.95, 2.11, 2.58, 2.74)
                for i in 0..<2 {
                    let u = t - Double(i) * 0.118
                    let reach = Ease.window(u, 0.838, 1.21, 1.93, 2.25)
                    let lift = Ease.pulse(u, 1.02, 0.174) + Ease.pulse(u, 2.09, 0.158)
                    p.put(i, p.foot(i) + V(0, 3.21 * lift, 13.48 * reach))
                }
            }
            p.snooze = raw.snooze; p.open = raw.open; p.mouth = 0.76 * raw.mouth; p.happy = raw.happy
            p.earL = raw.earL; p.earR = raw.earR
            return
        }
        if state == "pet" {
            let seated = Ease.ramp(raw.hips.y, 26, 17)
            p = mustelidStand(a, t, seated)
            p.look = raw.look * 0.81; p.head.x = raw.head.x; p.head.y += 0.92
            p.happy = raw.happy; p.open = raw.open; p.smile = 0.96; p.blush = 0.88
            p.tailSide += 0.31 * S(1.3 * t)
            return
        }
        let u2 = Ease.fraction(t * speed / 4.74)
        let inspect = Ease.window(u2, 0.11, 0.169, 0.31, 0.413)
        let listen = Ease.window(u2, 0.54, 0.65, 0.756, 0.91)
        let sniff = (hunt ? 1.14 : 0.91) * inspect
        p.look = raw.look * 0.61
        p.look.x += 0.287 * listen - 0.113 * inspect
        p.look.y += 0.184 * sniff - 0.13 * listen + 0.03 * twitch * inspect
        p.look.z += 0.149 * listen
        p.head += V(2.39 * listen, (0.52 * twitch - (sit ? 3 : 7.53)) * sniff + 2.61 * listen, (2.67 + 0.75 * twitch) * sniff)
        p.chest.y -= sniff * (sit ? 1.46 : 2.63)
        p.earL += 0.37 * listen; p.earR += 0.19 * Ease.pulse(u2, 0.807, 0.048)
    }

    // MARK: - Birds: AvianTravel / AvianAct / AvianStrike (BirdFlight.cs) & BirdMotion (Birds.cs)

    private static func foldedWing(_ p: Posture, _ side: Double) -> V {
        return V.mix(p.chest, p.hips, 0.51) + V(19.28 * side, -4.9, -11.78)
    }

    private static func flightTip(_ p: Posture, _ side: Double, _ stroke: Double, _ sweep: Double) -> V {
        let phi = 0.82 * stroke + 0.10
        let joint = V.mix(p.chest, p.hips, 0.28)
        let outwards = 14.45 + 28.35 * cos(phi)
        return joint + V(side * outwards, 26.5 * sin(phi) - 2.1, -2.8 + sweep - 4.4 * stroke)
    }

    private static func avianTravel(_ a: Creature, _ p: inout Posture, _ t: Double, _ run: Double, _ length: Double) {
        let duck = a.kind == "duck", sparrow = a.kind == "sparrow", crow = a.kind == "crow"
        let air = Ease.ramp(run, duck ? 0.48 : (sparrow ? 0.23 : 0.32), duck ? 0.94 : (sparrow ? 0.67 : 0.79))
        var support = Ease.mix(duck ? 0.62 : 0.589, 0.47, run)
        let sway = C(t - 0.268), bounce = 0.5 - 0.5 * C(2 * t)
        var transfer = (duck ? 3.18 : (crow ? 1.57 : 2.28)) * sway
        var bob = a.bounce * bounce * 0.76
        let track = duck ? 10.3 : (sparrow ? 6.83 : 8.46)
        var hop = 0.0
        if sparrow {
            support = 0.412
            let swing = Ease.limit((t - support) / (1 - support))
            hop = 4 * swing * (1 - swing)
            transfer = 0.51 * S(t)
            bob = -1.81 * Ease.pulse(t, 0.304, 0.142) - 1.49 * Ease.pulse(t, 0.073, 0.088)
        }
        p = Posture.stand()
        p.offset.y = hop * 5.58
        p.ground = 1 - Ease.ramp(hop, 0.11, 0.65)
        p.hips = V(transfer, 20.41 + bob, -6.13)
        p.chest = V(1.18 * transfer, 31.08 + bob, 3.33)
        let peer = crow ? -1.98 * S(2 * t - 0.15) : (sparrow ? 1.38 * hop : 1.16 * S(2 * t - 0.21))
        p.head = V(1.24 * transfer, 53.05 + 0.67 * bob + 0.67 * S(2 * t - 0.23), 10.92 + peer)
        p.look = V(0.056 * S(t), 0.043 * C(2 * t) - 0.055, 0.024 * C(t))
        p.hipTilt = 0.034 * transfer; p.chestTilt = 0.028 * transfer
        p.cradle.y = 0.24 * S(2 * t - 0.26) + (duck ? 0.37 * sway : 0.06 * hop)
        for i in 0..<2 {
            let side = 1.0 - Double(i) * 2
            var toe = contact(track * side, 1.38, t + (sparrow ? 0 : Double(i) * 0.5), support, length, duck ? 5.94 : (sparrow ? 3.73 : 7.66))
            toe.x += side * toe.y * (duck ? 0.27 : 0.13)
            p.put(i + 2, toe)
            p.put(i, foldedWing(p, side) + V(side * (1.64 * hop + 1.72 * bounce), side * transfer * 0.53, 1.61 * S(t + Double(i) * 0.5)))
        }
        if air <= 0 { return }
        var fly = Posture.stand()
        let beat = (crow ? 1 : 2) * t, stroke = S(beat)
        let surge = 2.42 * S(beat + 0.355)
        fly.offset.y = 14.74 + (sparrow ? 5.36 : 0) + surge
        fly.hips = V(0, 22.52, -12.36)
        fly.chest = V(0, 29.28, 7.35)
        fly.head = V(0, 42.67 - 0.51 * surge, 24.38)
        fly.look = V(0.037 * S(t), -0.13 + 0.021 * stroke, 0.048 * C(t))
        fly.ground = 0
        fly.cradle = V(0, 0.31 * C(beat - 0.14), 1)
        fly.roll = 0.046 * C(t); fly.pitch = 0.034 * S(beat + 0.31)
        for i in 0..<2 {
            let side = 1.0 - Double(i) * 2
            fly.put(i, flightTip(fly, side, stroke, -1.4))
            fly.put(i + 2, V((duck ? 8.44 : 6.57) * side, 9.28 + 0.64 * stroke, -20.86 + 0.8 * side))
        }
        p = Posture.mix(p, fly, air)
    }

    private static func avianAct(_ a: Creature, _ p: inout Posture, _ state: String, _ t: Double, _ jump: Double) {
        let duck = a.kind == "duck", sparrow = a.kind == "sparrow", parrot = a.kind == "parrot", crow = a.kind == "crow"
        let nap = state == "sleep" || state == "lieDown" || state == "wake"
        let inFlight = state == "pounce", turn = state == "purr360", fall = state == "spinFall"
        let preen = state == "wash" || state == "earScratch", food = state == "knead", pet = state == "pet"
        let phase = state == "roll" ? p.pitch / Ease.tau : 0
        let roll = 0.5 - 0.5 * C(phase), wheel = S(phase)
        let sleep = nap ? Ease.ramp(p.head.y, 51, 23) : 0
        let loft = inFlight ? min(32, p.offset.y * 0.68) : 0
        let tuck = fall ? Ease.window(t, 1.03, 1.72, 2.79, 3.52) : 0
        let dizzy = fall ? Ease.window(t, 0.09, 0.48, 1.47, 2.13) : 0
        let joy = turn ? Ease.window(t, 0.095, 0.49, 2.06, 2.56) : 0
        let stretch = state == "wake" ? Ease.window(t, 0.64, 1.11, 1.68, 2.36) : 0
        let tidy = preen ? Ease.window(t, 0.11, 0.56, 1.78, 2.36) : 0
        let probe = food ? Ease.window(t, 0.064, 0.42, 2.15, 2.61) : 0
        let dabble = duck ? probe * (0.44 + 0.56 * Ease.pulse(Ease.fraction(t * 1.04), 0.68, 0.29)) : 0
        var peck = 0.0
        if food && sparrow { peck = Ease.pulse(t, 0.759, 0.182) + Ease.pulse(t, 1.026, 0.166) + Ease.pulse(t, 2.026, 0.209) }
        if food && crow { peck = Ease.pulse(t, 1.532, 0.261) + 0.71 * Ease.pulse(t, 1.958, 0.179) }
        let hop = sparrow ? (food ? Ease.pulse(t, 0.381, 0.175) + 0.78 * Ease.pulse(t, 1.597, 0.18) : joy * max(0, S(t * 1.86))) : 0
        let ask = crow && food ? Ease.window(t, 0.139, 0.414, 0.967, 1.32) : 0
        let air = inFlight ? Ease.window(jump, 0.218, 0.362, 0.669, 0.827) : 0
        let lift = inFlight ? Ease.window(jump, 0.105, 0.289, 0.783, 0.977) : 0
        let load = inFlight ? Ease.pulse(jump, 0.155, 0.123) + Ease.pulse(jump, 0.842, 0.105) : 0
        let stamp = parrot ? probe : (turn ? joy : 0)
        let step = (stamp + dizzy) * S(t * (crow ? 1.53 : (duck ? 1.95 : 1.76)))
        let bob = parrot ? probe * S(2.44 * t) : 0
        let pulse = S(t * 0.54)
        let sink = Ease.limit(sleep + tuck + 0.51 * load + 0.53 * roll + (pet ? 0.36 : 0))
        var shift = (duck ? 3.15 : 2.56) * step + (sparrow ? 2.9 : 1.89) * wheel
        if parrot { shift -= joy * 3.85 }
        let nod = Ease.limit(dabble + peck)
        let cheer = state == "startle" ? Ease.pulse(t, 0.186, 0.172) : 0
        let inspect = (state == "peekBug" || state == "loading") ? Ease.pulse(Ease.fraction(t * 0.41), 0.52, 0.29) : 0
        var micro = Ease.window(Ease.fraction(0.227 * t), 0.22, 0.29, 0.40, 0.55)
        if food || preen || nap || fall || turn || state == "roll" || inFlight { micro = 0 }
        let tilt = parrot ? (micro * 0.39 + joy * 0.31 + 0.181 * bob) : (crow ? (0.26 * ask + 0.103 * micro) : 0.096 * micro)
        let cover = sleep + 0.77 * tuck
        let feetUp = Ease.limit(air + 0.51 * hop + cheer * 0.44)
        let wingBeat = lift * S((crow ? 2 : 3) * jump - 0.17) + joy * S((duck ? 2.34 : 2.75) * t) + 0.54 * stretch
        let spread = Ease.limit(lift + 0.88 * stretch + 0.41 * dizzy + 0.59 * cheer +
            (duck ? 0.89 : (sparrow ? 0.77 : (parrot ? 0.325 : 0.27))) * joy + 0.42 * roll + 0.19 * probe * (parrot ? 1 : 0))
        p = cleanAction(p, state, t)
        p.offset.y = loft + 7.44 * hop + 6.28 * cheer
        p.ground = 1 - feetUp
        p.hips = V(shift, 20.24 + 0.35 * pulse - 4.71 * sink + 3.68 * nod + 2.48 * air, -6.1 - 5.8 * air + 2 * cover)
        p.chest = V(shift * 1.18, 31.22 + 0.75 * pulse - 7.65 * sink - 7.32 * nod + 1.85 * bob - 2.31 * air, 3.13 + 8.5 * nod + 4.13 * air)
        p.head = V(shift * 1.22 + 0.59 * pulse, 53.12 + 0.91 * pulse - 10.68 * sink - 3.44 * bob + 2.19 * cheer, 10.52 + 2.21 * inspect + 1.31 * micro)
        p.head = V.mix(p.head, V(shift, 23.56, 34.29), nod)
        p.head = V.mix(p.head, V(0, 42.31, 24.24), air)
        p.head += V(7.47 * tidy + 5.41 * cover, -2.1 * tidy, -1.9 * tidy - 6.68 * cover)
        let neck = p.head - p.chest
        if neck.squared < 20.31 * 20.31 { p.head = p.chest + neck.unit(V.Y) * 20.31 }
        p.look.x += tidy * (1.13 + 0.15 * S(t * 1.93)) + 0.83 * cover + 0.48 * ask + 0.26 * inspect
        p.look.x = Ease.mix(p.look.x, 1.05, sleep)
        p.look.y += 0.37 * tidy + 0.19 * cover + 0.27 * inspect + 0.144 * bob - 0.15 * air
        if nod > 0 { p.look.y = Ease.mix(p.look.y, duck ? 0.687 : (crow ? 0.58 : 0.90), nod) }
        if !food && !nap && !preen && !inFlight && !fall { p.look.y -= 0.13 }
        p.look.z += tilt - 0.14 * tidy - 0.16 * cover + 0.118 * wheel + 0.046 * step
        p.open *= 1 - 0.71 * tidy * (0.5 + 0.5 * S(1.93 * t))
        if food { p.open = 1 - 0.22 * nod; p.happy = 0.12 + 0.13 * nod }
        p.mouth = duck ? dabble * (0.33 + 0.28 * S(t * 5.31)) : peck * 0.32
        p.cradle = V(tidy, 0.36 * wheel + 0.63 * nod + 0.33 * bob + 0.19 * C(t * 1.08), spread)
        p.chestTilt = 0.036 * shift; p.hipTilt = 0.033 * shift
        if fall {
            p.head.x += 3.56 * dizzy * C(t * 1.76); p.look.z += 0.217 * dizzy * S(t * 1.84)
            p.look.x += 0.34 * dizzy * C(1.56 * t)
        }
        let stance = duck ? 10.3 : (sparrow ? 6.83 : 8.46)
        for i in 0..<2 {
            let side = i == 0 ? 1.0 : -1.0
            let stride = max(0, -step * side) * (sparrow ? 0 : 1)
            let kick = parrot && i == 0 ? joy : 0
            var toe = V(stance * side, 6.81 * stride + 1.8 * hop, 1.36 + 3.37 * stride + 1.84 * hop)
            if kick > 0 { toe = V.mix(toe, V(13.64 + 1.44 * S(2.38 * t), 15.23 + 2.1 * S(2.38 * t), 19.32 + 1.1 * C(2.38 * t)), kick) }
            toe = V.mix(toe, V(7.77 * side, 9.24, -18.74), air)
            p.put(i + 2, toe)
            var tip = V.mix(foldedWing(p, side), flightTip(p, side, wingBeat, 1.11), spread)
            if i == 0 { tip = V.mix(tip, p.chest + V(26, 2.97 + 2.19 * S(1.93 * t), 4.6), tidy) }
            p.put(i, tip)
        }
    }

    private static func avianStrike(_ a: Creature, _ p: inout Posture, _ before: Posture, _ paw: Int, _ up: Double, _ hit: Double, _ sign: Double) {
        p.hips = before.hips + V(-sign * 1.46 * up, 1.4 * up - 2.8 * hit, 1.67 * hit)
        p.chest = before.chest + V(-sign * 2.76 * up, 2.67 * up - 6.97 * hit, 6.26 * hit)
        p.head = before.head + V(sign * (5.48 * hit - 1.94 * up), 2.83 * up - 10.53 * hit, 9.85 * hit)
        p.look.y += 0.217 * hit
        p.cradle.z = max(p.cradle.z, max(0.83 * up, 0.69 * hit))
        for i in 0..<2 {
            let side = i == 0 ? 1.0 : -1.0
            let active = paw == 3 || i == paw - 1
            var target = before.foot(i)
            if active {
                let arm = flightTip(p, side, 0.81, 6.21)
                target = V.mix(target, arm, up)
                target = V.mix(target, V(19.13 * side, 5.54, 25.76), hit)
                target.x += side * (4.46 * up * hit + 24.5 * hit * (1 - hit) * (1 - up))
            } else { target += V(3.63 * side * up, 2.15 * up - 3.72 * hit, 5.61 * hit) }
            p.put(i, target)
        }
    }

    private static func birdMotion(_ a: Creature, _ p: inout Posture, _ state: String, _ time: Double, _ jump: Double) {
        let chick = a.group == "chick"
        let turn = state == "purr360", stagger = state == "spinFall"
        let tidy = state == "wash" || state == "earScratch"
        let phase = state == "roll" ? p.pitch / Ease.tau : 0, loft = p.offset.y
        let sleep = state == "sleep" || state == "lieDown" || state == "wake" ? Ease.ramp(p.head.y, 51, 23) : 0
        let clean = tidy ? Ease.window(time, 0.04, 0.43, 1.89, 2.36) : 0
        let work = state == "knead" ? Ease.window(time, 0.06, 0.46, 2.17, 2.59) : 0
        let wave = S(time * 0.48), step = S(1.94 * time)
        let peck = chick ? work * Ease.pulse(Ease.fraction(time * 2.21), 0.54, 0.30) : 0
        let wobble = stagger ? Ease.window(time, 0.09, 0.6, 1.56, 2.11) : 0
        let rest = stagger ? Ease.window(time, 1.26, 1.72, 2.53, 3.47) : 0
        let roll = state == "roll" ? 0.5 - 0.5 * C(phase) : 0
        let slide = chick ? 0 : roll
        let dance = turn ? Ease.window(time, 0.04, 0.37, 2.21, 2.58) : 0
        let crouch = state == "pounce" ? Ease.pulse(jump, 0.16, 0.13) + Ease.pulse(jump, 0.841, 0.095) : 0
        let air = state == "pounce" ? Ease.window(jump, 0.233, 0.34, 0.69, 0.803) : 0
        let pet = state == "pet" ? 0.54 + 0.17 * wave : 0
        let dip = Ease.limit(sleep + rest + 0.31 * crouch + 0.24 * pet + 0.7 * slide)
        let bounce = wave * 0.65 + (1.86 * dance + 1.25 * wobble) * abs(step)
        let shift = 4.9 * (dance + wobble) * step + (chick ? 4.56 * roll * S(phase) : 0)
        let scavenging = chick ? work : 0
        p = cleanAction(p, state, time)
        p.offset.y = state == "pounce" ? loft * (chick ? 0.53 : 0.39) : (state == "startle" ? 4.22 * Ease.pulse(time, 0.234, 0.195) : 0)
        p.hips = V(shift * 0.51, 18.6 + bounce - 5.07 * dip, -2.4 - 4.3 * slide + air)
        p.chest = V(shift * 0.72, 33.4 + bounce - 10 * dip - 4.33 * slide - 6 * scavenging - 4.69 * peck, 2.2 + 5.52 * sleep + 9.2 * slide + 7.45 * scavenging)
        p.head = V(shift, 55.1 + bounce - 16 * dip - 6.72 * slide - 12 * scavenging - 9.2 * peck, 5.1 + 6.19 * dip + 12.1 * slide + 12.8 * scavenging + 4.95 * peck)
        p.head += V(6.8 * clean, -3.42 * clean, 1.3 * clean)
        p.head.y += 2.4 * air - 3.8 * crouch + 1.32 * dance * S(3.88 * time - 0.12)
        p.look.y += 0.14 * sleep + 0.276 * scavenging + 0.579 * peck + 0.34 * clean - 0.064 * dance
        p.look.x += clean * (0.97 + 0.12 * S(2.26 * time)) + 0.204 * dance * S(1.01 * time - 0.15)
        p.look.z += -0.23 * clean + 0.127 * shift / 5 + 0.34 * wobble * C(2.37 * time)
        p.open *= 1 - 0.74 * clean * (0.5 + 0.5 * S(2.23 * time))
        p.yaw = chick ? 0.155 * roll * S(phase * 2) : 0
        p.hipTilt = 0.038 * shift; p.chestTilt = 0.031 * shift
        let beat = chick ? 5.18 : 2.29
        let cheer = Ease.limit(dance + air + (chick ? roll : work) + 0.75 * wobble)
        let fluff = state == "wake" ? Ease.window(time, 0.6, 1.07, 1.57, 2.23) : 0
        for i in 0..<2 {
            let side = 1.0 - Double(i) * 2
            let wing = Ease.limit(cheer * (0.58 + 0.405 * S(beat * time - 0.035 * Double(i))) + 0.81 * fluff)
            let lift = clean * (i == 0 ? 0.675 + 0.167 * C(2.28 * time) : 0.12)
            let flap = Ease.limit(lift + wing + 0.375 * slide)
            let amp = chick ? 9.8 : 14.2
            var tip = V(side * (21.86 + amp * flap) + 0.82 * shift, 17.6 + 1.26 * wave - 3.14 * dip + 21.54 * flap, 5.6 + 8.31 * dip + 5.35 * cheer + 8.4 * lift)
            if slide > 0 { tip = V.mix(tip, V(28 * side, 7.4, -5.2 + 4 * side * S(phase * 2)), slide) }
            p.put(i, tip)
            let kick = Ease.limit(dance + wobble) * max(0, side * step)
            let pat = chick ? 0 : work * max(0, side * S(2.04 * time))
            var foot = V(10.3 * side, 7.3 * kick + 4.1 * pat + 5.66 * air, 1.88 + 4.2 * kick + 4 * pat - 8.3 * air)
            if slide > 0 { foot = V.mix(foot, V(9.4 * side, 2.25 + 1.79 * side * S(phase * 2), -15.66 + 4.13 * side * C(phase * 2)), slide) }
            p.put(i + 2, foot)
        }
    }

    // MARK: - Wild bodies (WildMotion.cs & SmallBodies.cs)

    private static func roundPear(_ a: Creature) -> Bool {
        return a.layout == .lemon || a.layout == .shorts
    }

    private static func pearPose(_ a: Creature, _ p: inout Posture, _ t: Double, _ moving: Bool, _ g: Double, _ stride: Double, _ action: String) {
        var sleep = moving ? 0 : Ease.ramp(p.head.y, 43, 22)
        if action == "sleep" { sleep = 1 }
        let tucked = Ease.limit(max(p.tuck, abs(p.roll) * 0.73))
        let crouch = Ease.limit(sleep + tucked)
        let wave = moving ? S(t) : 0
        let bounce = moving ? a.bounce * (0.5 - 0.5 * C(2 * t)) : 0.68 * S(0.48 * t)
        let lift = Ease.ramp(p.offset.y, 1, 15)
        let dip = 18.4 * crouch + 5.8 * lift
        let h = roundPear(a) ? 38.35 : 42.65
        let x = moving ? 2.8 * wave : 0.55 * p.head.x
        let lean = 2.6 * crouch + 4.6 * lift
        let turn = action == "purr360" ? Ease.window(t, 0.035, 0.34, 2.2, 2.62) : (action == "spinFall" ? Ease.window(t, 0.035, 0.34, 1.18, 1.68) : 0)
        let hold = a.layout == .hold || a.layout == .shorts
        let rub = action == "knead" ? Ease.window(t, 0.01, 0.36, 2.15, 2.69) : 0
        let duck = (moving ? 0 : Ease.bound((54 - p.head.y) * 0.28, -2.8, 4)) * (1 - crouch)
        p.hips = V(x * 0.57, h - dip + bounce, 0)
        p.chest = V(x * 0.79, h + 18.4 - dip * 1.18 + bounce - duck * 0.6, -0.48 + lean)
        p.head = V(x, h + 35 - dip * 1.37 + bounce - duck, 1.23 + lean * 1.62)
        if moving { p.look = V(0.047 * wave, 0.045 * S(2 * t), -0.077 * wave) }
        else { p.look = p.look * 0.59 }
        p.look.y += 0.18 * crouch + 0.095 * rub
        for i in 0..<2 {
            let side = i == 0 ? 1.0 : -1.0
            let support = 0.61 - 0.18 * g
            let leg = moving ? contact(11 * side, 1, t + Double(i) * 0.5, support, stride, 5.84 + 3.9 * g)
                : V(side * (11.4 + 3 * crouch), 1.7 * lift, 1 + 18.5 * crouch - 5 * lift)
            p.put(i + 2, leg)
            let swing = moving ? C(t + Double(i) * 0.5) : 0
            var grip = hold ? 1 - 0.49 * (moving ? 1.0 : 0) : max(crouch, rub)
            if !moving && !hold && (action == "sit" || action == "idle") {
                grip = Ease.window(Ease.fraction(t / 8.9), 0.53, 0.61, 0.72, 0.82)
            }
            let rest = p.hips + V(side * (23.25 + 0.9 * wave), -8.6 + 1.7 * S(t * (moving ? 2 : 0.47) + 0.1 * Double(i)), 2.68 - 10.3 * swing)
            let stroll = moving ? 1.35 * wave : 0
            var arms = p.hips + V(side * (10.95 + rub * 1.2 * C(t * 2.22 + 0.5 * Double(i))), -0.82 + stroll + rub * 3.26 * S(t * 2.22 + 0.5 * Double(i)), 20.5)
            if a.layout == .shorts { arms.y -= 5.45 }
            var finger = V.mix(rest, arms, grip)
            if action == "wash" {
                let use = Ease.limit(side * p.groom)
                let target = p.head + V(side * 7.6, p.foot(i).y * 0.24 - 14, 10.9)
                finger = V.mix(finger, target, use)
            }
            if action == "pounce" || action == "startle" || turn > 0 {
                let fling = max(turn, lift)
                finger = V.mix(finger, p.chest + V(side * 31, 3 + 7.8 * S(t * 2.1 + Double(i) * 0.03), 9.5), fling)
            }
            if action == "pet" { finger.y += 3 * S(t * 2.5) }
            p.put(i, finger)
        }
        p.offset.y *= 0.71
        p.roll *= 0.89
        p.pitch *= 0.57
        p.ground = 1 - lift
    }

    private static func littleStride(_ a: Creature, _ p: inout Posture, _ t: Double, _ run: Double, _ length: Double) {
        let sway = S(t), lean = C(t)
        p.cradle = V(sway, lean, 1)
        if a.gait == .slither {
            p.hips = V(0, 8, 0)
            p.chest = V(6 * sway, 12, 14)
            p.head = V(9.25 * S(t + 0.12), 20.3 + 1.72 * C(t * 2), 29)
            p.look = V(0.236 * lean, -0.07, 0.083 * sway)
            return
        }
        if a.gait == .creep {
            let support = 0.65 - 0.16 * run
            p.hips = V(-3.73 * sway, 11.9 + 0.87 * C(2 * t), -11.34)
            p.chest = V(3.62 * sway, 13.7 + 0.58 * S(2 * t), 10.7)
            p.head = V(4.1 * sway, 18.76 + 1.1 * C(2 * t + 0.1), 24.7)
            for i in 0..<4 {
                let side = i % 2 == 0 ? 1.0 : -1.0
                let k = i == 0 || i == 3 ? 0.0 : 0.5
                var v = contact(side * (i < 2 ? 21.6 : 22.1), i < 2 ? 12.9 : -14.5, t + k, support, length, 6.35)
                v.x += 0.55 * v.y * side
                p.put(i, v)
            }
            p.look = V(-0.157 * lean, -0.051 + 0.043 * sway, 0.085 * sway)
            return
        }
        if a.gait == .leap {
            let crouch = Ease.pulse(t, 0.137, 0.132) + Ease.pulse(t, 0.814, 0.107)
            let reach = Ease.window(t, 0.113, 0.32, 0.56, 0.8)
            let flight = Ease.window(t, 0.18, 0.44, 0.475, 0.76)
            let lift = a.bounce * (1 + 0.415 * run) * flight
            p.hips = V(0, 14.1 + lift + 1.36 * reach - 3.19 * crouch, -5 - 8.83 * reach)
            p.chest = V(0, 19 + lift + 3.86 * S(t) - 4.04 * crouch, 7.24 + 4 * reach)
            p.head = V(0, 32 + lift + 5.4 * S(t - 0.018) - 6.7 * crouch, 12 + 8.2 * reach)
            p.look = V(0, 0.12 - 0.216 * S(t), 0.014 * sway)
            for i in 0..<2 {
                let n = 1.0 - Double(i) * 2
                var back = contact(16 * n, -10.43, t, 0.213, length, 10.8 + 6 * run)
                var front = contact(10 * n, 19, t - 0.697 - 0.013 * Double(i), 0.281, length, 15 + 9 * run)
                back.z -= reach * 14.8; front.z += reach * 4
                p.put(i, front); p.put(i + 2, back)
            }
            return
        }
        let flutter = a.gait == .butterfly
        let air = flutter ? 0.84 + 0.16 * run : Ease.ramp(run, 0.095, 0.62)
        let h = Ease.mix(16.95 + 0.57 * S(t * 2), (flutter ? 31.2 : 27.1) + a.bounce * (0.74 * sway + 0.36 * run), air)
        p.hips = V(1.2 * lean, h, -10.5)
        p.chest = V(0.88 * lean, h + 3.6, 2.8)
        p.head = V(lean, h + 11.5, 18.25)
        p.look = V(0.09 * lean, 0.132 + 0.067 * sway, 0.1 * lean)
        p.roll = 0.124 * lean * air; p.pitch = 0.095 * run
        p.ground = 1 - air
        p.cradle.z = air
        for i in 0..<4 {
            let side = i % 2 == 0 ? 1.0 : -1.0
            let step = contact(13.25 * side, i < 2 ? 15 : -15, t + (side < 0 ? 0.5 : 0), 0.57, length, 4.31)
            let tucked = V(8.2 * side, h - 11.5 + 2.4 * S(t * 2 + Double(i) * 0.23), i < 2 ? 6 : -16)
            p.put(i, V.mix(step, tucked, air))
        }
    }

    private static func littleAction(_ a: Creature, _ p: inout Posture, _ state: String, _ t: Double, _ jump: Double) {
        let act = p
        let spin = state == "spinFall", happy = state == "purr360", wheel = state == "roll"
        let wash = state == "wash" || state == "earScratch"
        let asleep = state == "sleep" || state == "lieDown" || state == "wake"
        let leap = state == "pounce", pet = state == "pet"
        let gecko = a.gait == .creep, bug = isBug(a), frog = a.gait == .leap
        let phase = wheel ? act.pitch / Ease.tau : 0
        let wave = wheel ? S(phase) : 0
        let cycle = wheel ? 0.5 - 0.5 * C(phase) : 0
        let pulse = S(t * 0.52)
        let sleep = asleep ? Ease.ramp(act.head.y, 51, 23) : 0
        let play = state == "knead" ? Ease.window(t, 0.019, 0.33, 2.13, 2.61) : 0
        let joy = happy ? Ease.window(t, 0.03, 0.32, 2.1, 2.58) : 0
        let clean = wash ? Ease.window(t, 0.11, 0.46, 2.01, 2.36) : 0
        let stagger = spin ? Ease.window(t, 0.08, 0.54, 1.57, 2.18) : 0
        let down = spin ? Ease.window(t, 1.42, 1.88, 2.68, 3.51) : 0
        let alert = state == "startle" ? Ease.pulse(t, 0.23, 0.197) : 0
        let low = Ease.limit(max(sleep, down) + (pet ? 0.46 + 0.12 * pulse : 0))
        let sway = spin ? S(t * 1.38) * stagger : (happy ? S(t * 1.12) * joy : wave)
        let pump = leap ? Ease.window(jump, 0.214, 0.389, 0.634, 0.843) : 0
        let land = leap ? Ease.pulse(jump, 0.16, 0.133) + Ease.pulse(jump, 0.821, 0.117) : 0
        let side = 1.42 * sway + (pet ? act.head.x * 0.37 : 0)
        p = cleanAction(act, state, t)
        p.cradle = V(0.39 * S(t * 0.31), 0.39 * C(t * 0.31), 0)
        p.look.z += 0.148 * Ease.pulse(Ease.fraction(t / 4.85), 0.34, 0.14)
        if a.gait == .slither {
            let glance = S(t * 1.39) * play
            let seek = clean * (0.71 + 0.29 * S(t * 1.51))
            let fold = Ease.limit(low + 0.69 * cycle + 0.61 * land)
            let lean = side * 6.1 + 1.57 * S(t * 0.308) + glance * 6.68 + clean * 6.2 * S(t * 0.65)
            let surge = leap ? Ease.window(jump, 0.18, 0.526, 0.684, 1) : 0
            p.hips = V(0, 8, 0)
            p.chest = V(lean * 0.55, 26.8 - 12.1 * fold + pulse - 12.7 * surge, 1 + 3.1 * fold + 13 * surge)
            p.head = V(lean, 42.3 - 18.45 * fold + pulse - 5.6 * play - 9 * seek + 3.45 * joy + 4.25 * alert - 19.7 * surge,
                       9.9 + 6 * fold + 3 * seek + 2.1 * play + 4.17 * joy + 20 * surge)
            p.head.y = max(21.5, p.head.y)
            p.look.x += 0.235 * sway + 0.21 * glance + 0.196 * clean * S(t * 0.65 + 0.14)
            p.look.y += 0.07 * fold + 0.117 * play + 0.11 * surge
            p.look.z += 0.18 * seek
            p.tiltTip = 0.91 * play + 0.46 * joy + 0.41 * cycle
            p.mouth = Ease.limit(0.64 * surge + 0.39 * play * (1 + S(4.4 * t)) + 0.28 * joy)
            p.cradle = V(S(t * 2.71), C(t * 2.71), 0.883 * surge)
            p.fl = p.head + V(0, -1, 16); p.fr = p.fl
            return
        }
        let bob = happy ? Ease.pulse(t, 0.68, 0.38) + 0.71 * Ease.pulse(t, 1.47, 0.355) : 0
        let action = wash ? clean * S(t * 1.26 - 0.125) : 0
        var lifted = 0.0
        if gecko {
            let scan = play * S(t * 1.14)
            p.hips = V(0.25 * side - 2.71 * wave, 11.75 - 1.38 * low - 1.52 * cycle, -11)
            p.chest = V(0.51 * side + 3.15 * wave, 13.51 + 0.89 * pulse - 3.1 * low + 2 * scan, 9.5 + 2 * pump)
            p.head = V(side + 4.6 * wave + 4.19 * scan, 22.45 + 0.98 * pulse - 9.1 * low + 3 * scan + 4.75 * bob + 3 * alert - 2.83 * clean, 23.4 + 3 * low + 3.4 * pump)
            p.look.x += 0.35 * wave + 0.29 * scan + 0.11 * action + 0.195 * sway
            p.look.y += 0.15 * clean + 0.046 * play
            p.cradle.x += 1.03 * wave + 0.81 * joy * S(t * 0.93)
            p.cradle.y += 0.76 * cycle
            p.mouth = 0.31 * clean * Ease.pulse(Ease.fraction(t * 1.93), 0.51, 0.28)
            if leap { p.offset.y = act.offset.y * 0.097 }
        } else if frog {
            let press = land + cycle * 0.48
            let shoot = Ease.limit(pump + 0.57 * bob)
            p.offset.y = leap ? act.offset.y * 0.97 : 13.49 * bob + 5.11 * alert
            p.hips = V(0.25 * side, 14.28 - 1.61 * low - 3.12 * press + 1.23 * shoot, -6 - 7.85 * shoot)
            p.chest = V(0.51 * side, 20.12 + 0.98 * pulse - 4.01 * low - 4.83 * press, 7 + 3.1 * shoot)
            p.head = V(side, 32.64 + 1.19 * pulse - 9.9 * low - 5.86 * press + 2.1 * alert, 12.4 + 3 * low + 6.68 * shoot)
            p.look.y += 0.134 * low - 0.096 * shoot + 0.064 * press
            p.look.z += 0.14 * wave
            p.earL = play * 1.83 * (1.11 + S(t * 1.96)) + 0.77 * cycle
            p.ground = 1 - Ease.ramp(p.offset.y, 1, 9)
        } else {
            let flutter = Ease.limit(joy + pump + play * 0.69 + alert + 0.51 * cycle + stagger)
            let fly = Ease.limit(joy + pump + 0.21 * alert + 0.51 * cycle + 0.88 * stagger)
            let h = 16.87 + 8.48 * fly - 1.43 * low + (0.43 + 2.8 * fly) * pulse
            p.offset.y = leap ? act.offset.y * 0.42 : joy * 7.18 * (1 - C(t * 1.04))
            p.hips = V(0.36 * side, h, -8.3)
            p.chest = V(0.65 * side, h + 4.4, 1.8)
            p.head = V(side, h + 12.87 - 4.02 * low - 3.5 * clean, 17.92)
            p.cradle.z = flutter
            p.yaw = joy * 0.425 * S(t * 0.94) + 0.29 * wave
            p.roll = fly * 0.18 * S(t * 0.93) + stagger * 0.207 * C(t * 1.33)
            p.ground = 1 - fly
            lifted = fly * 10.65
            p.look.y += 0.26 * clean
        }
        for i in 0..<4 {
            let n = i % 2 == 0 ? 1.0 : -1.0
            let front = i < 2
            var q = V((bug ? 12.65 : (gecko ? 22.5 : (front ? 10.82 : 17.63))) * n, lifted, front ? (bug ? 14 : (gecko ? 15 : 19)) : (bug ? -14 : (gecko ? -16 : -11)))
            if front && wash {
                let touch = Ease.limit(n * action)
                p.groom = action
                let wipe = p.head + V(n * (bug ? 14.82 : (gecko ? 13.41 : 18.11)), bug ? 6.26 : (gecko ? -2.46 : 1.7), bug ? 9.13 : (gecko ? 13.95 : 11.94))
                q = V.mix(q, wipe, touch)
                q.x += n * 6.72 * touch * (1 - touch) * 4
                q.z += 5.27 * touch * (1 - touch) * 4
            }
            if frog {
                let air = leap ? Ease.window(jump, front ? 0.176 : 0.251, front ? 0.359 : 0.367, front ? 0.55 : 0.594, front ? 0.773 : 0.858) : bob
                let kick = leap ? Ease.window(jump, 0.2, 0.37, 0.578, 0.821) : bob
                q.z += (front ? 10.64 : -26.75) * kick
                q.y += (front ? 8.58 : 10.5) * air
                if !front { q.x += n * (1.96 * air + 1.89 * land) }
            }
            if gecko && leap {
                let phaseStep = Ease.fraction(jump * 2.45 + (i == 0 || i == 3 ? 0.0 : 0.5))
                q = V.mix(q, contact(22.5 * n, front ? 15 : -16, phaseStep, 0.59, 29, 5.72), pump)
            }
            if bug && lifted > 0 { q.z += lifted * (front ? -0.385 : 0.272) }
            p.put(i, q)
        }
    }

    private static func actWild(_ a: Creature, _ p: inout Posture, _ action: String, _ t: Double, _ jump: Double) {
        if a.gait != .pear { littleAction(a, &p, action, t, jump); return }
        let phase = action == "roll" ? p.pitch / Ease.tau : 0
        let sway = action == "roll", drunk = action == "spinFall", dance = action == "purr360"
        let land = action == "pounce" ? Ease.pulse(jump, 0.17, 0.138) + Ease.pulse(jump, 0.845, 0.11) : 0
        if sway || drunk || dance || action == "earScratch" || action == "peekBug" {
            p = cleanAction(p, action, t)
            if sway { p.head.y -= 14 * (0.5 - 0.5 * C(phase)) }
            if drunk { p.head.y -= 30 * Ease.window(t, 1.24, 1.88, 2.67, 3.51) }
        } else {
            p.pitch *= 0.32; p.roll *= 0.21; p.pivot = 0
            if action == "pounce" { p.offset.y *= 0.57; p.head.y = 54 - 9 * land }
        }
        pearPose(a, &p, t, false, 0, 0, action)
        if sway {
            let wave = S(phase)
            p.hips.x -= 2.1 * wave; p.chest.x += 1.68 * wave; p.head.x += 5.14 * wave
            p.look.z += 0.27 * wave
            p.fl += V(2.38 * wave, 4.55 * wave, 0); p.fr -= V(2.38 * wave, 4.55 * wave, 0)
        }
        if drunk || dance {
            let active = drunk ? Ease.window(t, 0.061, 0.32, 1.17, 1.69) : Ease.window(t, 0.11, 0.44, 2.19, 2.51)
            let yaw = Ease.smooth(Ease.limit((t - 0.13) / (drunk ? 1.34 : 2.28)))
            p.yaw = Ease.tau * yaw
            for i in 0..<2 {
                let step = Ease.fraction(yaw * 6 + Double(i) * 0.5)
                let carry = step <= 0.5 ? 0.0 : pow(sin((step - 0.5) * Ease.tau), 2)
                let correction = (0.25 - step + Ease.smooth(Ease.limit((step - 0.5) * 2))) * Ease.tau / 6
                let r = 11.4 * (1.0 - Double(i) * 2)
                let foot = V(r * cos(correction), carry * 6.9, 1 - r * sin(correction))
                p.put(i + 2, V.mix(p.foot(i + 2), foot, active))
            }
            p.head.x += 3.4 * S(t * 1.6) * p.dizzy
            p.look.z += 0.32 * C(t * 1.6) * p.dizzy
        }
        p.hips.y -= land * 5.9; p.chest.y -= land * 6.81; p.head.y -= land * 7
        p.fl.y -= land * 5.9; p.fr.y -= land * 5.9
    }

    // MARK: - Mammal (Mammals.cs)

    private static func mammal(_ a: Creature, _ p: inout Posture, _ state: String, _ t: Double, _ jump: Double) {
        let rabbit = a.gait == .bound, fox = a.group == "fox", dog = a.group == "shiba"
        let raccoon = a.group == "raccoon", mouse = a.ham != nil
        let rest = state == "idle" || state == "sit" || state == "loading"
        let sniff = a.ham?.sniff ?? 1
        if rest {
            let u = Ease.fraction(t / 4.2)
            let listen = Ease.window(u, 0.11, 0.19, 0.29, 0.45)
            if rabbit {
                p.spreadL += 0.39 * listen; p.earR += 0.29 * Ease.pulse(u, 0.31, 0.13)
                p.look.z -= 0.097 * listen
                p.head.z += 0.58 * S(4.36 * t) * Ease.window(u, 0.32, 0.39, 0.67, 0.76)
            }
            if fox || dog {
                p.look.z += a.wag * (0.105 * S(t * 0.25) + 0.13 * listen)
                p.tailSide += a.wag * (dog ? 0.41 : 0.21) * S(t * (dog ? 1.56 : 0.42))
                p.earL += listen * 0.29; p.earR -= listen * 0.103
                p.look.x += 0.13 * listen
                if dog && state == "sit" { p.mouth += Ease.window(u, 0.37, 0.49, 0.79, 0.91) * (0.33 + 0.087 * S(2.9 * t)) }
            }
        }
        if (dog || fox) && state == "knead" {
            let bow = Ease.window(t, 0.085, 0.55, 1.94, 2.49), bob = S(2.3 * t)
            p = Moves.idle(t)
            p.hips.y += bow * 4.2; p.hips.x += 1.7 * bow * S(t * 1.83)
            p.chest.y -= (13.25 - 0.82 * bob) * bow; p.head.y -= (15.6 - 1.62 * bob) * bow
            p.head.z += 3.45 * bow; p.look.y -= 0.124 * bow
            p.look.z += 0.095 * S(t * 0.92) * bow
            p.tailSide += bow * (dog ? 0.79 : 0.53) * S(t * (dog ? 2.63 : 1.46))
            p.tailRise += bow * 0.31; p.smile = 0.8 * bow; p.mouth = (dog ? 0.39 : 0.21) * bow
            for n in 0..<2 {
                let d = t - 0.047 * Double(n)
                let reach = Ease.window(d, 0, 0.33, 2.1, 2.55)
                p.put(n, V((1 - Double(n) * 2) * (10 + 2.34 * reach), 6.3 * (Ease.pulse(d, 0.146, 0.145) + Ease.pulse(d, 2.317, 0.207)), 17 + 13.41 * reach))
            }
        }
        if (dog || fox) && state == "wash" {
            let shake = Ease.window(t, 0.06, 0.35, 0.85, 1.26) + 0.67 * Ease.window(t, 1.22, 1.47, 1.75, 2.11)
            p = Moves.idle(t)
            p.head.x += 3.22 * shake * S(4.45 * t); p.look.x += shake * 0.39 * S(4.45 * t)
            p.look.z += shake * 0.28 * S(4.45 * t - 0.11)
            p.open *= 1 - 0.92 * shake
            p.chestTilt += 0.148 * shake * S(4.45 * t - 0.085)
            p.hipTilt += 0.099 * shake * S(4.45 * t - 0.221)
            p.earL += shake * 0.428 * S(4.45 * t - 0.156); p.earR -= shake * 0.385 * S(4.45 * t - 0.193)
            p.tailSide += 0.27 * shake * S(4.45 * t - 0.24)
        }
        if raccoon && state == "knead" {
            p = Moves.sit(t, false)
            let hold = Ease.window(t, 0.046, 0.479, 2.07, 2.54)
            let rub = S(2.37 * t), sway = C(1.19 * t)
            p.head += V(1.4 * sway, -4.84, 2.45) * hold; p.look.y += 0.194 * hold
            p.look.x *= 1 - 0.92 * hold
            for i in 0..<2 {
                let side = 1.0 - Double(i) * 2
                let q = V(5.6 * side + 1.96 * sway, 22.48 + side * 3.01 * rub, 25.25 + side * 2.27 * C(2.37 * t))
                p.put(i, V.mix(p.foot(i), q, hold))
            }
            p.curlFL = 0.405 * hold; p.curlFR = 0.405 * hold
        }
        if rabbit && state == "knead" {
            p = Moves.idle(t)
            let down = Ease.window(t, 0.028, 0.404, 2.115, 2.584)
            p.head.y -= 10.74 * down; p.head.z += 4.07 * down; p.look.y += 0.197 * down
            p.chest.y -= 6.88 * down; p.earL += 0.32 * down; p.earR += 0.29 * down
            for j in 0..<2 {
                let u = Ease.fraction(t * 2.46 + 0.5 * Double(j))
                let scoop = Ease.window(u, 0.0, 0.24, 0.25, 0.581)
                p.put(j, V((1 - Double(j) * 2) * 9.4, 7.45 * down * scoop, 16 + down * (4.6 + 9.22 * S(u - 0.119))))
            }
        }
        if state == "pounce" {
            let air = Ease.window(jump, 0.256, 0.351, 0.66, 0.788)
            let load = Ease.pulse(jump, 0.16, 0.15) + Ease.pulse(jump, 0.836, 0.081)
            if mouse {
                let height = p.offset.y
                p = Moves.locomotion(0.47, Ease.fraction(2.4 * jump), a.step * 1.24)
                hamsterMove(a, &p, 2.4 * jump, 0.52)
                p.offset.y = min(8.3, height * 0.17)
                p.chest.y -= 3.15 * load; p.head.y -= 3.54 * load
                p.look.y += 0.09 * load
                p.tailSide += 0.32 * air; p.spark = air
                for i in 0..<4 {
                    let n = i % 2 == 0 ? 1.0 : -1.0
                    let q = p.foot(i)
                    p.put(i, V.mix(V(n * 9, 0, i < 2 ? 17 : -13), q, 0.38 + 0.48 * air))
                }
            } else if fox {
                p.look.y += Ease.window(jump, 0.543, 0.693, 0.809, 0.96) * 0.23
                p.earL += load * 0.23; p.earR += 0.18 * load
                p.head.x += 2.76 * Ease.pulse(jump, 0.133, 0.135)
                p.tailRise += 0.29 * air
            } else if dog {
                p.offset.y *= 0.71; p.tailSide += 0.44 * S(jump * 1.47) * air
                p.mouth += 0.28 * air
            } else if raccoon { p.offset.y *= 0.6 }
            else if rabbit {
                p.earL += 0.34 * air; p.earR += 0.38 * air
                p.bl.z -= 5.61 * air; p.br.z -= 5.61 * air
                p.fl.z -= 2.29 * air; p.fr.z -= 2.29 * air
            }
        }
        if (mouse || rabbit || raccoon) && (state == "purr360" || state == "roll" || state == "spinFall") {
            let rolling = state == "roll", happy = state == "purr360"
            let r = rolling ? p.pitch / Ease.tau : 0
            let mood = cleanAction(p, state, t)
            let life = rolling ? 0.5 - 0.5 * C(r) : (happy ? Ease.window(t, 0.08, 0.38, 2.15, 2.56) : Ease.window(t, 0.13, 0.57, 1.46, 2.11))
            let dizzy = mood.dizzy
            let bob = S(t * 1.76 * sniff)
            p = Moves.idle(t)
            if mouse || raccoon {
                let stand = happy ? life : 0
                p = Posture.mix(p, Moves.sit(t, false), stand)
                p.head.x += life * 2.39 * bob; p.look.z += life * 0.17 * bob
                p.look.x += 0.245 * life * S(1.38 * t)
                p.head.y += stand * (2 + 1.26 * bob)
                p.head.z += stand * 0.88 * S(t * sniff * 5)
                for i in 0..<2 {
                    let n = 1.0 - Double(i) * 2
                    let lift = stand * (0.5 + 0.5 * S(t * 1.67 + 0.5 * Double(i)))
                    let q = V(n * (8.25 + 4 * lift), 22.85 + 7.1 * lift, 24.86 + 1.2 * lift)
                    p.put(i, V.mix(p.foot(i), q, stand))
                }
                if rolling {
                    let side = S(r)
                    p.head.y -= 10.25 * life; p.head.x += 4.72 * side
                    p.chest.y -= 7.44 * life; p.hips.y -= 5.13 * life
                    p.look.z += 0.32 * side; p.look.y += life * 0.153; p.look.x += 0.35 * side
                    p.chestTilt += 0.18 * side; p.hipTilt += 0.103 * C(r) * life
                    p.open *= 1 - 0.74 * life
                }
            } else {
                let pop = happy ? Ease.pulse(t, 0.64, 0.323) + 0.74 * Ease.pulse(t, 1.53, 0.34) : 0
                let loaded = happy ? Ease.pulse(t, 0.279, 0.198) + Ease.pulse(t, 1.174, 0.195) + Ease.pulse(t, 1.916, 0.16) : 0
                let twist = pop * S((t - 0.58) * 1.14)
                p.offset.y = 22.56 * pop; p.yaw = 0.411 * twist; p.roll = 0.121 * twist
                p.hips.y -= 5.58 * loaded; p.chest.y -= 4.75 * loaded; p.head.y -= 5.54 * loaded
                p.earL += 0.49 * pop + 0.27 * loaded; p.earR += 0.44 * pop + 0.32 * loaded
                p.fl.y += 9.9 * pop; p.fr.y += 8.6 * pop
                p.bl += V(0, 12 * pop, -13 * pop); p.br += V(0, 9 * pop, -11 * pop)
                if rolling {
                    p.chest.y -= 8 * life; p.head.y -= 8 * life
                    p.look.z += 0.26 * S(r); p.earL += 0.73 * life; p.earR += 0.69 * life
                    p.spreadL += 0.13 * S(r); p.spreadR -= 0.14 * S(r)
                }
            }
            if dizzy > 0 {
                p.head.x += 4.7 * dizzy * S(t * 1.38); p.look.z += 0.246 * dizzy * S(t * 1.38 - 0.072)
                p.chest.y -= 6 * dizzy; p.hips.y -= 8 * dizzy; p.head.y -= 9 * dizzy
            }
            p.happy = mood.happy; p.smile = mood.smile; p.dizzy = dizzy; p.stars = mood.stars; p.phase = mood.phase
        }
    }

    // MARK: - Expression entry point (Motion.cs)

    static func expression(_ a: Creature, _ p: inout Posture, state: String, t: Double, jump: Double) {
        if state == "walk" || state == "run" { return }
        if a.group == "mustelid" { mustelidAct(a, &p, state, t, jump); return }
        if a.group == "birds" { avianAct(a, &p, state, t, jump); return }
        if a.gait == .waddle { birdMotion(a, &p, state, t, jump); return }
        if a.muzzle == .smooth { actWild(a, &p, state, t, jump); return }
        if a.ham != nil { hamsterRest(a, &p, state, t) }
        mammal(a, &p, state, t, jump)
    }

    // MARK: - Swipe / Strike (Contacts.cs, WildMotion.cs, Mustelids.cs, SmallBodies.cs)

    private static func frontBeat(_ a: Creature, _ p: inout Posture, _ before: Posture, _ paw: Int, _ up: Double, _ hit: Double, _ sign: Double) {
        let bird = a.gait == .waddle, small = a.group == "chick"
        p.hips = before.hips + V(-sign * 1.1 * up, 1.3 * up - 2.6 * hit, 0)
        p.chest = before.chest + V(-sign * 2.15 * up, 2.1 * up - 7 * hit, 6.4 * hit)
        p.head = before.head + V(sign * (4.3 * hit - 1.91 * up), 2.52 * up - (bird ? 8 : 8.3) * hit, 5.5 * hit)
        p.look.y += 0.11 * hit
        for i in 0..<2 {
            let n = i == 0 ? 1.0 : -1.0
            if paw != 3 && i != paw - 1 { continue }
            let lift = bird ? V((small ? 29 : 35) * n, 36, 11) : V(18 * n, 31, 30)
            let end = bird ? V(17 * n, 5.5, 24) : V(7.4 * n, 0, 31)
            let tip = V.mix(before.foot(i), lift, up)
            p.put(i, V.mix(tip, end, hit))
        }
    }

    private static func mustelidStrike(_ a: Creature, _ p: inout Posture, _ paw: Int, _ t: Double) {
        let both = paw == 3
        let side = both ? 0.0 : (paw == 1 ? 1.0 : -1.0)
        let raised = Ease.window(t, 0.005, 0.206, 0.232, 0.4)
        let drop = Ease.window(t, 0.232, 0.40, 0.518, 0.845)
        let carry = Ease.window(t, 0.005, 0.194, 0.616, 0.962)
        let load = Ease.pulse(t, 0.417, 0.125)
        let chestUp = (both ? 10.61 : 5.73) * raised
        p.chest += V(-side * raised * 2.53, chestUp - 2.1 * load, drop * 4.81 - 3.11 * raised)
        p.hips += V(-side * raised * 0.93, -3.65 * raised + 1.02 * load, 2.64 * drop)
        p.head += V(-side * raised * 4.25, chestUp - 2.21 * load, -5.14 * raised + 1.86 * drop)
        p.look.z -= side * 0.173 * raised; p.look.y += 0.14 * drop - 0.068 * raised
        p.earL += 0.247 * load; p.earR += 0.22 * load
        p.open *= 1 - 0.34 * load; p.spark = 0.69 * carry
        p.cradle.y += 2.35 * raised
        p.tailSide += 0.293 * side * raised; p.tailRise += 0.14 * load
        for i in 0..<2 {
            if !both && i != paw - 1 { continue }
            let sign = 1.0 - Double(i) * 2
            let home = p.foot(i)
            let tip = V.mix(home, V(sign * 13.4, 5.98, 31), carry)
            var wrist = V.mix(tip, V(sign * (both ? 26.3 : 24.5), 30.05, 24.8), raised)
            wrist = V.mix(wrist, V(sign * (both ? 8.1 : 6.45), 0, 37.5), drop)
            wrist.x += sign * 4.91 * (4 * raised * (1 - raised))
            p.put(i, wrist)
            if i == 0 { p.wristL = 0.65 * raised } else { p.wristR = 0.65 * raised }
        }
    }

    private static func littleSwipe(_ a: Creature, _ p: inout Posture, _ prior: Posture, _ paw: Int, _ up: Double, _ hit: Double, _ sign: Double) {
        if a.gait == .slither {
            p.hips = prior.hips
            p.chest = prior.chest + V(-3 * sign * up, -10.2 * hit, 9.74 * hit)
            p.head = prior.head + V(sign * (5 * hit - 7 * up), 4 * up - 20.52 * hit, 15.54 * hit - 6.3 * up)
            p.head.y = max(24.8, p.head.y)
            p.look.y += 0.335 * hit
            p.fl = p.head + V(0, -3, 15.7); p.fr = p.fl; p.mouth += 0.31 * up
            return
        }
        p.chest = prior.chest + V(-1.61 * sign * up, 3.1 * up - 3 * hit, 3.45 * hit)
        p.hips = prior.hips
        p.head = prior.head + V(-2.5 * sign * up, 3.7 * up - 4.6 * hit, 4.47 * hit)
        for i in 0..<2 {
            let s = i == 0 ? 1.0 : -1.0
            var q = prior.foot(i)
            if paw == 3 || paw == i + 1 {
                q = V.mix(q, prior.chest + V(s * (isBug(a) ? 14 : 21), 6.7, 13.8), up)
                q = V.mix(q, V(s * 9.1, 1.21, isBug(a) ? 23 : 35), hit)
            }
            p.put(i, q)
        }
    }

    static func swipe(_ a: Creature, _ p: inout Posture, before: Posture, paw: Int, t: Double) {
        let high = Ease.window(t, 0.02, 0.21, 0.256, 0.4)
        let touch = Ease.window(t, 0.25, 0.404, 0.54, 0.80)
        let side = paw == 3 ? 0.0 : (paw == 1 ? 1.0 : -1.0)
        let left = p.slapL, right = p.slapR
        p = before
        p.slapL = left; p.slapR = right
        if a.group == "mustelid" { mustelidStrike(a, &p, paw, t); return }
        if a.group == "birds" { avianStrike(a, &p, before, paw, high, touch, side); return }
        if a.gait == .waddle || a.ham != nil { frontBeat(a, &p, before, paw, high, touch, side); return }
        if a.gait == .pear {
            p.hips = before.hips + V(-side * high, 1.5 * high - 9 * touch, 2.8 * touch)
            p.chest = before.chest + V(-2 * side * high, 1.5 * high - 15 * touch, 9.4 * touch)
            p.head = before.head + V(-3 * side * high, 2.58 * high - 19 * touch, 13.65 * touch)
            for i in 0..<2 {
                let active = paw == 3 || i == paw - 1
                let s = i == 0 ? 1.0 : -1.0
                var hand = before.foot(i)
                if active {
                    hand = V.mix(hand, before.chest + V(22 * s, 4.8, 13.5), high)
                    hand = V.mix(hand, V(s * 11, 9.5, 34), touch)
                } else { hand += V(3.3 * s, 4 * high - 6 * touch, 6 * touch) }
                p.put(i, hand)
            }
            return
        }
        littleSwipe(a, &p, before, paw, high, touch, side)
    }

    // MARK: - Reply / Play / ProtectContacts (Contacts.cs)

    static func reply(_ a: Creature?, _ p: inout Posture, _ time: Double, _ volume: Double) {
        let prev = p
        Moves.call(&p, age: time, volume: volume)
        guard let a = a else { return }
        let call = p.call
        let scale = isBug(a) ? 0.11 : (a.gait == .pear ? 0.34 : (a.ham != nil ? 0.39 : 0.61))
        p.hips = V.mix(prev.hips, p.hips, scale)
        p.chest = V.mix(prev.chest, p.chest, scale)
        p.head = V.mix(prev.head, p.head, scale)
        p.look = V.mix(prev.look, p.look, scale)
        if isBug(a) {
            p.mouth = 0; p.happy = prev.happy
            p.cradle.z = max(p.cradle.z, 0.72 * call)
        } else if a.gait == .slither {
            p.mouth = call * (0.475 + 0.21 * S(6.8 * time))
            p.look.x += 0.092 * call * S(time * 1.42)
        } else if a.gait == .creep {
            p.mouth *= 0.3; p.head.y += 0.69 * S(time * 4.86) * call
        } else if a.gait == .pear {
            p.mouth *= 0.41; p.happy *= 0.41
            p.look.y += 0.069 * S(time * 2.3) * call
        } else if a.gait == .leap {
            p.mouth *= 0.51 + 0.37 * S(time * 2.25)
            p.earL = (0.8 + 0.52 * S(time * 2.26)) * call
        } else if a.gait == .bound || a.ham != nil {
            p.mouth *= a.ham != nil ? 0.43 : 0.11
            p.head.z += 0.81 * S(time * 5.4) * call
        }
    }

    private static func mustelidToy(_ a: Creature, _ p: inout Posture, _ t: Double, _ weight: Double) {
        let wave = S(t * (a.kind == "ferret" ? 2.21 : 2.68))
        let sway = S(t * 0.58)
        var q = p
        q.hips = V(2.21 * sway, 21, -19)
        q.chest = V(0, 20.42, 16.8)
        q.head = V(0.92 * wave, 38.74 + 0.64 * wave, 29.61)
        q.look = V(0.078 * wave, 0.167, 0.095 * sway)
        q.stretch = 1; q.cradle = V(1.5 * sway, 4.51, 0.33)
        q.smile = 0.63; q.spark = 0.73; q.blush = 0.415
        q.fl = V(10.48, 6.67 + 2.8 * wave, 36.5); q.fr = V(-10.48, 6.67 - 2.8 * wave, 36.5)
        q.tailSide += 0.28 * S(0.83 * t); q.tailRise += 0.15
        p = Posture.mix(p, q, weight)
    }

    static func play(_ a: Creature?, _ p: inout Posture, _ t: Double, _ weight: Double) {
        guard let a = a else { Moves.carry(&p, time: t, weight: weight); return }
        if a.group == "mustelid" { mustelidToy(a, &p, t, weight); return }
        var q = p
        let beat = S(t * (a.ham == nil ? 1.91 : 3.3))
        q.look = V(0.086 * beat, 0.24, 0.076 * beat)
        q.spark = 0.72; q.smile = 0.55; q.stretch = 1
        if a.gait == .slither {
            q.chest = V(2.66 * beat, 18, 7)
            q.head = V(2.27 * beat, 24.8 - 2.3 * beat, 20.06)
            q.mouth = 0.66 + 0.2 * beat
        } else if a.gait == .waddle {
            q.chest = V(0, 24, 12); q.head = V(2.5 * beat, 40 - 5 * beat, 25)
            q.look.y = 0.44 + 0.17 * beat
            q.fl = V(27, 20 + 3 * beat, 8); q.fr = V(-27, 20 - 3 * beat, 8)
        } else if isBug(a) {
            q.cradle.z = 0.85
            q.hips.y += 5; q.chest.y += 6
            q.head += V(2 * beat, 4, 4)
            q.fl = V(5, 10 + 2 * beat, 29); q.fr = V(-5, 10 - 2 * beat, 29)
        } else if a.gait == .pear {
            q.hips = V(0, 28, 0); q.chest = V(0, 45, 8); q.head = V(0, 63, 15)
            q.fl = V(11, 14 + 2.3 * beat, 34); q.fr = V(-11, 14 - 2.3 * beat, 34)
        } else {
            let low = a.gait == .creep || a.gait == .leap
            let height: Double = low ? 26 : 42
            q.head = V(1.22 * beat, height + 1.03 * beat, 21)
            q.chest = V(0, low ? 16 : 22, 11)
            q.fl = V(9.7, 7 + 3 * beat, 35); q.fr = V(-9.7, 7 - 3 * beat, 35)
            q.tailSide += 0.23 * beat
        }
        p = Posture.mix(p, q, weight)
    }

    static func protectContacts(_ a: Creature, _ p: inout Posture, _ state: String) {
        if a.gait == .slither || a.layout == .lagoon || isBug(a) {
            p.open = 1
            p.happy = 0
        }
        if isBug(a) {
            p.mouth = 0
            if state == "sleep" { p.cradle.z = 0 }
        }
    }
}
