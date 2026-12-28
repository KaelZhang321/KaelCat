import Foundation

// Exact 1:1 port of MotionChecks.cs — exercises normal desktop rules at 30, 60 and 120 Hz.
enum MotionChecks {
    struct CheckError: Error, CustomStringConvertible {
        let message: String
        var description: String { message }
    }

    private static func require(_ valid: Bool, _ hz: Int, _ message: String) throws {
        if !valid {
            throw CheckError(message: "Motion at \(hz) Hz: \(message)")
        }
    }

    private static func checkArrival(_ hz: Int, busy: Bool, redirect: Bool, wake: Bool) throws {
        let cat = Kitten()
        let settleFrames = (wake ? 17 : 3) * hz
        var ran = false
        var quiet = 0
        for i in (-settleFrames)..<(12 * hz) {
            let turn = redirect && i >= hz
            var sample = FrameInput()
            sample.time = 1.0 + Double(i + settleFrames) / Double(hz)
            sample.dt = 1.0 / Double(hz)
            sample.reset = (i == -settleFrames)
            sample.width = 3840
            sample.height = 2160
            sample.unit = 1.16
            sample.x = i < 0 ? 130 : (turn ? 260 : 3580)
            sample.y = i < 0 ? 130 : 1980
            sample.busy = busy && i >= 0
            sample.demo = ""

            let x = cat.x
            let y = cat.y
            if i == 0 {
                try require(cat.state == (wake ? "sleep" : "sit"), hz, "chase must start at rest (got \(cat.state))")
            }
            cat.step(sample)
            if i < 0 { continue }
            let stepDist = abs(cat.x - x) + abs(cat.y - y)
            if i == 0 || cat.state == "rise" || cat.state == "wake" {
                try require(stepDist < 0.01, hz, "moved before standing up")
            }
            if cat.state == "run" { ran = true }
            let resting = cat.state == "sit" || cat.state == "loading" || cat.state == "lieDown" || cat.state == "sleep"
            if resting {
                let gap = Pursuit.visible(cat.path.cursor - cat.path.center)
                try require(gap < 58.0 && !cat.path.pivoting, hz, "rested before reaching the pointer")
                try require(stepDist < 0.01, hz, "sliding at rest")
            }
            quiet = (cat.state == (busy ? "loading" : "sit")) ? (quiet + 1) : 0
            if quiet >= hz { break }
        }
        try require(ran && quiet >= hz, hz, "long chase did not finish at rest")
    }

    private static func checkGrooming(_ hz: Int) throws {
        let model = Cat(density: 2)
        for demo in ["wash", "knead", "switch"] {
            let cat = Kitten()
            var left = false
            var right = false
            var brushed = false
            for i in (-2 * hz)..<(3 * hz) {
                var command = i == 0 ? (demo == "switch" ? "wash" : demo) : ""
                if demo == "switch" && i == Int(0.82 * Double(hz)) { command = "knead" }
                var sample = FrameInput()
                sample.time = 3.0 + Double(i) / Double(hz)
                sample.dt = 1.0 / Double(hz)
                sample.reset = (i == -2 * hz)
                sample.width = 240
                sample.height = 240
                sample.unit = 1.16
                sample.x = 124
                sample.y = 158
                sample.demo = command
                cat.step(sample)
                if i < 0 { continue }
                let pose = cat.pose
                let knead = cat.state == "knead"
                try require(
                    model.pawsClear(pose, checkChest: knead) && model.pawsClear(pose.mirror(), checkChest: knead),
                    hz, "\(demo) paw overlap at frame \(i)"
                )
                if knead && pose.fl.y > 5 && pose.fr.y < 1 { left = true }
                if knead && pose.fr.y > 5 && pose.fl.y < 1 { right = true }
                if cat.state == "wash" && pose.fl.y > 48 { brushed = true }
            }
            if demo == "wash" { try require(brushed, hz, "missing cheek wipe") }
            if demo == "knead" { try require(left && right, hz, "missing alternating presses") }
        }
    }

