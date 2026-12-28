import Foundation

// Port of upstream v2.3.0 src/PandaMotion.cs (Travel / AtRest / Seat / TurnTime / ClearCheeks).
enum PandaMotion {
    static func travel(_ p: inout Posture, _ phase: Double, _ gait: Double) {
        let w = Ease.tau * phase
        let gallop = Ease.smooth(gait), walk = 1 - gallop
        let sway = sin(w - 0.28), shoulder = sin(w - 1.63)
        let weight = cos(2 * w - 0.63)
        p.hips.x += 1.55 * walk * sway
        p.chest.x += 1.25 * walk * shoulder
        p.hips.y += -0.95 + 0.52 * walk * weight
        p.chest.y += -3.2 + 0.82 * walk * cos(2 * w - 1.18)
        p.head.y += -5.4 + walk * 0.83 * cos(2 * w - 2.28)
        p.head.z += 2.65 + walk * 0.85 * sin(2 * w)
        p.head.x += 1.25 * walk * sin(w - 2.13)
        p.hipTilt += 0.065 * walk * sway
        p.chestTilt += 0.056 * walk * shoulder
        p.look.z += 0.078 * walk * sin(w - 1.9)
        p.look.y += 0.045 * walk + 0.032 * cos(2 * w - 1.67)
        p.earL += 0.095 * walk * sin(2 * w - 2.9)
        p.earR += 0.085 * walk * sin(2 * w - 3.1)
        p.tailRise = 0.12 + 0.105 * cos(w - 0.9) - 0.13 * gallop
        p.tailSide = 0.315 * sin(w - 1.28) * walk + 0.13 * sin(w - 1) * gallop
        p.bend = 0.19 + 0.32 * cos(w - 2.31)
        p.hook = -0.40 * sin(w - 2.3)
        p.ripple = 0.055
        p.tiltTip = 0.13 * sin(w - 2.86)
        for i in 0..<4 {
            var q = p.foot(i)
            q.x += (i % 2 == 0 ? 1 : -1) * (i < 2 ? 1.5 : 1.95) * walk
            q.y *= 1 - 0.21 * walk
            p.put(i, q)
        }
    }

    static func seat(_ p: inout Posture, _ time: Double) {
        p.hips.y -= 0.8
        p.chest.y -= 1.45
        p.head.y -= 2.45
        p.bl.x = 15; p.br.x = -15
        p.look.x *= 0.72
        p.look.z += 0.065 * sin(2.15 * time)
        p.tail(0.22, 0.88, 0.18, 0.40)
        p.cradle = V(1, 0, 0)
    }

    static func atRest(_ p: inout Posture, _ action: String, _ age: Double, _ right: Bool) {
        if action == "sit" { seat(&p, age) }
        if action != "idle" && action != "rise" { return }
        let time = age.truncatingRemainder(dividingBy: 4.8)
        let sniff = Ease.pulse(time, 1.02, 0.17) + 0.65 * Ease.pulse(time, 1.36, 0.13)
        let stop = Ease.pulse(age, 0.23, 0.18), rebound = Ease.pulse(age, 0.43, 0.18)
        p.hips.y -= 1.2
        p.chest.y -= 3.3 + stop
        p.head.y -= 5.1 + 1.7 * stop - 1.1 * rebound + 1.5 * sniff
        p.head.z += 2.3 + sniff
        p.look.y += 0.085 + 0.06 * sniff
        p.earL += 0.15 * Ease.pulse(time, 1.48, 0.2)
        let side = right ? -1.0 : 1.0
        p.tail(0.18 + 0.055 * sin(age * 2.3), side * (0.62 + 0.16 * sin(age * 2.07)),
               0.28 + 0.19 * cos(age * 2.4), side * (0.48 + 0.42 * sin(age * 2.07 - 0.94)))
        p.ripple = 0.055
        p.tiltTip += side * (0.41 * Ease.pulse(age, 0.37, 0.29) - 0.20 * Ease.pulse(age, 0.63, 0.25))
    }

    static func turnTime(_ delta: Double) -> Double {
        return 0.285 + 0.275 * Ease.ramp(abs(delta), 0.3, 2.76)
    }

