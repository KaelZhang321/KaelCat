import Foundation

// Port of tools/animals/Looks.cs (PawCursor 2.3, MIT): per-companion look
// (print pattern, optional long coat, hat & collar, nine paint colours).
struct PetLook: Equatable {
    var printType: PrintType = .natural
    var long = false
    var hat: HatType = .none
    var collar: CollarType = .none
    private var cols: [UInt32] = [UInt32](repeating: 0, count: 9)

    subscript(i: Int) -> UInt32 {
        get { return i >= 0 && i < 9 ? cols[i] : 0 }
        set { if i >= 0 && i < 9 { cols[i] = newValue } }
    }

    func isBlush(_ id: Int) -> Bool {
        guard let a = AnimalBook.get(id) else { return false }
        return a.gait == .waddle || (a.ears == .long && a.mask == .plain)
    }

    func isLining(_ id: Int) -> Bool { return id == 0 || id == 9 }

    func colour(_ id: Int, _ k: Int) -> UInt32 {
        if self[k] != 0 { return self[k] }
        let spec = AnimalBook.get(id)
        if k == 8 {
            switch printType {
            case .belt, .brows: return 0xfffff9e8
            case .wingmark: return 0xffb21e4a
            case .cheeks: return 0xfff49996
            case .socks, .ring: return 0xffffeed9
            case .domino: return 0xff6b443d
            default:
                if let s = spec {
                    return s.gait == .waddle ? s.edge : s.detail
                }
                return Cat.baseColour(AnimalBook.rig(id), 2)
            }
        }
        if k == 6 { return hat == .leaf ? 0xff79ac56 : 0xffd85752 }
        if k == 7 {
            if let s = spec, s.wear != .leaf { return s.accent }
            return 0xff257e79
        }
        if k == 5, let s = spec, s.group == "mustelid" { return s.detail }
        if k == 5, let s = spec, s.ham != nil || s.muzzle == .smooth { return s.inner }
        if k == 2 && isLining(id) { return 0xffff918b }
        if k == 2 && isBlush(id), let s = spec { return s.inner }
        guard let s = spec else { return Cat.baseColour(AnimalBook.rig(id), k) }
        let bird = s.gait == .waddle
        switch k {
        case 0: return s.coat
        case 1: return s.cream
        case 2: return bird ? s.edge : s.detail
        case 3: return s.iris
        case 4: return bird ? s.detail : s.sole
        default: return bird ? s.coat : (s.bands > 0 ? s.detail : s.cream)
        }
    }

    static func original(_ id: Int) -> PetLook {
        var v = PetLook()
        if let a = AnimalBook.get(id) {
            v.long = a.plush
            v.hat = a.hat
            v.collar = a.collar
            v.printType = a.defaultPrint
        }
        if id == AnimalBook.honey || id == AnimalBook.mist {
            let mist = id == AnimalBook.mist
            let colors: [UInt32] = mist
                ? [0x8592a0, 0xfff7ee, 0x39384c, 0x4b9896, 0x443a4b, 0xc6d9e6]
                : [0xd87e37, 0xffedcd, 0x642f2c, 0x86442c, 0x64312c, 0xffce7c]
            for i in 0..<colors.count { v[i] = colors[i] | 0xff000000 }
        }
        return v
    }
}

enum Outfits {
    static var saved: [PetLook] = (0..<AnimalBook.companionCount).map { PetLook.original($0) }

    static func ensureSize() {
        if saved.count < AnimalBook.companionCount {
            for id in saved.count..<AnimalBook.companionCount {
                saved.append(PetLook.original(id))
            }
        }
    }

    static func printAllowed(_ id: Int, _ printType: PrintType) -> Bool {
        return AnimalBook.patterns(id).contains(printType)
    }

    // MARK: - Persistence (looks.txt in legacy Application Support/PawCursorFusion, kept for data continuity)

    static var storeURL: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Library/Application Support")
        return base.appendingPathComponent("PawCursorFusion", isDirectory: true).appendingPathComponent("looks.txt")
    }

    private static func pack(_ v: PetLook) -> String {
        var parts: [String] = ["\(v.printType.rawValue)", v.long ? "1" : "0", "\(v.hat.rawValue)", "\(v.collar.rawValue)"]
        for i in 0..<9 { parts.append(String(format: "%08x", v[i])) }
        return parts.joined(separator: " ")
    }

    private static func unpack(_ line: String) -> PetLook? {
        let t = line.trimmingCharacters(in: .whitespaces).split(separator: " ").map(String.init)
        guard t.count >= 13,
              let pr = Int(t[0]), let hat = Int(t[2]), let col = Int(t[3]) else { return nil }
        var v = PetLook()
        v.printType = PrintType(rawValue: pr) ?? .natural
        v.long = t[1] == "1"
        v.hat = HatType(rawValue: hat) ?? .none
        v.collar = CollarType(rawValue: col) ?? .none
        for i in 0..<9 { v[i] = UInt32(t[4 + i], radix: 16) ?? 0 }
        return v
    }

    static func load() {
        ensureSize()
        guard let text = try? String(contentsOf: storeURL, encoding: .utf8) else { return }
        for line in text.split(whereSeparator: { $0.isNewline }) {
            let t = line.trimmingCharacters(in: .whitespaces).split(separator: " ").map(String.init)
            guard let first = t.first, let id = Int(first), id >= 0, id < AnimalBook.companionCount else { continue }
            let rest = t.dropFirst().joined(separator: " ")
            if let v = unpack("0 " + rest) { saved[id] = v }
        }
    }

    static func save() {
        ensureSize()
        var out = ""
        for (id, v) in saved.enumerated() where id < AnimalBook.companionCount {
            out += "\(id) \(pack(v))\n"
        }
        try? FileManager.default.createDirectory(at: storeURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? out.write(to: storeURL, atomically: true, encoding: .utf8)
    }
}