    private static func checkStudioActions(_ hz: Int) throws {
        let model = Cat(density: 2)
        for start in [hz / 2, 2 * hz] {
            for demo in ["pounce", "meow", "pawLeft", "pawRight", "pawBoth",
                         "roll", "purr360", "spinFall", "sleep", "wake", "swats3"] {
                let cat = Kitten()
                var seen = false
                var woke = false
                var hits = 0
                let end = (demo == "sleep" ? 8 : 4) * hz
                for i in (-start)..<end {
                    var sample = FrameInput()
                    sample.time = 3.0 + Double(i) / Double(hz)
                    sample.dt = 1.0 / Double(hz)
                    sample.reset = (i == -start)
                    sample.width = 240
                    sample.height = 240
                    sample.unit = 1.16
                    sample.x = 124
                    sample.y = 158
                    sample.demo = (i == 0) ? demo : ""
                    cat.step(sample)
                    if i < 0 { continue }
                    if cat.hit != 0 { hits = 10 * hits + cat.hit }
                    if cat.state == demo { seen = true }
                    if cat.state == "wake" { woke = true }
                    let upright = cat.state != "sleep" && cat.state != "wake"
                    try require(
                        model.pawsClear(cat.pose, checkChest: upright) && model.pawsClear(cat.pose.mirror(), checkChest: upright),
                        hz, "\(demo) paw overlap at frame \(i)"
                    )
                    if demo == "swats3" && i >= 2 * hz { break }
                    if seen && cat.state != demo && (demo != "sleep" || (woke && cat.state != "wake")) { break }
                }
                try require(demo == "swats3" ? hits == 123 : seen, hz, "\(demo) did not play")
                if demo == "sleep" { try require(woke, hz, "preview skipped waking up") }
            }
        }

        for first in ["roll", "purr360", "spinFall", "wash", "knead", "sleep"] {
            let cat = Kitten()
            var hits = 0
            for i in (-hz)..<(3 * hz) {
                var sample = FrameInput()
                sample.time = 2.0 + Double(i) / Double(hz)
                sample.dt = 1.0 / Double(hz)
                sample.reset = (i == -hz)
                sample.width = 240
                sample.height = 240
                sample.unit = 1.16
                sample.x = 124
                sample.y = 158
                sample.demo = i == 0 ? first : (i == hz / 3 ? "swats3" : "")
                cat.step(sample)
                if cat.hit != 0 { hits = 10 * hits + cat.hit }
            }
            try require(hits == 123, hz, "\(first) interrupted triple swat")
        }
    }

    private static func checkStudioAudio(_ hz: Int) throws {
        let actions = ["wash", "knead", "pounce", "wake", "meow", "pawLeft",
                       "pawRight", "pawBoth", "roll", "purr360", "spinFall", "sleep", "swats3"]
        let sounds = ["rub", "purr", "drop", "chirp", "meow", "pat",
                      "tap", "both", "roll", "purr", "fall", "sleep", "pat,tap,both"]
        let effects = Effects(testing: true)
        defer { effects.dispose() }
        try effects.setVolumeValidating(15)
        for n in 0..<actions.count {
            effects.stop()
            effects.tested.removeAll()
            let cat = Kitten()
            var strokes = 0
            for i in (-2 * hz)..<(3 * hz) {
                let now = 3.0 + Double(n * 6) + Double(i) / Double(hz)
                var sample = FrameInput()
                sample.time = now
                sample.dt = 1.0 / Double(hz)
                sample.reset = (i == -2 * hz)
                sample.width = 240
                sample.height = 240
                sample.unit = 1.16
                sample.x = 124
                sample.y = 158
                sample.demo = (i == 0) ? actions[n] : ""
                cat.step(sample)
                if i < 0 { continue }
                if cat.motionCue == "rub" { strokes += 1 }
                if cat.motionCue == "drop" {
                    try require(cat.pose.offset.y < 0.1, hz, "landing sound before touchdown")
                }
                effects.step(cat.state, now, false, cat.hit, cat.voice, cat.motionCue)
            }
            let expected = Set(sounds[n].split(separator: ",").map(String.init))
            try require(effects.tested == expected, hz, "\(actions[n]) sound mismatch (got \(effects.tested), expected \(expected))")
            if actions[n] == "wash" { try require(strokes == 2, hz, "missing wash stroke") }
        }
        effects.setVolume(0)
        effects.tested.removeAll()
        effects.step("wash", 100, false, 0, false, "rub")
        try require(effects.tested.isEmpty, hz, "sound while muted")
    }

