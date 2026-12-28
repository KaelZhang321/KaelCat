import Foundation

extension Pocket {
    struct Vec: Equatable {
        var x: Double
        var y: Double

        static let zero = Vec(0, 0)

        init(_ x: Double = 0, _ y: Double = 0) {
            self.x = x
            self.y = y
        }

        var length: Double {
            sqrt(x * x + y * y)
        }

        static func + (a: Vec, b: Vec) -> Vec { Vec(a.x + b.x, a.y + b.y) }
        static func - (a: Vec, b: Vec) -> Vec { Vec(a.x - b.x, a.y - b.y) }
        static func * (a: Vec, b: Double) -> Vec { Vec(a.x * b, a.y * b) }
        static func * (a: Double, b: Vec) -> Vec { Vec(a * b.x, a * b.y) }
        static func += (a: inout Vec, b: Vec) { a = a + b }
        static func -= (a: inout Vec, b: Vec) { a = a - b }

        func limit(_ distance: Double) -> Vec {
            let d = length
            return d <= distance || d < 1e-7 ? self : self * (distance / d)
        }
    }

    enum MathEx {
        static let tau = Double.pi * 2.0

        static func clamp(_ x: Double, _ a: Double, _ b: Double) -> Double {
            return max(a, min(b, x))
        }

        static func sat(_ x: Double) -> Double {
            return clamp(x, 0.0, 1.0)
        }

        static func smooth(_ start: Double, _ end: Double, _ v: Double) -> Double {
            let t = sat((v - start) / (end - start))
            return t * t * (3.0 - 2.0 * t)
        }

        static func lerp(_ a: Double, _ b: Double, _ t: Double) -> Double {
            return a + (b - a) * t
        }

        static func damp(_ a: Double, _ b: Double, _ rate: Double, _ dt: Double) -> Double {
            return lerp(a, b, 1.0 - exp(-rate * dt))
        }

        static func bell(_ a: Double, _ peak: Double, _ b: Double, _ v: Double) -> Double {
            return smooth(a, peak, v) * (1.0 - smooth(peak, b, v))
        }
    }

    // Locations are ground contacts in logical pixels. The renderer adds height above each contact.
    enum Cue: Int {
        case none, pop, love, tumble, cheer, nap, wave
    }

    enum Stage: Int {
        case ground, gather, air, land
    }

    struct Frame {
        var foot: Vec = .zero
        var time: Double = 0
        var height: Double = 0
        var scaleX: Double = 1
        var scaleY: Double = 1
        var tilt: Double = 0
        var spin: Double = 0
        var bend: Double = 0
        var lookX: Double = 0
        var lookY: Double = 0
        var lid: Double = 0
        var drowse: Double = 0
        var smile: Double = 0
        var wow: Double = 0
        var blush: Double = 0
        var beat: Double = 0
        var dust: Double = 0
        var dustStrength: Double = 0
        var sparks: Double = 2
        var hearts: Double = 2
        var crown: Double = 2
        var sleepPuff: Double = 0
        var cheer: Double = 0
        var sway: Double = 0
        var landing: Double = 0
        var wake: Double = 0
        var tuck: Double = 0
        var awe: Double = 0
        var grin: Double = 0
        // View angles in degrees. Positive yaw faces right and positive pitch looks down.
        var yaw: Double = 0
        var pitch: Double = 0
        var direction: Int = 1
        var flying: Bool = false
    }

    // Movement only changes the ground coordinate during flight. A member of a
    // formation can perform a second, local jump without changing its own slot.
    final class Jumper {
        private static let contactTime: Double = 0.092
        private static let cueHold: Double = 0.32

        private var localFoot: Vec = .zero
        private var carrier: Jumper?

        var foot: Vec {
            carrier == nil ? localFoot : localFoot + carrier!.foot
        }
        private(set) var phase: Stage = .ground
        private(set) var playing: Cue = .none
        private(set) var sleep: Double = 0
        private(set) var clock: Double = 0
        private(set) var landings: Int = 0

