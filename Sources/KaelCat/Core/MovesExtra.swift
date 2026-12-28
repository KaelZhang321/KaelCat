import Foundation
// New procedural poses built on shared Posture fields so all 89 animal species inherit them
// through AnimalMotion, plus the "tsundere / stubborn mouth" reaction lines.

extension Moves {
    /// Mouse-spin overload: wobbles, flops onto side/back, lies flat with orbiting stars and
    /// paw twitches, then sits back up unimpressed. `t` is normalized 0..1 (≈3.8s).
    static func dizzyFaint(_ t: Double) -> Posture {
        let time = t * 3.8
        var wobbleBase = Moves.idle(time)
        let wAmp = 0.24 * fade(t, 0.0, 0.09) * (1.0 - fade(t, 0.22, 0.32))
        wobbleBase.yaw = 0.34 * S(t * 6.0) * wAmp / 0.24
        wobbleBase.roll = wAmp * S(t * 7.4)
        wobbleBase.chestTilt = -0.18 * wAmp * S(t * 9.0)
        wobbleBase.head.y -= 7 * wAmp
        wobbleBase.look = V(0.28 * S(t * 8.2), 0.16, 0.34 * C(t * 7.1)) * fade(t, 0, 0.08)
        wobbleBase.dizzy = fade(t, 0.02, 0.12) * (1 - fade(t, 0.86, 0.98))
        wobbleBase.open = 1 - 0.55 * fade(t, 0.04, 0.14)

        // Side/back flop pose grounded with the same limb basis as Moves.stumble's final flop.
        var flop = Posture.stand()
        flop.offset.y = 8
        flop.roll = 2.58
        flop.hips = V(-9.8, 19, -7.5)
        flop.chest = V(-9.8, 19, 20)
        flop.head = V(-11.5, 27, 35)
        flop.look = V(-0.38, 1.02, 0.14)
        flop.fl = V(13.6, -18, 22)
        flop.fr = V(-32, -15, 22)
        flop.bl = V(15.6, -14, -13)
        flop.br = V(-26.5, -17, -13)
        flop.curlFL = 0.45
        flop.curlFR = 0.35
        flop.curlBL = 0.25
        flop.curlBR = 0.30
        flop.open = 0.14
        flop.mouth = 0.32
        flop.tail(0.42, 0, 0.28, -0.85)

        // Gravity drop + soft landing bounce.
        let fall = fade(t, 0.19, 0.30)
        var p = Posture.mix(wobbleBase, flop, fall * fall)
        let land = bump(t, 0.318, 0.026)
        p.offset.y += 3.5 * land
        p.hips.y -= 2.0 * land
        p.chest.y -= 2.2 * land

        // Flat-on-the-floor act: stars, slow breathing, head sway and two lazy paw twitches.
        let flat = hold(t, 0.29, 0.36, 0.84, 0.94)
        p.stars = flat * 0.95
        p.dizzy = max(p.dizzy, flat * 0.72)
        p.open = L(p.open, 0.12, flat)
        p.mouth = L(p.mouth, 0.30, flat)
        let breath = sin(time * 2.3) * 0.5
        p.chest.y += breath * flat
        p.head.y += breath * 0.5 * flat
        p.look.z += 0.22 * S(time * 1.9) * flat
        let kickA = bump(t, 0.47, 0.018) + bump(t, 0.72, 0.014)
        let kickB = bump(t, 0.54, 0.016)
        p.fr.y += 7.5 * kickA
        p.br.y += 4.5 * kickB
        p.fl.y += 4.0 * kickB
        p.tailSide += 0.42 * S(time * 6) * kickA
        p.wave = time * 3.0

        // Shake it off and sit back up, pretending nothing happened.
        if t > 0.84 {
            let up = fade(t, 0.84, 1.0)
            p = Posture.mix(p, Moves.sit(time * 0.5, false), up)
            p.look.z += 0.24 * S(t * 70) * bump(t, 0.90, 0.06)
            p.stars = 0
        }
        return p
    }

