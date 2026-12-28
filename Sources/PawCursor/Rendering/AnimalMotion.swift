import Foundation

// Species-specific behaviour layered over the common action pose (2.3 parity pass).
enum SpeciesMotion {
    static func apply(_ a: Creature, state: String, age: Double, time: Double, _ p: inout Posture) {
        let asleep = state == "sleep" || state == "lieDown"
        let sitting = state == "sit" || state == "idle" || state == "pet"
        let active = state == "pounce" || state == "walk" || state == "knead" || state == "purr360"

        switch a.gait {
        case .pear:
            // Milk frog hugs its belly; hopping lifts the pear body, calls inflate the throat.
            if asleep {
                p.tuck = max(p.tuck, 0.72)
                p.cradle.y = 0.18
            } else if state == "pounce" {
                p.cradle.y = 0.42
                p.offset.y += 8 * sin(Ease.limit(age / 0.95) * .pi)
            } else {
                p.cradle.y = 0.88
                p.hips.y += 1.8 * sin(time * 2.35)
                p.chest.y += 1.4 * sin(time * 2.35 + 0.3)
                p.head.y += 1.1 * sin(time * 2.35 + 0.6)
                if state == "wash" { p.head.x += 4.5 * sin(time * 4.2) }
            }
        case .slither:
            if asleep {
                p.cradle.z = 0
                p.cradle.x = 0.15; p.cradle.y = 0.1
                p.tuck = max(p.tuck, 0.45)
            } else {
                let glide = state == "pounce" ? 1.0 : (state == "walk" ? 0.92 : 0.08)
                p.cradle.z = glide
                p.cradle.x = sin(time * 3.1) * (0.35 + 0.65 * glide)
                p.cradle.y = cos(time * 3.1) * (0.35 + 0.65 * glide)
                p.hips.y += 1.6 * sin(time * 3.4)
                p.chest.y += 2.2 * sin(time * 3.4 + 0.6)
                p.head.y -= 1.9 * sin(time * 3.4 + 0.9)
                p.head.z += 1.4 * sin(time * 2.2)
                if state == "knead" || state == "wash" { p.head.y += 2.4 * sin(time * 6.5) }
            }
        case .creep:
            if asleep {
                p.cradle.z = 0; p.tuck = max(p.tuck, 0.5)
                p.cradle.x = 0.2; p.cradle.y = 0.05
            } else {
                p.cradle.x = sin(time * 1.9) * 0.72
                p.cradle.y = cos(time * 1.9) * 0.48
                p.cradle.z = state == "walk" || state == "pounce" ? 0.55 : 0.12
                p.hips.x += 2.4 * sin(time * 1.45)
                p.hips.z += 3.4 * sin(time * 2.9) * 0.6
                p.hips.y -= 1.8
                p.head.y += 1.3 * sin(time * 2.3)
                if state == "knead" { p.head.x += 3.2 * sin(time * 5.2); p.head.y += 2.0 * abs(sin(time * 5.2)) }
            }
        case .leap:
            if asleep {
                p.cradle.z = 0
                p.tuck = max(p.tuck, 0.55)
                p.chest.z += 0.8 * sin(time * 1.7)
            } else {
                if state == "pounce" {
                    let u = Ease.limit(age / 0.95)
                    p.cradle.z = sin(u * .pi)
                    p.offset.y += 10 * sin(u * .pi)
                } else {
                    p.cradle.z = state == "walk" ? 0.35 * abs(sin(time * 5.0)) : 0
                }
                // Throat pouch breathes; calls and puffed cheeks swell it.
                let puff = 0.2 + 0.2 * sin(time * 2.1) + 0.6 * max(p.call, p.mouth)
                p.call = max(p.call, min(0.9, puff))
                p.chest.y += 1.3 * sin(time * 2.1)
                if sitting { p.head.y += 1.6 * abs(sin(time * 2.7)) }
            }
        case .bee, .butterfly, .ladybird:
            if asleep || sitting {
                p.cradle.z = 0
                p.tuck = max(p.tuck, asleep ? 0.4 : 0)
            } else {
                p.cradle.z = 0.78 + 0.18 * sin(time * 3.4)
                p.offset.y += 18 + 5.5 * sin(time * (a.gait == .butterfly ? 2.1 : 4.6))
                p.head.y += 1.4 * sin(time * 6.3)
                p.hips.x += 2.2 * sin(time * 3.2)
            }
        case .waddle:
            // Webbed birds waddle side to side; penguins/chicks flap and bounce.
            let w = sin(time * 4.8)
            p.hips.x += 3.0 * w
            p.chest.x += 2.1 * w
            p.head.x += 2.2 * w
            p.yaw += 0.055 * w
            let percher = a.kind == "parrot" || a.kind == "sparrow" || a.kind == "crow"
            if percher && !asleep {
                p.head.y += 2.4 * sin(time * 3.4)
                p.yaw += 0.05 * sin(time * 1.6)
                if state == "knead" {
                    // Pecking: quick beak dips.
                    let peck = abs(sin(time * 5.6))
                    p.head.y -= 7.0 * peck
                    p.head.z += 5.5 * peck
                } else if state == "wash" {
                    // Preening: head sweeps toward each shoulder.
                    p.head.x += 5.2 * sin(time * 3.1)
                    p.head.y += 2.2 * sin(time * 6.2)
                } else if state == "pounce" || state == "roll" {
                    p.offset.y += 9 * abs(sin(time * 8.6))
                    p.open = max(p.open, 0.35 + 0.25 * sin(time * 8.6))
                }
            } else if !percher && !asleep {
                let chick = a.kind == "chick"
                if state == "knead" {
                    // Chick scavenges: quick low pecks; penguins pat the ground with webbed feet.
                    if chick {
                        let peck = abs(sin(time * 4.42))
                        p.head.y -= 11.0 * peck
                        p.head.z += 8.5 * peck
                        p.chest.y -= 4.5 * peck
                        p.look.y += 0.5 * peck
                    } else {
                        p.offset.y += 3.0 * abs(sin(time * 4.1))
                        p.open = max(p.open, 0.3 + 0.2 * sin(time * 4.1))
                    }
                } else if state == "wash" {
                    // Preen: beak sweeps toward a lifted wing; penguins beat their flippers.
                    let clean = max(0, sin(time * 1.6))
                    p.head.x += (chick ? 7.0 : 4.5) * clean
                    p.head.y -= (chick ? 3.2 : 1.8) * clean
                    p.open = max(p.open, 0.2 + 0.45 * clean)
                    p.offset.y += (chick ? 1.5 : 4.0) * abs(sin(time * (chick ? 5.18 : 2.29)))
                } else if state == "pounce" {
                    p.offset.y += (chick ? 11 : 14) * sin(Ease.limit(age / 0.9) * .pi)
                    p.open = max(p.open, 0.7)
                } else if state == "roll" {
                    // Penguin belly slide; chick rolls with a head tilt.
                    if chick {
                        p.yaw += 0.14 * sin(age * 5.2) * max(0, sin(age * 1.4))
                    } else {
                        let slide = 0.5 - 0.5 * cos(age * 3.2)
                        p.hips.y -= 6.5 * slide
                        p.chest.z += 9.0 * slide
                        p.head.z += 12.0 * slide
                        p.offset.y += 1.5 * abs(sin(time * 2.29))
                        p.open = max(p.open, 0.55 * slide)
                    }
                } else if state == "purr360" {
                    p.open = max(p.open, 0.45 + 0.35 * sin(time * (chick ? 5.18 : 2.29)))
                    p.offset.y += 2.0 * abs(sin(time * 1.94))
                } else if sitting {
                    p.head.y += (chick ? 2.8 : 1.8) * abs(sin(time * (chick ? 3.9 : 2.2)))
                    p.hips.y += 1.2 * sin(time * 4.8)
                }
            }
        case .bound, .scurry:
            // Mustelids & hamsters: quick curious head bob and sniffing.
            break
        default:
            break
        }

        if a.ham != nil {
            if asleep {
                p.tuck = max(p.tuck, 0.82)
                p.cradle.y = 0
                p.chest.y += 1.0 * sin(time * 1.8)
            } else if state == "knead" || state == "wash" {
                // Hold a seed and nibble.
                p.cradle.y = 0.96
                p.head.y += 1.6 * sin(time * 15)
                p.head.z += 1.9 * sin(time * 15)
                p.open = max(p.open, 0.12)
            } else {
                p.cradle.y = 0
                // Rapid sniffing bob when standing, slower twitch at rest.
                p.head.y += 2.6 * abs(sin(time * 5.6))
                p.head.z += 1.5 * sin(time * 2.8)
                if sitting { p.hips.y += 1.0 * sin(time * 3.1) }
            }
        }

        if a.group == "mustelid" {
            if asleep {
                p.tuck = max(p.tuck, 0.45)
                p.chest.y += 1.2 * sin(time * 1.9)
            } else {
                p.head.y += 2.4 * abs(sin(time * 3.7))
                p.head.x += 1.8 * sin(time * 2.3)
                p.yaw += 0.045 * sin(time * 2.0)
                if state == "pounce" || state == "walk" {
                    p.hips.y += 3.6 * abs(sin(time * 7.2))
                    p.chest.y += 2.4 * abs(sin(time * 7.2 + 0.6))
                }
                if active && state == "purr360" { p.hips.x += 2.2 * sin(time * 4.1) }
            }
        }
    }
}