        var quiet: Bool {
            phase == .ground && playing == .none && queued == .none
                && sleep < 0.001 && sinceLanding > 0.3 && sinceWake > 0.45 && expression == 0 && expressionTo == 0
                && (carrier == nil || carrier!.quiet)
        }

        var dozing: Bool {
            sleep > 0.99 && forcedNap
        }

        var airborne: Bool {
            phase == .air || (carrier != nil && carrier!.airborne)
        }

        // A passenger can start its next gesture as soon as the current local
        // arc settles. The shared trajectory places no constraint on that time.
        var readyIn: Double {
            let wait = playing == .none ? 0.0 : max(0.0, Jumper.cueHold - actionTime)
            if phase == .gather { return max(wait, prepare - phaseTime + duration + Jumper.contactTime) }
            if phase == .air { return max(wait, duration - phaseTime + Jumper.contactTime) }
            if phase == .land { return max(wait, Jumper.contactTime - phaseTime) }
            return wait
        }

        var unit: Double = 1.0
        var maxRise: Double = 62.0
        var vault: Bool = false // one reserved flight over the kitten, never a group cue
        // Position of the highest safe *resting* foot in device coordinates.
        var ceiling: Double = -Double.infinity
        var stretchLimit: Double = 1.24
        var eyeHeight: Double = 32.0
        var classic: Bool = false

        private let seed: Double
        private let offset: Double
        private var target: Vec = .zero
        private var destination: Vec = .zero
        private var aim: Vec = .zero
        private var look: Vec = .zero
        private var phaseTime: Double = 0
        private var prepare: Double = 0
        private var duration: Double = 0
        private var amplitude: Double = 0
        private var roll: Double = 0
        private var slope: Double = 0
        private var travel: Double = 0
        private var lastPower: Double = 0
        private var flightPower: Double = 0
        private var load: Double = 0
        private var actionTime: Double = 0
        private var quietTime: Double = 0
        private var delay: Double = 0
        private var sinceLanding: Double = 50
        private var sinceWake: Double = 50
        private var wakePower: Double = 0
        private var lean: Double = 0
        private var ear: Double = 0
        private var earSpeed: Double = 0
        private var turn: Double = 0
        private var rest: Double = 0
        private var angle: Double = 0
        private var blinkAt: Double = 0
        private var nextIdle: Double = 0
        private var idleBeat: Double = 50
        private var yawTarget: Double = 0
        private var pitchTarget: Double = 0
        private var yaw: Double = 0
        private var pitch: Double = 0
        private var expression: Double = 0
        private var expressionFrom: Double = 0
        private var expressionTo: Double = 0
        private var expressionAge: Double = 0
        private var expressionHold: Double = 0
        private var sign: Int = 1
        private var queuedSign: Int = 1
        private var blinkCount: Int = 0
        private var queued: Cue = .none
        private var jumpCue: Cue = .none
        private var forcedNap: Bool = false
        private var wasFlying: Bool = false
        private var blending: Bool = false
        private var doubleBlink: Bool = false
        private var previousGesture = Frame()

        init(_ index: Int) {
            self.seed = Double(index) * 1.648
            self.offset = sin(self.seed + 0.37)
            reset(.zero)
        }

