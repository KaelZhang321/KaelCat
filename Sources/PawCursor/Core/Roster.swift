import CoreGraphics
import Foundation

// Artwork addresses stay stable. Expression plates 2 and 3 are never selectable roles.
struct Partner: Equatable, Hashable {
    static let cat = 0
    static let bubu = 1
    static let balls = 2
    static let pair = 3

    // Stable artwork / shelf constants matching Pocket.Shelf & Pocket.Wardrobe
    static let classic = 0
    static let starEyes = 2
    static let toothSmile = 3
    static let sproutCount = 23
    static let firstBall = 25
    static let allFive = 40
    static let figureCount = 41
    static let catCount = AnimalBook.companionCount

    var kind: Int = 0
    var id: Int = 0
    var size: Int = 1
    var spot: Int = -1 // -1 follows, 0..3 corners, 4 custom point
    var pin: CGPoint = .zero

    static func isExpression(_ id: Int) -> Bool {
        id == starEyes || id == toothSmile
    }

    static func character(_ id: Int) -> Int {
        isExpression(id) ? classic : id
    }

    static func shelfIdAt(balls: Bool, position: Int) -> Int {
        let limit = balls ? 16 : sproutCount
        let pos = max(0, min(limit - 1, position))
        return balls ? firstBall + pos : (pos < 2 ? pos : pos + 2)
    }

    static func shelfIndexOf(_ id: Int) -> Int {
        let c = character(id)
        return c >= firstBall ? c - firstBall : (c < 2 ? c : c - 2)
    }

    var isFigure: Bool { kind == Partner.bubu || kind == Partner.balls }
    var isGroup: Bool { kind == Partner.balls && id == Partner.allFive }
    var isFixed: Bool { isFigure && spot >= 0 }
    var isDuo: Bool { kind == Partner.pair }
    var artId: Int { isFigure ? id : Partner.classic }
    var coat: Int { kind == Partner.cat ? id : 6 }
    var catScale: Double {
        let s: Double = size == 0 ? 0.70 : (size == 1 ? 1.16 : 1.54)
        return kind == Partner.cat ? s * AnimalBook.scale(id) : s
    }
    var dollScale: Double { size == 0 ? 0.78 : (size == 1 ? 1.1 : 1.52) }

    static func make(_ kind: Int, _ id: Int) -> Partner {
        Partner(kind: kind, id: id, size: 1, spot: -1, pin: .zero)
    }

    /// Selectable single-partner gallery choices:
    /// companions (0..<catCount) + 23 Bubu costumes (0..24 skipping plates 2 & 3) + 16 Balls.
    static var gallery: [Partner] {
        var all: [Partner] = []
        all.reserveCapacity(catCount + 23 + 16)
        for id in AnimalBook.galleryIds {
            all.append(Partner.make(cat, id))
        }
        for i in 0..<sproutCount {
            all.append(Partner.make(bubu, shelfIdAt(balls: false, position: i)))
        }
        for i in 0..<16 {
            all.append(Partner.make(balls, shelfIdAt(balls: true, position: i)))
        }
        return all
    }

    var isValid: Bool {
        if kind < Partner.cat || kind > Partner.pair || size < 0 || size > 2 || spot < -1 || spot > 4 || (!isFigure && spot != -1) {
            return false
        }
        if !pin.x.isFinite || !pin.y.isFinite {
            return false
        }
        if abs(Int64(pin.x.rounded())) > 1_000_000 || abs(Int64(pin.y.rounded())) > 1_000_000 {
            return false
        }
        switch kind {
        case Partner.cat:
            return id >= 0 && (id < AnimalBook.first || id < AnimalBook.idCount && AnimalBook.isEnabled(id))
        case Partner.bubu:
            return id >= 0 && id < Partner.firstBall && !Partner.isExpression(id)
        case Partner.balls:
            return id >= Partner.firstBall && id <= Partner.allFive
        default:
            return id == 0
        }
    }

    static func == (a: Partner, b: Partner) -> Bool {
        if a.kind != b.kind || a.id != b.id || a.size != b.size || a.spot != b.spot {
            return false
        }
        if a.spot < 0 { return true }
        return Int(a.pin.x.rounded()) == Int(b.pin.x.rounded()) &&
            Int(a.pin.y.rounded()) == Int(b.pin.y.rounded())
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(kind)
        hasher.combine(id)
        hasher.combine(size)
        hasher.combine(spot)
        if spot >= 0 {
            hasher.combine(Int(pin.x.rounded()))
            hasher.combine(Int(pin.y.rounded()))
        }
    }