    // Ensures the kitten never parks directly underneath the pointer (which hides the
    // pointer tip and click/swat feedback under the cat's body), at 30, 60 and 120 Hz.
    private static func checkNeverUnderCursor(_ hz: Int) throws {
        let unit = 1.16
        let topZ = 66.0 / Axes.below
        // 1. Pure geometry: projection clears overlap zone, respects bounds, and is idempotent.
        for (cx, cy) in [(600.0, 400.0), (600.0, 40.0), (40.0, 400.0), (1200.0, 30.0), (900.0, 15.0)] {
            let cursor = V(cx / unit, 0, cy / (unit * Axes.below))
            for i in 0..<400 {
                let ang = Double(i) * 0.618 * Double.pi
                let rad = Double(i % 40) * 4.0
                let cand = V(cursor.x + cos(ang) * rad, 0, cursor.z + sin(ang) * rad)
                let safe = Pursuit.clearAnchor(cand, cursor: cursor, topZ: topZ, minX: 8, maxX: 2000 / unit - 8)
                let again = Pursuit.clearAnchor(safe, cursor: cursor, topZ: topZ, minX: 8, maxX: 2000 / unit - 8)
                try require(abs(safe.x - again.x) < 1e-9 && abs(safe.z - again.z) < 1e-9, hz, "clearAnchor not idempotent")
                let screenGapAbove = (cursor.z - safe.z) * Axes.below // positive when feet above cursor
                let horizGapPx = abs(safe.x - cursor.x) * unit
                let sideFallback = abs(safe.x - cursor.x) >= Pursuit.sideClearanceX - 1e-6
                let aboveSafe = screenGapAbove >= Pursuit.minAboveClearance - 1e-6
                try require(aboveSafe || sideFallback, hz, "clearAnchor returned under-cursor position")
                if aboveSafe && horizGapPx >= 0 { try require(safe.z >= topZ - 1e-6, hz, "clearAnchor breached top bound") }
            }
        }

        // 2. Live kitten: pointer sweeps down below cat, from below cat, to screen top, with clicks.
        let tracks: [[(Double, Double)]] = [
            [(640, 560), (640, 790), (640, 790)],   // cat ends up below pointer unless corrected
            [(640, 880), (640, 700), (640, 700)],   // cat approaches from below cursor
            [(640, 420), (640, 22), (640, 22)],     // cursor near top edge -> side fallback
            [(300, 760), (920, 740), (920, 740)]    // wide diagonal sweep past cursor
        ]
        for (tIdx, track) in tracks.enumerated() {
            let cat = Kitten()
            let endX = track[2].0, endY = track[2].1
            var settledMinAbovePx = Double.infinity
            var settledMinSidePx = Double.infinity
            for i in 0..<(9 * hz) {
                let t = Double(i) / Double(hz)
                var s = FrameInput()
                s.time = 1.0 + t
                s.dt = 1.0 / Double(hz)
                s.reset = (i == 0)
                s.width = 1920
                s.height = 1080
                s.unit = unit
                if t < 1.5 {
                    s.x = track[0].0; s.y = track[0].1
                } else if t < 3.0 {
                    let u = (t - 1.5) / 1.5
                    s.x = track[0].0 + (track[1].0 - track[0].0) * u
                    s.y = track[0].1 + (track[1].1 - track[0].1) * u
                } else {
                    s.x = endX; s.y = endY
                    // Fire periodic clicks once settled to make sure cat body stays clear while swatting.
                    if i % max(1, hz / 2) == 0 && t < 8.5 { s.press = 1 + (i / max(1, hz / 2)) % 3 }
                }
                cat.step(s)
                if t >= 7.0 {
                    let abovePx = s.y - cat.y // positive when cat ground feet are above cursor
                    let sidePx = abs(cat.x - s.x)
                    settledMinAbovePx = min(settledMinAbovePx, abovePx)
                    settledMinSidePx = min(settledMinSidePx, sidePx)
                }
            }
            let requiredAbovePx = (Pursuit.minAboveClearance - 2.5) * unit
            let requiredSidePx = (Pursuit.sideClearanceX - 5.0) * unit
            try require(settledMinAbovePx >= requiredAbovePx || settledMinSidePx >= requiredSidePx,
                        hz, "track \(tIdx) kitten settled over/under cursor (minAbovePx=\(settledMinAbovePx), minSidePx=\(settledMinSidePx))")
        }
        // 3. No-teleport check: after cat drifts below cursor and cursor abruptly stops (or
        // oscillates around the screen-top side-fallback threshold), per-frame speed must
        // stay within natural gait bounds instead of snapping `center` in one frame.
        for scenario in 0..<2 {
            let cat = Kitten()
            var maxSettleSpeed: Double = 0
            var maxFrameStep: Double = 0
            for i in 0..<(7 * hz) {
                let t = Double(i) / Double(hz)
                var s = FrameInput()
                s.time = 1.0 + t
                s.dt = 1.0 / Double(hz)
                s.reset = (i == 0)
                s.width = 1920
                s.height = 1080
                s.unit = unit
                if scenario == 0 {
                    // Gentle drift down past cat so cat lags underneath, then sudden full stop.
                    if t < 1.2 {
                        let u = t / 1.2
                        s.x = 700
                        s.y = 480 + 150 * (u * u * (3 - 2 * u))
                    } else {
                        s.x = 700
                        s.y = 630
                    }
                } else {
                    // Oscillate around top-edge boundary where above <-> side placement switches.
                    let boundaryScreenY = topZ * Axes.below * unit + (Pursuit.minAboveClearance / Axes.below) * Axes.below * unit
                    if t < 1.0 {
                        s.x = 700; s.y = 320
                    } else {
                        s.x = 700
                        s.y = boundaryScreenY + 8.0 * sin(t * 9.0)
                    }
                }
                let px = cat.x, py = cat.y
                cat.step(s)
                if i > 0 {
                    let dx = cat.x - px, dy = cat.y - py
                    let spd = sqrt(dx * dx + dy * dy) / s.dt
                    let windowStart: Double = scenario == 0 ? 1.2 : 1.0
                    if t >= windowStart && cat.state != "pounce" {
                        maxSettleSpeed = max(maxSettleSpeed, spd)
                        maxFrameStep = max(maxFrameStep, sqrt(dx * dx + dy * dy))
                    }
                }
            }
            try require(maxSettleSpeed < 1350.0 && maxFrameStep < (1350.0 / Double(hz)) * 1.15,
                        hz, "teleport-like jump detected in scenario \(scenario) (maxSpd=\(maxSettleSpeed) px/s, maxFrameStep=\(maxFrameStep) px)")
        }
    }