        func reset(_ at: Vec, transport: Jumper? = nil) {
            carrier = transport
            pin(at)
            aim = localFoot + Vec(28.0 * unit, -34.0 * unit)
            look = .zero
            phaseTime = 0; actionTime = 0; quietTime = 0; delay = 0
            ear = 0; earSpeed = 0; lean = 0; turn = 0; angle = 0; roll = 0; rest = 0; sleep = 0; clock = 0
            yaw = 0; pitch = 0; yawTarget = 0; pitchTarget = 0
            expression = 0; expressionFrom = 0; expressionTo = 0; expressionAge = 0; expressionHold = 0
            idleBeat = 50; sinceLanding = 50; sinceWake = 50
            blinkCount = 0; landings = 0
            sign = 1; queuedSign = 1
            wakePower = 0; lastPower = 0; flightPower = 0; amplitude = 0
            vault = false
            playing = .none; queued = .none; jumpCue = .none
            phase = .ground
            forcedNap = false; wasFlying = false; blending = false; doubleBlink = false
            blinkAt = 2.42 + 0.93 * sin(seed)
            nextIdle = 4.3 + 0.61 * sin(seed)
        }

        // Re-anchoring a live figure keeps its expression, cue and vertical motion.
        func pin(_ at: Vec) {
            target = at
            destination = at
            localFoot = at
            slope = 0
        }

        func trigger(_ cue: Cue, direction: Int, after: Double) {
            if cue == .none { return }
            if cue != .nap { stimulate() }
            if classic && expressionTo != 0 { express(0, 0) }
            queued = cue
            queuedSign = direction < 0 ? -1 : 1
            delay = max(0.0, after)
        }

        // A single signed channel crosses the neutral print when changing faces.
        // Positive is the open-mouthed cheer, negative is the toothy smile.
        private func express(_ value: Double, _ hold: Double) {
            expressionFrom = expression
            expressionTo = value
            expressionAge = 0
            expressionHold = hold
            if value == 0 { return }
            idleBeat = 50
            nextIdle = max(nextIdle, clock + hold + 0.5)
            // Finish a closing eyelid before changing the print. Defer an
            // upcoming blink and omit a second blink that has not started yet.
            if blinkAt > clock + 0.041 {
                blinkAt = max(blinkAt, clock + hold + 0.38)
            } else {
                if clock < blinkAt + 0.132 { doubleBlink = false }
                expressionAge = min(0.0, clock - blinkAt - (doubleBlink ? 0.248 : 0.092))
            }
        }

        func clearExpression() {
            if classic { express(0, 0) }
        }

        func previewExpression(_ id: Int) {
            if !classic || (id != 2 && id != 3) { return }
            if playing != .none {
                previousGesture = read()
                blending = true
                actionTime = 0
            }
            playing = .none
            queued = .none
            express(id == 2 ? 1.0 : -1.0, 0.94)
        }

        private func updateExpression(_ dt: Double) {
            if expression == 0 && expressionTo == 0 { return }
            expressionAge += dt
            let t = expressionAge
            if expressionTo == 0 {
                expression = expressionFrom * (1.0 - MathEx.smooth(0, 0.09, t))
            } else if t > expressionHold {
                expression = expressionTo * (1.0 - MathEx.smooth(expressionHold, expressionHold + 0.26, t))
                if expression == 0 { expressionTo = 0 }
            } else if expressionFrom * expressionTo < 0 {
                expression = t < 0.085
                    ? expressionFrom * (1.0 - MathEx.smooth(0, 0.085, t))
                    : expressionTo * MathEx.smooth(0.085, 0.225, t)
            } else {
                expression = MathEx.lerp(expressionFrom, expressionTo, MathEx.smooth(0, 0.14, t))
            }
        }

        func stimulate() {
            if sleep > 0.22 && sinceWake > 0.5 {
                sinceWake = 0
                wakePower = sleep
                earSpeed -= 105.0 * wakePower
            }
            forcedNap = false
            quietTime = 0
            if queued == .nap { queued = .none }
        }

        private func fire() {
            // Preserve only the interrupted pose. Never blend a prior position
            // or orientation into a new flight or a fixed desktop placement.
            let interrupted = playing != .none
            if interrupted { previousGesture = read() }
            blending = interrupted
            let cue = queued
            queued = .none
            sign = queuedSign
            quietTime = 0
            actionTime = 0
            idleBeat = 50
            forcedNap = cue == .nap
            playing = forcedNap ? .none : cue
        }