    func serialize() -> String {
        "\(kind),\(id),\(size),\(spot),\(Int(pin.x.rounded())),\(Int(pin.y.rounded()))"
    }

    static func tryRead(_ line: String) -> Partner? {
        guard let v = Roster.decode(line, count: 6) else { return nil }
        var role = Partner(kind: v[0], id: v[1], size: v[2], spot: v[3], pin: CGPoint(x: v[4], y: v[5]))
        if role.kind == Partner.bubu {
            role.id = Partner.character(role.id)
        }
        return role.isValid ? role : nil
    }
}

final class Roster {
    var slots: [Partner] = [
        Partner.make(Partner.cat, 0),
        Partner.make(Partner.bubu, 0),
        Partner.make(Partner.balls, Partner.allFive),
        Partner.make(Partner.pair, 0)
    ]
    var levels: [Int] = [2, 0, 0, 0]
    var active: Int = 0
    var previous = Partner()
    var hasPrevious: Bool = false
    var muted: Bool = false

    var current: Partner { slots[active] }

    func select(_ next: Partner) {
        // Only animal companions are selectable; ignore bubu/balls/duo requests.
        guard next.kind == Partner.cat, next.isValid else { return }
        if current == next { return }
        previous = current
        hasPrevious = true
        active = next.kind
        slots[active] = next
    }

    /// Migrates legacy PawCursor / PawPocketLive settings into the 4-slot Roster.
    func importLegacy(
        coat: Int,
        size: Int,
        volume: Int,
        figure: Int? = nil,
        liveSize: Int = 1,
        follow: Bool = true,
        corner: Int = 3,
        location: CGPoint = .zero,
        mute: Bool = true
    ) {
        slots[0] = Partner.make(Partner.cat, coat)
        slots[0].size = size
        levels[0] = volume
        guard let fig = figure else { return }
        let family = fig < Partner.firstBall ? Partner.bubu : Partner.balls
        for k in 1..<4 {
            levels[k] = mute ? 0 : 2
            if k == 3 { continue }
            slots[k].size = liveSize
            slots[k].spot = follow ? -1 : corner
            slots[k].pin = location
        }
        slots[family].id = Partner.character(fig)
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
        lines.reserveCapacity(6)
        lines.append("\(2),\(active),\(muted ? 1 : 0),\(levels[0]),\(levels[1]),\(levels[2]),\(levels[3])")
        for role in slots {
            lines.append(role.serialize())
        }
        if hasPrevious {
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
              header[0] == 2,
              header[1] >= 0, header[1] <= 3,
              header[2] >= 0, header[2] <= 1 else {
            return false
        }
        var roles: [Partner] = []
        roles.reserveCapacity(4)
        for i in 0..<4 {
            guard let role = Partner.tryRead(lines[i + 1]),
                  role.kind == i,
                  header[i + 3] >= 0, header[i + 3] <= 4 else {
                return false
            }
            roles.append(role)
        }
        var prev = Partner()
        if lines.count == 6 {
            guard let parsedPrev = Partner.tryRead(lines[5]) else { return false }
            prev = parsedPrev
        }
        slots = roles
        for i in 0..<4 {
            levels[i] = header[i + 3]
        }
        // Migrate legacy saved Bubu/Balls/Duo selections back to the animal partner slot.
        if slots[0].kind != Partner.cat || !slots[0].isValid {
            slots[0] = Partner.make(Partner.cat, 0)
        }
        active = 0
        muted = header[2] != 0
        previous = prev
        hasPrevious = (lines.count == 6) && (current != prev)
        return true
    }

    static func atomicWrite(file: URL, text: String) throws {
        let dir = file.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        guard let data = text.data(using: .utf8) else {
            throw NSError(domain: "PawCursor.Roster", code: 1, userInfo: [NSLocalizedDescriptionKey: "UTF-8 encoding failed"])
        }
        try data.write(to: file, options: .atomic)
    }

    static func atomicWrite(path: String, text: String) throws {
        try atomicWrite(file: URL(fileURLWithPath: path), text: text)
    }
}
