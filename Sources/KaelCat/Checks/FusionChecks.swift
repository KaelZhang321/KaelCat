import Foundation
import CoreGraphics

// Exact 1:1 port of FusionChecks.cs — deterministic checks for 53 gallery choices,
// preferences migration, five-ball wave, companion foley cues, and 3 duet rehearsals at 30/60/120 Hz.
enum FusionChecks {
    struct CheckError: Error, CustomStringConvertible {
        let message: String
        var description: String { message }
    }

    private static func check(_ ok: Bool, _ name: String) throws {
        if !ok { throw CheckError(message: "Fusion: \(name)") }
    }

    static func gallery() -> [Partner] {
        var all: [Partner] = []
        for id in Array(0..<AnimalBook.first) + AnimalBook.enabledIds { all.append(Partner.make(0, id)) }
        for i in 0..<23 { all.append(Partner.make(1, Pocket.Shelf.idAt(balls: false, position: i))) }
        for i in 0..<16 { all.append(Partner.make(2, Pocket.Shelf.idAt(balls: true, position: i))) }
        return all
    }

    static func verify() throws {
        let list = gallery()
        try check(list.count == Partner.catCount + 23 + 16, "gallery size")
        try check(
            Partner.make(0, Cat.redPanda).isValid && Partner.make(0, Cat.cameo).isValid && Partner.make(0, AnimalBook.honey).isValid && Partner.make(0, AnimalBook.mist).isValid && Partner.make(0, AnimalBook.enabledIds.last!).isValid && !Partner.make(0, 89).isValid,
            "companion range"
        )
        let db = Roster()
        let copy = Roster()
        var unique = Set<String>()
        let legacy = Pocket.Settings()
        try check(legacy.parse("4,2,2,4,-611,305,1,0,0,0"), "legacy read")
        db.importLegacy(
            coat: 6, size: 1, volume: 1,
            figure: legacy.figure, liveSize: legacy.size,
            follow: legacy.follow, corner: legacy.corner,
            location: legacy.location, mute: legacy.mute
        )
        try check(
            db.current.coat == 6 && db.slots[1].id == 0 && Int(db.slots[1].pin.x) == -611 && db.levels[2] == 2,
            "migration"
        )
        for p in list {
            let ser = p.serialize()
            let inserted = unique.insert(ser).inserted
            try check(p.isValid && inserted, "selection \(p.id)")
            for lang in 0..<AppLocale.count {
                try check(!Words(lang).name(p).isEmpty, "missing label")
            }
            let old = db.current
            if p.kind == Partner.cat {
                db.select(p)
                try check(db.hasPrevious && db.previous == old, "undo")
                try check(copy.parse(db.serialize()) && copy.current == p && copy.previous == old, "storage")
            } else {
                // Bubu / Balls / Duo are removed from companion choices: select must ignore them.
                db.select(p)
                try check(db.current == old, "non-animal role rejected")
            }
        }
        let beforeCorrupt = copy.current
        try check(!copy.parse("2,3,0") && copy.current == beforeCorrupt, "corrupt preferences")
        try check(
            Companions.gesture(3, 0, 1) == .love &&
            Companions.gesture(4, 0, 1) == .cheer &&
            Companions.gesture(4, 0, 5) == .wave &&
            Companions.gesture(1, 0, 1) == .pop &&
            Companions.gesture(0, -120, 1) == .tumble,
            "button mask"
        )

        do {
            let sound = Effects(testing: true)
            defer { sound.dispose() }
            try sound.setVolumeValidating(35)
            var t = 1.0
            for cue: Pocket.Cue in [.pop, .love, .cheer, .tumble, .none] {
                sound.doll(cue, now: t)
                t += 1.0
            }
            for cue in Effects.extras {
                try check(sound.tested.contains(cue), "missing clip \(cue)")
            }
            sound.tested.removeAll()
            sound.doll(.nap, now: t)
            t += 1.0
            sound.setVolume(0)
            sound.doll(.pop, now: t)
            try check(sound.tested.isEmpty, "silent modes")
        }

        let stage = Companions()
        let pointer = Pocket.Vec(159, 113)
        let image = PixelBuffer(width: 360, height: 262)
        let model = Cat(density: 2)
        for role in list {
            image.clear()
            let g = image.context
            if role.kind == 0 {
                g.saveGState()
                g.translateBy(x: 180, y: 188)
                model.draw(g, role.id, Moves.sit(0.8, false), 0.8)
                g.restoreGState()
            } else {
                stage.start(role, bounds: CGRect(x: 0, y: 0, width: 360, height: 262), dpi: 1, pointer: pointer, stage: true)
                stage.react(4, 0, pointer)
                for _ in 0..<20 {
                    stage.step(1.0 / 60.0, pointer, false)
                }
                stage.draw(g, model)
                try check(stage.actors.count == (role.isGroup ? 5 : 1), "actor count")
            }
            var painted = 0
            for x in stride(from: 1, to: 360, by: 4) {
                for y in stride(from: 1, to: 262, by: 4) {
                    let a = (image.pixels[y * 360 + x] >> 24) & 0xFF
                    if a >= 150 { painted += 1 }
                }
            }
            try check(painted >= 44, "empty preview \(role.serialize()) (painted=\(painted))")
        }

        for dpi in [1.0, 1.5, 2.0] {
            let work = CGRect(x: -1920, y: -200, width: 1920, height: 1080)
            var pin = Partner.make(2, 40)
            pin.spot = 4
            pin.pin = CGPoint(x: -905, y: 202)
            stage.start(pin, bounds: work, dpi: dpi, pointer: pointer, stage: false)
            let before = stage.actors.actor(2).foot
            stage.react(4, 0, Pocket.Vec(-600, 55))
            for i in 0..<240 {
                stage.step(1.0 / 120.0, Pocket.Vec(900 + Double(i), 200), true)
            }
            for i in 0..<5 {
                let actor = stage.actors.actor(i)
                try check(actor.landings == 1 && actor.foot.x < 0, "wave or negative screen")
            }
            try check((before - stage.actors.actor(2).foot).length < 0.01, "pinned drift")
        }

        for hz in [30, 60, 120] {
            try verifyPair(hz)
        }
    }

    private static func verifyPair(_ hz: Int) throws {
        let show = Companions()
        let pointer = Pocket.Vec(190, 150)
        show.start(Partner.make(3, 0), bounds: CGRect(x: 0, y: 0, width: 360, height: 262), dpi: 1, pointer: pointer, stage: true)
        show.demo(8, 1)
        let cat = show.duet.cat
        var reversed = false
        var turnedBack = false
        var sawWalk = false
        for i in 0..<(10 * hz) {
            let before = cat.path.center
            let oldYaw = cat.path.yaw
            show.step(1.0 / Double(hz), pointer, false)
            if show.duet.lane < 0 { reversed = true }
            if reversed && show.duet.lane > 0 { turnedBack = true }
            if cat.state == "walk" || cat.state == "run" { sawWalk = true }
            if cat.state == "sit" || cat.state == "sleep" {
                try check(
                    (cat.path.center - before).length < 0.001 && abs(oldYaw - cat.path.yaw) < 0.001,
                    "seated drift \(hz)"
                )
            }
            let leader = show.actors.actor(0)
            let clearance = abs(leader.foot.x - show.duet.catFoot.x) / show.unit
            try check(clearance > 79.0 || leader.rise > 88.0, "duet clearance \(hz) tick \(i)")
        }
        try check(sawWalk && turnedBack && cat.state == "sit", "duet rehearsal \(hz)")
    }
}