        private static func span(_ act: Cue) -> Double {
            switch act {
            case .love: return 1.36
            case .cheer: return 1.52
            case .tumble: return 0.95
            case .wave: return 0.9
            case .pop: return 0.8
            default: return 0.0
            }
        }

        // Scene advances the carrier and all five passengers together. Standalone
        // users get the same maximum integration step even on a stalled UI timer.
        func update(dt rawDt: Double, desired: Vec, pointer: Vec) {
            let dt = MathEx.clamp(rawDt, 0.0, 0.12)
            let count = Int(ceil(dt * 120.0))
            if count <= 0 { return }
            let subDt = dt / Double(count)
            for _ in 0..<count {
                advance(dt: subDt, desired: desired, pointer: pointer)
            }
        }

        func advance(dt: Double, desired: Vec, pointer: Vec) {
            target = carrier == nil ? desired : localFoot
            aim = carrier == nil ? pointer : pointer - carrier!.foot
            clock += dt
            actionTime += dt
            delay -= dt
            sinceLanding += dt
            sinceWake += dt
            quietTime += dt
            idleBeat += dt
            let dist = (target - localFoot).length / unit
            let travelling = dist > 1.6 || (carrier != nil && carrier!.phase != .ground)
            if travelling {
                quietTime = 0
                if forcedNap { stimulate() }
            }
            if playing != .none && actionTime >= Jumper.span(playing) { playing = .none }
            if clock >= blinkAt + 0.35 {
                blinkCount += 1
                doubleBlink = blinkCount % 4 == 2
                blinkAt = clock + 2.2 + 0.87 * sin(seed + Double(blinkCount) * 4.61) + 0.48 * cos(Double(blinkCount) * 1.3)
                if classic && expressionTo != 0 {
                    blinkAt = max(blinkAt, clock + expressionHold - expressionAge + 0.38)
                }
            }
            if clock >= nextIdle && phase == .ground && playing == .none && !travelling {
                idleBeat = 0
                nextIdle = clock + 4.8 + 1.64 * cos(clock + seed)
            }
            let sleepy = forcedNap || quietTime > 16.0
            sleep = MathEx.damp(sleep, sleepy ? 1.0 : 0.0, sleepy ? (forcedNap ? 4.4 : 2.9) : 11.0, dt)
            if sleep < 0.00005 { sleep = 0 }

            move(dt: dt, travelling: travelling)

            // One impact for a real contact. A local landing during a shared
            // flight cannot throw dust or compress the figure against empty air.
            let flying = airborne
            if flying {
                var power = phase == .air ? amplitude / 47.0 : 0.0
                if let c = carrier, c.phase == .air {
                    power = max(power, c.amplitude / 47.0)
                }
                if !wasFlying {
                    flightPower = 0
                    earSpeed -= 152.0 * power
                }
                flightPower = max(flightPower, MathEx.clamp(power, 0.24, 1.0))
            } else if wasFlying {
                landings += 1
                sinceLanding = 0
                lastPower = flightPower
                earSpeed += 240.0 * lastPower
            }
            wasFlying = flying
            if classic { updateExpression(dt) }
            pose(dt)
        }