    static func verify() throws {
        for hz in [30, 60, 120] {
            try checkNeverUnderCursor(hz)
            try checkGrooming(hz)
            try checkGrooming(hz)
            try checkStudioActions(hz)
            try checkStudioAudio(hz)
            try checkArrival(hz, busy: false, redirect: false, wake: false)
            try checkArrival(hz, busy: true, redirect: false, wake: false)
            try checkArrival(hz, busy: false, redirect: true, wake: false)
            try checkArrival(hz, busy: false, redirect: false, wake: true)

            let cat = Kitten()
            for scenario in 0..<5 {
                var ran = false
                var sat = false
                var stroked = false
                var rolled = false
                var contacts = 0
                for i in 0..<(5 * hz) {
                    let t = Double(i) / Double(hz)
                    var sample = FrameInput()
                    sample.time = 1.0 + Double(scenario * 5) + t
                    sample.dt = 1.0 / Double(hz)
                    sample.reset = (i == 0)
                    sample.width = 1920
                    sample.height = 1080
                    sample.unit = 1.16
                    sample.x = 680
                    sample.y = 410
                    sample.demo = ""
                    switch scenario {
                    case 0:
                        sample.x += (250.0 * min(1.0, t)).rounded()
                    case 1:
                        sample.x += ((33.0 + 28.0 * sin(t * 8.0)) * min(1.0, 2.0 * t)).rounded()
                        sample.y -= (59.0 * min(1.0, 2.0 * t)).rounded()
                    case 2:
                        let spacing = hz / 10
                        if i % spacing == 0 && i / spacing < 17 {
                            sample.press = 1 + (i / spacing) % 3
                        }
                    case 3:
                        sample.x += (240.0 * min(t, 1.25)).rounded()
                        if i == 2 * hz { sample.scroll = 120 }
                    case 4:
                        if i % hz == 0 && i >= hz && i <= 3 * hz {
                            sample.press = i / hz
                        }
                    default: break
                    }
                    cat.step(sample)
                    if cat.state == "run" { ran = true }
                    if cat.state == "sit" { sat = true }
                    if cat.state == "pet" { stroked = true }
                    if cat.state == "roll" { rolled = true }
                    try require(
                        !(cat.x + cat.y + cat.pose.yaw).isNaN && abs(cat.x) < 2000 && abs(cat.y) < 1200,
                        hz, "invalid transform"
                    )
                    if cat.hit == 0 { continue }
                    try require(cat.hit == 1 + contacts % 3, hz, "contact order")
                    contacts += 1
                    if scenario != 4 { continue }
                    let nominal = cat.hit == 3 ? 0.208 : 0.168
                    let elapsed = (Double(i) + 1.0) / Double(hz) - Double(contacts)
                    try require(elapsed >= nominal - 0.0001 && elapsed < nominal + 1.0 / Double(hz), hz, "contact timing")
                    let p = cat.pose
                    let tip = cat.hit == 3 ? (p.fl + p.fr) * 0.5 : p.foot(cat.hit - 1)
                    let ground = p.offset + (Pursuit.right(p.yaw) * tip.x + Pursuit.forward(p.yaw) * (tip.z + 1.8)) / sqrt(p.scale)
                    let dx = cat.x + ground.x * sample.unit - sample.x
                    let dy = cat.y + ground.z * sample.unit * Axes.below - sample.y
                    try require(dx * dx + dy * dy < 1.0 && tip.y < 0.01, hz, "paw missed the pointer")
                }
                if scenario == 0 { try require(ran && sat && !stroked, hz, "chase behavior failed (ran=\(ran) sat=\(sat) stroked=\(stroked) endState=\(cat.state))") }
                if scenario == 1 { try require(stroked && !ran, hz, "pet gesture") }
                if scenario == 2 { try require(contacts == 17, hz, "dropped click in burst") }
                if scenario == 3 { try require(rolled && sat && !cat.path.pivoting, hz, "stuck after roll") }
                if scenario == 4 { try require(contacts == 3, hz, "lost single click") }
            }
        }
    }
}
