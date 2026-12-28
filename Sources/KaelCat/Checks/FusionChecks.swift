import Foundation
import CoreGraphics

/// Commercial animal-only regression checks: 85 selectable animals (excluding removed IP & unlicensed designs),
/// Roster persistence & legacy non-animal slot sanitization, portrait rendering and procedural voice synthesis.
enum FusionChecks {
    struct CheckError: Error, CustomStringConvertible {
        let message: String
        var description: String { message }
    }

    private static func check(_ ok: Bool, _ name: String) throws {
        if !ok { throw CheckError(message: "Fusion: \(name)") }
    }

    static func gallery() -> [Partner] {
        AnimalBook.galleryIds.map { Partner.make(Partner.cat, $0) }
    }

    static func verify() throws {
        let list = gallery()
        try check(list.count == 88 && AnimalBook.companionCount == 88, "animal gallery size \(list.count)")
        try check(!AnimalBook.companionGroups.contains { $0.code == "milkfrog" } && AnimalBook.companionGroups.count + 1 <= 16, "companion groups clean and fit group bar")
        try check(list.allSatisfy { $0.isValid && $0.kind == Partner.cat }, "all gallery roles are valid animals")
        try check(!Partner.make(1, 0).isValid && !Partner.make(2, 40).isValid && !Partner.make(3, 0).isValid,
                  "non-animal kinds rejected")
        // Removed unlicensed catalog IDs 59...62 must be disabled and inaccessible.
        for id in 59...62 {
            try check(!AnimalBook.isEnabled(id) && AnimalBook.get(id) == nil, "excluded species id \(id) still enabled")
            try check(!Partner.make(Partner.cat, id).isValid, "excluded role id \(id) still valid")
        }
        try check(Partner.make(0, Cat.redPanda).isValid && Partner.make(0, Cat.cameo).isValid
                  && Partner.make(0, AnimalBook.honey).isValid && Partner.make(0, AnimalBook.mist).isValid
                  && Partner.make(0, 85).isValid && Partner.make(0, 89).isValid && Partner.make(0, 91).isValid && !Partner.make(0, 92).isValid, "companion range")

        let db = Roster()
        let copy = Roster()
        var unique = Set<String>()
        // Legacy 6-line roster file containing legacy non-cat slots (kinds 1/2/3) and non-cat active header:
        let legacyRoster = [
            "2,3,0,2,1,1,2",
            "0,6,1,-1,0,0",
            "1,0,1,-1,-611,305",
            "2,40,1,-1,0,0",
            "3,0,1,-1,0,0"
        ].joined(separator: "\n") + "\n"
        try check(db.parse(legacyRoster), "legacy roster parse")
        try check(db.active == 0 && db.current.coat == 6 && db.current.kind == Partner.cat, "legacy active forced to cat")
        try check(db.slots.allSatisfy { $0.kind == Partner.cat }, "legacy extra slots sanitized to cats")
        try check(db.levels[0] == 2, "legacy volume preserved")

        db.importLegacy(coat: 59, size: 1, volume: 1) // excluded id falls back to cat 0
        try check(db.current.id == 0, "excluded importLegacy coat fallback")
        db.importLegacy(coat: 6, size: 1, volume: 1)

        for p in list {
            let ser = p.serialize()
            try check(unique.insert(ser).inserted, "unique selection \(p.id)")
            for lang in 0..<AppLocale.count {
                try check(!Words(lang).name(p).isEmpty, "missing label \(p.id) lang \(lang)")
            }
            let old = db.current
            db.select(p)
            try check(db.hasPrevious && db.previous == old && db.current == p, "undo \(p.id)")
            try check(copy.parse(db.serialize()) && copy.current == p, "storage \(p.id)")
            db.select(Partner.make(1, p.id))
            try check(db.current == p, "non-animal select ignored")
        }
        db.select(list[3])
        db.select(list[7])
        db.undo()
        try check(db.current == list[3], "undo method")

        let beforeCorrupt = copy.current
        try check(!copy.parse("2,3,0") && copy.current == beforeCorrupt, "corrupt preferences")

        // Procedural species voice synthesis & layered voice bank (no third-party WAV samples).
        for key in ["fox", "snake", "sparrow", "frog", "bee"] {
            let sample = PartnerSoundBank.synthesizeVoiceSample(source: key)
            try check(sample.count > 2000, "synthetic voice sample size \(key)")
            do {
                try Effects.validatePCM16Wav([UInt8](sample), name: key)
            } catch {
                throw CheckError(message: "synthetic voice invalid WAV header \(key): \(error)")
            }
            let pop = try Effects.loadAndScaleClip(name: "pop", level: 35)
            let bank = PartnerSoundBank.buildBank(source: key, sampleData: sample, popData: pop, volume: 35)
            try check(bank.count >= 14 && bank["@reply"] != nil, "procedural voice bank \(key)")
        }

        // Animal preview rendering non-empty for every selectable gallery ID.
        let model = Cat(density: 2)
        let image = PixelBuffer(width: 360, height: 262)
        for role in list {
            image.clear()
            let g = image.context
            g.saveGState()
            g.translateBy(x: 180, y: 188)
            model.draw(g, role.id, Moves.sit(0.8, false), 0.8)
            g.restoreGState()
            var painted = 0
            for x in stride(from: 1, to: 360, by: 4) {
                for y in stride(from: 1, to: 262, by: 4) {
                    let a = (image.pixels[y * 360 + x] >> 24) & 0xFF
                    if a >= 150 { painted += 1 }
                }
            }
            try check(painted >= 44, "empty animal preview \(role.id) (painted=\(painted))")
        }
    }
}