        private func begin(_ delta: Vec, _ cue: Cue) {
            let dist = delta.length / unit
            let linking = sinceLanding < 0.18
            phase = .gather
            phaseTime = 0
            jumpCue = cue
            let trick = cue == .tumble || cue == .cheer || cue == .pop || cue == .wave
            prepare = trick ? (cue == .tumble ? 0.126 : 0.098) : (linking ? 0.036 : 0.068)
            // In a sequence the recoil from one contact primes the next leap.
            // Only add a small amount of extra squash when the two overlap.
            load = trick ? 0.166 : (linking ? 0.042 : 0.114)
            let flight = sqrt(MathEx.sat(dist / 660.0))
            duration = 0.149 + 0.17 * flight
            amplitude = 6.5 + 35.5 * flight
            if trick {
                amplitude = cue == .tumble ? 54.0 : cue == .cheer ? 46.0 : cue == .wave ? 30.0 : 34.0
                duration = cue == .tumble ? 0.52 : cue == .cheer ? 0.415 : 0.337
            }
            if vault {
                duration = 0.59; amplitude = 131.0; prepare = 0.114; load = 0.19
            }
            if cue == .none && dist > 2.0 { sign = delta.x < 0 ? -1 : 1 }
            slope = MathEx.clamp(delta.x / (unit * 104.0), -1.0, 1.0)
        }

        // The horizontal speed falls to zero at touchdown. Each remaining arc
        // has a finite range, including when the pointer reverses in mid-air.
        private static func progress(_ t: Double) -> Double {
            return t * t * (3.0 - 2.0 * t)
        }

        private func fly(_ dt: Double) {
            let before = MathEx.sat(phaseTime / duration)
            let t = MathEx.sat((phaseTime + dt) / duration)
            let q = Jumper.progress(before)
            let p = Jumper.progress(t)
            let remain = max(0.0, 1.0 - q)
            let intended = localFoot + (target - localFoot).limit(travel * remain)
            let steer = (1.0 - 0.75 * MathEx.smooth(0.48, 0.93, before)) * (1.0 - MathEx.smooth(0.88, 0.97, before))
            destination += (intended - destination).limit(5.4 * travel * steer * sqrt(remain) * dt / duration)
            if remain > 1e-10 {
                localFoot += (destination - localFoot) * MathEx.sat((p - q) / remain)
            }
            if jumpCue == .none && remain > 0.15 {
                let direction = (destination.x - localFoot.x) / (unit * 104.0 * remain)
                slope = MathEx.damp(slope, MathEx.clamp(direction, -1.0, 1.0), 22.0, dt)
            }
            if jumpCue == .tumble {
                roll = Double(sign) * 360.0 * MathEx.smooth(0.022, 0.974, t)
            }
        }

        // Consume fractional phase boundaries instead of dropping time at every
        // take-off and landing. Linked hops keep their timing at 24 to 144 Hz.
        private func move(dt rawDt: Double, travelling: Bool) {
            var dt = rawDt
            while dt > 1e-9 {
                let delta = target - localFoot
                if phase == .ground {
                    let fired = delay <= 1e-9 && queued != .none && (playing == .none || actionTime > Jumper.cueHold)
                        && !(queued == .nap && travelling)
                    if fired { fire() }
                    if delta.length <= 1.6 * unit && (!fired || playing == .none || playing == .love) { return }
                    begin(delta, fired ? playing : .none)
                }
                let span: Double
                if phase == .gather {
                    span = prepare
                } else if phase == .air {
                    span = duration
                } else {
                    span = delta.length > 20.0 * unit ? 0.042 : Jumper.contactTime
                }
                let step = min(dt, max(0.0, span - phaseTime))
                if phase == .air { fly(step) }
                dt -= step
                phaseTime += step
                if phaseTime + 1e-9 < span { return }
                phaseTime = 0
                if phase == .gather {
                    let speed = MathEx.lerp(740.0, 2360.0, MathEx.smooth(4.0, 380.0, delta.length / unit))
                    travel = duration * speed * unit
                    destination = localFoot + delta.limit(travel)
                    phase = .air
                    if classic && jumpCue == .cheer && playing == .cheer && queued == .none {
                        express(1.0, 0.79)
                    }
                } else if phase == .air {
                    localFoot = destination
                    roll = 0
                    phase = .land
                    if classic && jumpCue == .pop && playing == .pop && queued == .none {
                        express(-1.0, 0.43)
                    }
                } else {
                    phase = .ground
                }
            }
        }