    static func clearCheeks(_ p: inout Posture, _ paw: Int, _ t: Double) {
        let arc = Ease.window(t, 0.025, 0.145, 0.34, 0.40)
        if paw != 2 { p.fl += V(3, 0, 5) * arc }
        if paw != 1 { p.fr += V(-3, 0, 5) * arc }
        p.head.z -= 1.5 * arc
    }

    static func hug(_ age: Double, _ turn: Double, _ seated: Bool) -> Posture {
        let lead = turnTime(turn)
        let s = age - lead
        var p = Moves.sit(age, false)
        seat(&p, age)
        let wrap = Ease.window(s, 0.12, 0.56, 1.40, 1.90)
        let lift = Ease.window(s, 0.33, 0.665, 1.32, 1.70)
        let snug = Ease.pulse(s, 0.68, 0.21) + 0.56 * Ease.pulse(s, 1.32, 0.19)
        let peek = Ease.window(s, 0.76, 1.02, 1.17, 1.44)
        let reach = Ease.window(s, -0.03, 0.28, 1.775, 2.015)
        let settle = Ease.pulse(s, 0.16, 0.16)
        let tuck = Ease.window(s, 0.32, 0.64, 0.78, 1.02) + 0.75 * Ease.pulse(s, 1.33, 0.20)
        p.cradle.y = wrap
        p.cradle.z = lift
        p.chest.y += 3.85 * reach - 1.55 * snug - 1.1 * settle
        p.chest.x = 1.65 * settle - 1.24 * peek
        p.head = V(2.6 * settle - 3.65 * peek, 60.7 + 4 * reach - 4.1 * tuck + 1.6 * peek - 2 * settle, 11.1 + 2.1 * tuck)
        p.look = V(0.24 * (1 - lift) + 0.15 * settle - 0.11 * peek, 0.17 * settle + 0.23 * tuck - 0.145 * peek,
                   0.105 * settle - 0.065 * tuck - 0.305 * peek + 0.13 * Ease.pulse(s, 1.39, 0.27))
        p.fl = arm(s, 1, reach, wrap, lift, snug)
        p.fr = arm(s, -1, reach, wrap, lift, snug)
        p.curlFL = 0.44 * wrap; p.curlFR = 0.44 * wrap
        p.wristL = 0.22 * lift; p.wristR = 0.22 * lift
        p.open = 1
        p.happy = Ease.window(s, 0.395, 0.575, 0.785, 0.935) + Ease.window(s, 1.235, 1.32, 1.405, 1.55)
        p.pupil = 0.86 * peek
        p.smile = 0.7 + 0.3 * snug
        p.blush = 0.88 * reach
        p.earL = 0.31 * tuck - 0.14 * Ease.pulse(s, 1.05, 0.16)
        p.earR = 0.27 * tuck + 0.24 * Ease.pulse(s, 1.11, 0.15)
        p.spreadL = 0.19 * tuck
        p.spreadR = 0.27 * tuck
        p.gazeX = 0.52 * settle - 0.20 * peek
        p.gazeY = 0.7 * settle - 0.4 * peek
        p.hearts = Ease.window(s, 0.46, 0.64, 1.3, 1.73)
        p.phase = 0.76 * age
        if seated {
            p.look.x += 0.265 * Ease.window(age, 0, 0.34, 2.04, 2.58)
            return p
        }
        if age >= lead { return p }
        let t = age / lead
        var walk = Moves.idle(age)
        walk.tail(0.20, 0.67, 0.29, 0.28)
        let cycles = 1 + floor(abs(turn) / 1.3)
        let height = Ease.ramp(abs(turn), 0.22, 1) * 8
        for i in 0..<4 {
            var foot = walk.foot(i)
            foot.y = height * max(0, sin(Ease.tau * cycles * t) * (i == 0 || i == 3 ? 1 : -1))
            walk.put(i, foot)
        }
        return Posture.mix(walk, p, Ease.ramp(t, 0.24, 1))
    }

    private static func arm(_ s: Double, _ sign: Double, _ reach: Double, _ wrap: Double, _ lift: Double, _ snug: Double) -> V {
        let early = Ease.pulse(s, sign > 0 ? 0.27 : 0.34, 0.19)
        let raised = V(sign * (13.6 - 3.7 * wrap + early * 1.7), 21.5 + 7.6 * lift + 1.8 * early - 0.65 * snug,
                       18 + wrap * 15.5 + 2.7 * lift)
        return V.mix(V(sign * 7.5, 0, 18), raised, reach)
    }
}