    /// Tsundere "humph": sits up, turns head away with chin high, lashes tail and blushes a bit,
    /// then sneaks a sideways glance back. Duration ≈2.4s.
    static func humph(_ t: Double) -> Posture {
        var p = Moves.sit(0.65, false)
        let turn = hold(t, 0.04, 0.24, 0.74, 0.96)
        p.look.x = L(p.look.x, -0.64, turn)
        p.look.y = L(p.look.y, -0.12, turn)
        p.look.z = L(p.look.z, -0.18, turn)
        p.head.x -= 3.2 * turn
        p.chestTilt += -0.06 * turn
        p.earL += 0.24 * turn
        p.earR -= 0.20 * turn
        p.spreadL += 0.8 * turn
        p.blush = 0.32 * bump(t, 0.38, 0.26)
        p.mouth = max(p.mouth, 0.14 * turn)
        // Crossed/tucked proud front paws.
        let tuckPaw = hold(t, 0.10, 0.28, 0.72, 0.94)
        p.fl.z -= 3.5 * tuckPaw
        p.fr.z -= 3.5 * tuckPaw
        p.curlFL += 0.28 * tuckPaw
        p.curlFR += 0.28 * tuckPaw
        // Tail flicks hard while looking away, then softens.
        let lash = hold(t, 0.12, 0.26, 0.70, 0.88)
        p.tailSide += 0.48 * lash * S(t * 18.0)
        p.wave = t * 14.0
        p.ripple = 0.35 * lash
        // Quick guilty peek back near the end.
        let peek = hold(t, 0.76, 0.83, 0.88, 0.97)
        p.look.x = L(p.look.x, -0.22, peek)
        p.look.z = L(p.look.z, 0.05, peek)
        p.open = 1 - 0.2 * bump(t, 0.05, 0.05)
        return p
    }

    /// Mischievous "come at me" beckon: raised forepaw curling three times, head tilted, squinty eyes.
    static func taunt(_ t: Double) -> Posture {
        var p = Moves.sit(0.4, false)
        let liftEnv = hold(t, 0.06, 0.26, 0.76, 0.98)
        p.fl += V(-3.5, 18, 13) * liftEnv
        p.wristL = (0.5 + 0.5 * S(t * 15.0)) * 1.1 * liftEnv
        p.curlFL = (0.35 + 0.35 * S(t * 15.0)) * liftEnv
        p.head.x += 1.8 * liftEnv
        p.look = V(0.22 * liftEnv, 0.06, 0.26 * liftEnv)
        p.open = L(1.0, 0.52, liftEnv)
        p.happy = max(p.happy, 0.28 * liftEnv)
        p.mouth = max(p.mouth, 0.18 * liftEnv)
        p.tailSide += 0.26 * S(t * 12) * liftEnv
        p.earL -= 0.08 * liftEnv
        return p
    }
}

/// Stubborn / tsundere one-liners paired with mouse-spin, shake and poke interactions.
enum TsundereLines {
    static let dizzy: [String] = [
        "我才没晕，是鼠标先动的手。",
        "本喵只是顺势躺一下，谁晕了？",
        "哼，是地板自己不结实。",
        "这点转圈小意思……地板别晃啊。",
        "我没输，我只是战略性躺平。",
        "转晕算什么本事，有本事别停。",
        "本喵闭眼了，不代表我认输。",
        "星星真好看……我什么都没说。",
        "再转一圈我就……睡给你看。",
        "这不是晕，这是猫猫 Yoga 休息式。",
        "我没转，是整个世界在围着我转。",
        "躺一会儿而已，别得意太早。"
    ]

    static let shake: [String] = [
        "晃什么晃，眼晕可别赖我。",
        "别摇了，本喵才没有紧张。",
        "你晃你的，我才不跟着慌呢。",
        "鼠标都要被你甩飞了，哼。",
        "手抖就去喝水，别拿我开涮。"
    ]

    static let poke: [String] = [
        "再戳也不理你……手别停也行。",
        "哼，就这点力气还想逗我？",
        "我可不是召之即来的小猫（快来）。",
        "再点点点，我就咬你的鼠标啦。",
        "你越戳，我越不在乎——哼。"
    ]
}