        private func travelTilt() -> Double {
            switch phase {
            case .gather: return -5.0 * slope * MathEx.smooth(0, prepare, phaseTime)
            case .air: return slope * (10.0 - 17.0 * MathEx.smooth(0.55, 0.95, phaseTime / duration))
            case .land: return -6.0 * slope
            case .ground: return 0.0
            }
        }

        private func pose(_ dt: Double) {
            var desiredLean = travelTilt()
            if let c = carrier { desiredLean += c.travelTilt() * (0.9 + 0.1 * offset) }
            var wantTurn = 0.0
            if playing == .love { wantTurn = -11.0 * Double(sign) * MathEx.bell(0, 0.29, 1.15, actionTime) }
            if playing == .cheer { wantTurn = 13.0 * cheerSway }
            if playing == .wave || playing == .pop {
                wantTurn = 12.0 * Double(sign) * sin(actionTime * 8.5) * MathEx.bell(0, 0.29, 0.8, actionTime)
            }
            if idleBeat < 1.4 && playing == .none {
                wantTurn += 8.0 * cos(seed + clock * 0.25) * MathEx.bell(0.02, 0.4, 1.35, idleBeat)
            }
            wantTurn += wakePulse * 4.8
            turn = MathEx.damp(turn, wantTurn, 19.0, dt)
            lean = MathEx.damp(lean, desiredLean, 19.0, dt)
            let sight = (aim - localFoot) * (1.0 / unit) + Vec(0, eyeHeight + rise)
            let focus = (sight * (1.0 / 57.0)).limit(1.0)
            look += (focus - look) * (1.0 - exp(-dt * 22.0))
            turnHead(sight, dt)
            rest = MathEx.damp(rest, MathEx.smooth(5.0, 10.0, quietTime), 2.0, dt)
            let leanGoal = (lean + turn + look.x * 2.0) * (1.0 - sleep) - sleep * 10.0
            let oldAngle = angle
            angle = MathEx.damp(angle, leanGoal, 30.0, dt)
            // Underdamped attachment driven by head rotation and contact impulses.
            // Integrate velocity in degrees/second, independent of the render rate.
            earSpeed += (-205.0 * ear - 14.0 * earSpeed) * dt - 5.4 * (angle - oldAngle)
            ear = MathEx.clamp(ear + earSpeed * dt, -30.0, 30.0)
        }

        private func turnHead(_ sight: Vec, _ dt: Double) {
            // Each member uses its own eye-to-pointer vector. A cursor between
            // neighbours makes them turn toward each other, even during pursuit.
            let x = sight.x, y = sight.y
            let distance = 103.0 + (carrier == nil ? 0.0 : 4.0 * offset)
            var horizontal = 50.0 * x / sqrt(x * x + 0.18 * y * y + distance * distance)
            var vertical = 13.0 * y / sqrt(y * y + 0.055 * x * x + 74.0 * 74.0)
            horizontal *= 1.0 - sleep
            vertical = MathEx.lerp(vertical, 10.5, sleep) - 3.1 * wakePulse

            // The eye filter has only one stage. The two head filters make the
            // neck follow a little later and come to rest without overshooting.
            var response = 15.4 + (carrier == nil ? 0.0 : 1.1 * offset)
            response *= 1.0 + 0.27 * MathEx.smooth(40.0, 97.0, abs(horizontal - yaw))
            yawTarget = MathEx.damp(yawTarget, horizontal, response * 1.48, dt)
            pitchTarget = MathEx.damp(pitchTarget, MathEx.clamp(vertical, -13.0, 13.0), 20.0, dt)
            let oldYaw = yaw
            yaw = MathEx.damp(yaw, yawTarget, response, dt)
            pitch = MathEx.damp(pitch, pitchTarget, response * 0.90, dt)
            earSpeed -= 0.72 * (yaw - oldYaw)
        }

