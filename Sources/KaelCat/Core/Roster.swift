import Foundation

struct Partner: Equatable, Hashable {
    static let cat = 0

    var kind: Int = Partner.cat
    var id: Int = 0
    var size: Int = 1
    var spot: Int = -1
    var pin: CGPoint = .zero

    var coat: Int { id }
    var catScale: Double {
        let s: Double = size == 0 ? 0.70 : (size == 1 ? 1.16 : 1.54)
        return s * AnimalBook.scale(id)
    }

    static func make(_ kind: Int, _ id: Int) -> Partner {
        Partner(kind: kind, id: id, size: 1, spot: -1, pin: .zero)
    }

    static var gallery: [Partner] {
        AnimalBook.galleryIds.map { Partner.make(Partner.cat, $0) }
    }

    var isValid: Bool {
        guard kind == Partner.cat, size >= 0, size <= 2,
              spot >= Partner.spotClassic && spot <= Partner.spotCustom,
              pin.x.isFinite, pin.y.isFinite,
              abs(Int64(pin.x.rounded())) <= 1_000_000,
              abs(Int64(pin.y.rounded())) <= 1_000_000 else { return false }
        return AnimalBook.isEnabled(id)
    }

    func serialize() -> String {
        "\(kind),\(id),\(size),\(spot),\(Int(pin.x.rounded())),\(Int(pin.y.rounded()))"
    }

    static func tryRead(_ line: String) -> Partner? {
        guard let v = Roster.decode(line, count: 6) else { return nil }
        let role = Partner(kind: v[0], id: v[1], size: v[2], spot: v[3], pin: CGPoint(x: v[4], y: v[5]))
        return role.isValid ? role : nil
    }
}

/// Stores the active animal companion and volume/mute settings.
/// Storage format stays compatible with legacy `partners.txt`; legacy non-animal
/// slots are ignored on read and written back as inert placeholder cat slots.
final class Roster {
    var slots: [Partner] = Array(repeating: Partner.make(Partner.cat, 0), count: 4)
    var levels: [Int] = [2, 0, 0, 0]
    var active: Int = 0
    var previous = Partner()
    var hasPrevious: Bool = false
    var muted: Bool = false

    var current: Partner { slots[0] }

    func select(_ next: Partner) {
        guard next.kind == Partner.cat, next.isValid else { return }
        var clean = next
        clean.spot = max(Partner.spotClassic, min(Partner.spotCustom, clean.spot))
        if clean.spot != Partner.spotCustom { clean.pin = .zero }
        if slots[0] == clean { active = 0; return }
        previous = slots[0]
        hasPrevious = true
        active = 0
        slots[0] = clean
    }

    func undo() {
        guard hasPrevious, previous.kind == Partner.cat, previous.isValid else { return }
        let old = slots[0]
        slots[0] = previous
        previous = old
        active = 0
    }

    /// Migrates legacy PawCursor / PawPocketLive settings to a single animal companion.
    func importLegacy(coat: Int, size: Int, volume: Int) {
        var p = Partner.make(Partner.cat, AnimalBook.isEnabled(coat) ? coat : 0)
        p.size = max(0, min(2, size))
        slots = Array(repeating: Partner.make(Partner.cat, 0), count: 4)
        slots[0] = p
        levels[0] = max(0, min(5, volume))
        active = 0
        previous = Partner()
        hasPrevious = false
    }

    static func decode(_ s: String, count n: Int) -> [Int]? {
        if s.isEmpty || s.count > 256 { return nil }
        let parts = s.split(separator: ",", omittingEmptySubsequences: false)
        if parts.count != n { return nil }
        var values: [Int] = []
        values.reserveCapacity(n)
        for part in parts {
            guard let v = Int(part) else { return nil }
            values.append(v)
        }
        return values
    }

    func serialize() -> String {
        var lines: [String] = []
        lines.append("2,0,\(muted ? 1 : 0),\(levels[0]),\(levels[1]),\(levels[2]),\(levels[3])")
        for role in slots { lines.append(role.serialize()) }
        if hasPrevious && previous.isValid {
            lines.append(previous.serialize())
        }
        return lines.joined(separator: "\n") + "\n"
    }

    @discardableResult
    func parse(_ text: String) -> Bool {
        if text.isEmpty || text.count > 1024 { return false }
        let normalized = text.replacingOccurrences(of: "\r", with: "")
            .trimmingCharacters(in: CharacterSet.whitespacesAndNewlines)
        let lines = normalized.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
        guard lines.count >= 5, lines.count <= 6,
              let header = Roster.decode(lines[0], count: 7),
              header[0] == 2, header[2] >= 0, header[2] <= 1 else { return false }
        guard var primary = Partner.tryRead(lines[1]), primary.kind == Partner.cat else { return false }
        var newLevels: [Int] = []
        for v in header[3...6] {
            guard v >= 0 && v <= 5 else { return false }
            newLevels.append(v)
        }
        var extraCats: [Partner] = []
        for i in 2...4 {
            guard let lv = Roster.decode(lines[i], count: 6) else { return false }
            let r = Partner(kind: lv[0], id: lv[1], size: lv[2], spot: lv[3], pin: .zero)
            let catId = (r.kind == Partner.cat && AnimalBook.isEnabled(lv[1])) ? lv[1] : 0
            extraCats.append(Partner.make(Partner.cat, catId))
        }
        var prev = Partner()
        var hasPrev = false
        if lines.count == 6, let p = Partner.tryRead(lines[5]), p.kind == Partner.cat {
            prev = p; hasPrev = true
        }
        primary.spot = max(Partner.spotClassic, min(Partner.spotCustom, primary.spot))
        if primary.spot != Partner.spotCustom { primary.pin = .zero }
        slots = [primary] + extraCats
        levels = newLevels
        muted = header[2] == 1
        active = 0
        previous = prev
        hasPrevious = hasPrev
        return true
    }

    static func atomicWrite(file: URL, text: String) throws {
        let url = file
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try text.write(to: url, atomically: true, encoding: .utf8)
    }
}