        private var cheerSway: Double {
            playing == .cheer
                ? Double(sign) * sin((actionTime - 0.28) * MathEx.tau * 2.38) * MathEx.bell(0.14, 0.45, 1.46, actionTime)
                : 0.0
        }

        private var wakePulse: Double {
            wakePower * MathEx.bell(0.022, 0.175, 0.415, sinceWake)
        }

        private func heightAt(_ shift: Double) -> Double {
            if phase != .air { return 0.0 }
            var t = phaseTime / duration
            // The apex can vary by performer. All five still leave and touch the
            // floor together so their feet never translate on the ground.
            t += shift * 4.0 * t * (1.0 - t)
            return min(maxRise, amplitude) * 4.0 * t * (1.0 - t)
        }

        var rise: Double {
            var r = heightAt(0)
            if let c = carrier {
                let shared = c.heightAt(0.047 * offset) * (0.956 + 0.044 * offset)
                r += shared * (1.0 - r / 56.0)
            }
            // Headroom follows the current foot, never a remote destination
            // that may suddenly change. This monotone curve also softens the
            // apex near a ceiling without a hard clamp or a flat-topped arc.
            let available = max(0.0, (foot.y - ceiling) / unit)
            let u = MathEx.sat((68.0 - available) / 24.0)
            let ratio = available < 44.0 ? available / 56.0 : 1.0 - u * u * (12.0 / 56.0)
            return min(maxRise, r) * ratio
        }

        private func flightShape() -> Double {
            if phase == .gather {
                let t = phaseTime / prepare
                return load * (MathEx.smooth(0, 0.72, t) - 0.42 * MathEx.smooth(0.72, 1.0, t))
            }
            if phase != .air { return 0.0 }
            let u = phaseTime / duration
            return load * 0.58 * (1.0 - MathEx.smooth(0, 0.112, u))
                - 0.092 * MathEx.bell(0.012, 0.167, 0.41, u)
                - 0.054 * MathEx.bell(0.68, 0.89, 1.0, u)
        }

        func read() -> Frame {
            let love = playing == .love ? MathEx.bell(0.03, 0.24, 1.31, actionTime) : 0.0
            let cheer = playing == .cheer ? MathEx.bell(0.08, 0.33, 1.46, actionTime) : 0.0
            let pop = playing == .pop ? MathEx.bell(0.07, 0.21, 0.72, actionTime) : 0.0
            let wave = playing == .wave ? MathEx.bell(0.07, 0.24, 0.8, actionTime) : 0.0
            var blink = MathEx.bell(-0.041, 0.021, 0.092, clock - blinkAt)
            if doubleBlink { blink += MathEx.bell(0.132, 0.178, 0.248, clock - blinkAt) }
            let slow = MathEx.bell(0.35, 0.62, 0.99, idleBeat) * rest * 0.87
            let cycle = clock * 2.77 + seed
            let puff = sin(cycle) * 0.012 + sin(cycle * 0.46) * 0.007
            let beat = sin((actionTime - 0.11) * 15.0)
            let tuck = (phase == .air && jumpCue == .tumble)
                ? MathEx.bell(0.055, 0.42, 0.91, phaseTime / duration) : 0.0
            var compress = flightShape()
            if let c = carrier {
                let shared = c.flightShape() * (0.92 + 0.08 * offset)
                compress += shared * (1.0 - min(0.85, abs(compress) * 4.0))
            }
            let contact = sinceLanding / (1.0 + 0.085 * offset)
            let impact = lastPower * MathEx.bell(0, 0.047, 0.131, contact)
            if contact < 0.31 {
                compress += 0.17 * impact + lastPower * (
                    -0.054 * MathEx.bell(0.079, 0.15, 0.232, contact)
                    + 0.018 * MathEx.bell(0.165, 0.217, 0.31, contact)
                )
            }
            let wake = wakePulse
            var gain = 1.0 + puff + 0.038 * cheer * beat - sleep * (0.217 + 0.025 * sin(clock * 1.93))
                - compress - 0.063 * love + 0.092 * wake - 0.047 * tuck
            gain = MathEx.clamp(gain, 0.637, stretchLimit)
            let r = rise
            let strideVal = MathEx.sat(r / 24.0)
            let swing = carrier == nil ? slope : carrier!.slope
            let surprise = max(
                wake * 0.84,
                max(
                    playing == .tumble ? MathEx.bell(0.09, 0.27, 0.59, actionTime) : 0.0,
                    min(strideVal, abs(swing)) * 0.38
                )
            )
            let smile = MathEx.sat(pop + wave + cheer * (0.82 + 0.18 * beat) + love * 0.73)
            let eyes = MathEx.sat(max(
                max(blink, slow),
                max(MathEx.smooth(0.27, 0.75, sleep), max(love * 1.3, wave * 0.9))
            ))
            var frame = Frame(
                foot: foot,
                time: clock,
                height: r,
                scaleX: min(stretchLimit, 1.0 / pow(gain, 0.65)),
                scaleY: gain,
                tilt: angle,
                spin: roll,
                bend: ear + sin(cycle * 1.18) * 2.45 + 3.0 * cheer * beat,
                lookX: look.x * (1.0 - sleep),
                lookY: look.y * (1.0 - sleep),
                lid: eyes,
                drowse: sleep,
                smile: smile,
                wow: surprise * (1.0 - smile),
                blush: MathEx.sat(love + cheer * 0.32 + wave * 0.5),
                beat: max(cheer * (0.75 + 0.25 * beat), max(pop, max(wave, love))),
                dust: sinceLanding / 0.302,
                dustStrength: lastPower * (1.0 - MathEx.smooth(0, 7.0, r)),
                sparks: playing == .cheer ? (actionTime - 0.32) / 1.16 : (playing == .pop ? (actionTime - 0.16) / 0.62 : 2.0),
                hearts: playing == .love ? (actionTime - 0.13) / 1.22 : 2.0,
                crown: (playing == .wave || playing == .tumble) ? (actionTime - 0.23) / 0.66 : 2.0,
                sleepPuff: (clock * 0.54 + seed).truncatingRemainder(dividingBy: 1.0),
                cheer: cheer,
                sway: cheerSway,
                landing: impact,
                wake: wake,
                tuck: tuck,
                awe: 0,
                grin: 0,
                yaw: yaw,
                pitch: pitch,
                direction: sign,
                flying: airborne
            )
            if blending && actionTime < 0.095 {
                let mix = MathEx.smooth(0, 0.095, actionTime)
                let body = MathEx.smooth(0, 0.056, actionTime)
                frame.scaleX = MathEx.lerp(previousGesture.scaleX, frame.scaleX, body)
                frame.scaleY = MathEx.lerp(previousGesture.scaleY, frame.scaleY, body)
                frame.bend = MathEx.lerp(previousGesture.bend, frame.bend, body)
                frame.lid = MathEx.lerp(previousGesture.lid, frame.lid, mix)
                frame.smile = MathEx.lerp(previousGesture.smile, frame.smile, mix)
                frame.blush = MathEx.lerp(previousGesture.blush, frame.blush, mix)
                frame.wow = MathEx.lerp(previousGesture.wow, frame.wow, mix)
                frame.cheer = MathEx.lerp(previousGesture.cheer, frame.cheer, mix)
                frame.beat = MathEx.lerp(previousGesture.beat, frame.beat, mix)
                frame.sway = MathEx.lerp(previousGesture.sway, frame.sway, mix)
            }
            let visible = (1.0 - MathEx.smooth(0.12, 0.67, frame.lid)) * (1.0 - MathEx.smooth(0.09, 0.4, sleep))
            frame.awe = max(0.0, expression) * visible
            frame.grin = max(0.0, -expression) * visible
            return frame
        }
    }
}
