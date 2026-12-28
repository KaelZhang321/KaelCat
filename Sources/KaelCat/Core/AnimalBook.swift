import Foundation

// Port of tools/animals/Registry.cs + Hamsters.cs shape defs (PawCursor 2.3, MIT).
// Data lives in AnimalBookData.swift, generated from the v2.3.0 catalog.

enum PrintType: Int {
    case natural = 0, blaze, tips, saddle, splash
    case socks = 6, freckles, domino, cap, cheeks, bib, ring, belt, dapple, brows, wingmark
}

enum HatType: Int { case none = 0, leaf, beret, knit, ribbon }
enum CollarType: Int { case none = 0, scarf, bell, bow, bandana }

enum GaitType: Int {
    case stride, bound, waddle, scurry, pear, slither, creep, leap, bee, butterfly, ladybird
}
enum EarsType: Int { case point, round, long, lop, tuft, none }
enum MaskType: Int { case cheeks, blaze, bib, plain }
enum MuzzleType: Int { case point, button, split, beak, mouse, smooth }
enum TailType: Int { case plume, curl, bob, none, nub, thread }
enum WearType: Int { case none, scarf, bell, leaf }
enum SurfaceLayout: Int {
    case plain, hold, calm, lemon, shorts, vine, corn, king, leopard, tangerine, lagoon, tree, dart, pond, honey, morpho, seven
}
enum HamSize: Int { case large, medium, small }
enum HamCoat: Int { case standard, solid, belt, splash, pearl, brows, whiteface, dapple, whiteback }

struct HamsterShape {
    let line: String
    let zh: String
    let en: String
    let size: HamSize
    let body: Double
    let width: Double
    let head: Double
    let spine: Double
    let sniff: Double
    var ratio: Double { size == .small ? 0.67 : size == .medium ? 0.84 : 1.0 }
}

// A patch lives in local face coordinates and travels with the skull.
struct Patch {
    let x: Double
    let y: Double
    let c: Double
    let s: Double
    let rx: Double
    let ry: Double
    let pigment: Int
    init(_ mx: Double, _ my: Double, _ width: Double, _ height: Double, _ tilt: Double, _ paint: Int) {
        x = mx
        y = my
        c = cos(tilt)
        s = sin(tilt)
        rx = 1.0 / width
        ry = 1.0 / height
        pigment = paint
    }
    func includes(_ u: Double, _ v: Double) -> Bool {
        let a = u - x, b = v - y
        let h = (a * c + b * s) * rx
        let k = (-a * s + b * c) * ry
        return h * h + k * k < 1
    }
}

struct Creature {
    var layout: SurfaceLayout = .plain
    var kind = "", label = "", english = "", group = "", zh = "", en = "", voice = ""
    var designs: [PrintType] = [.natural]
    var defaultPrint: PrintType = .natural
    var hat: HatType = .none
    var collar: CollarType = .none
    var ham: HamsterShape? = nil
    var stock: HamCoat = .standard
    var plush = false
    var gait: GaitType = .stride
    var ears: EarsType = .point
    var mask: MaskType = .plain
    var muzzle: MuzzleType = .point
    var tail: TailType = .plume
    var wear: WearType = .none
    var length = 0.0, fluff = 0.0, bands = 0.0, ear = 0.0, spread = 0.0
    var step = 0.0, dash = 0.0, drop = 0.0, cheek = 0.0, wag = 0.0, eye = 0.0
    var socks = 0.0, bounce = 0.0, nose = 0.0
    var coat: UInt32 = 0, cream: UInt32 = 0, ink: UInt32 = 0, detail: UInt32 = 0
    var inner: UInt32 = 0, iris: UInt32 = 0, accent: UInt32 = 0, edge: UInt32 = 0, sole: UInt32 = 0
    var marks: [Patch] = []

    func paint(_ index: Int) -> UInt32 {
        switch index {
        case 0: return coat
        case 1: return cream
        case 2: return ink
        case 3: return detail
        case 4: return inner
        case 5: return iris
        case 6: return accent
        case 7: return edge
        case 8: return sole
        default: return coat
        }
    }
}

// Animal catalog: base cats/red pandas (0..<16) plus 69 ported species bodies.
// External IDs skip 59...62 (excluded looks removed from the commercial build),
// keeping every remaining species ID stable for saved looks and portrait caches.
enum AnimalBook {
    static let honey = 14
    static let mist = 15
    static let first = mist + 1
    static let count = AnimalBookData.items.count
    /// External IDs of ported catalog species (original offsets 0..<43 and 47..<73).
    static let enabledIds: [Int] = Array(first..<59) + Array(63..<89)
    /// Selectable companion count in the gallery (16 base + 44 ported).
    /// All selectable companion ids in gallery order (base cats first, then ported species, then original fox recipes).
    static let galleryIds: [Int] = Array(0..<first) + enabledIds + ExtraAnimalRecipes.ids
    static let companionCount = galleryIds.count

    struct CompanionGroup {
        let code: String
        let zh: String
        let en: String
        let ids: [Int]
    }

    /// Species groups in gallery order (cats & red panda first, then catalog order).
    static let companionGroups: [CompanionGroup] = {
        var order: [String] = []
        var titles: [String: (String, String)] = [:]
        var map: [String: [Int]] = [:]
        for id in galleryIds {
            let code: String
            if id < first {
                code = "cat"
                titles[code] = ("猫咪与小熊猫", "Cats & Red panda")
            } else if let a = get(id) {
                code = a.group
                titles[code] = (a.zh, a.en)
            } else {
                continue
            }
            if map[code] == nil {
                order.append(code)
                map[code] = []
            }
            map[code]?.append(id)
        }
        return order.map { code in
            let t = titles[code] ?? (code, code)
            return CompanionGroup(code: code, zh: t.0, en: t.1, ids: map[code] ?? [])
        }
    }()
    /// Highest companion id + 1 (gaps exist for removed species slots 59...62).
    static let idCount = 92

    static func get(_ id: Int) -> Creature? {
        if let extra = ExtraAnimalRecipes.speciesByID[id] { return extra }
        let o = id - first
        guard o >= 0 && o < 73 && !(o >= 43 && o <= 46) else { return nil }
        let k = o < 43 ? o : o - 4
        return k >= 0 && k < count ? AnimalBookData.items[k] : nil
    }

    static func isEnabled(_ id: Int) -> Bool {
        return (id >= 0 && id < first) || enabledIds.contains(id) || ExtraAnimalRecipes.speciesByID[id] != nil
    }

    static func rig(_ id: Int) -> Int {
        return id == honey || id == mist ? Cat.redPanda : id
    }

    static func scale(_ id: Int) -> Double {
        if ExtraAnimalRecipes.speciesByID[id] != nil { return ExtraAnimalRecipes.scale(id) }
        guard let a = get(id) else { return 1 }
        if let h = a.ham { return h.ratio }
        switch a.kind {
        case "sparrow": return 0.8
        case "parrot": return 0.94
        case "crow": return 1.05
        case "chick": return 0.86
        case "weasel": return 0.93
        default: return 1
        }
    }

    static func patterns(_ id: Int) -> [PrintType] {
        if let a = get(id) { return a.designs }
        if id == honey || id == mist || (id >= 0 && id < Cat.redPanda) {
            return [.natural, .freckles, .splash, .socks, .domino]
        }
        return [.natural, .ring, .freckles, .blaze, .saddle]
    }

    /// Names for gallery ids 0..<companionCount in the five app languages.
    static func names(language: Int) -> [String] {
        var out: [String] = []
        out.reserveCapacity(companionCount)
        for id in galleryIds {
            if id < Cat.coatCount {
                // First 14 names stay in Locale.coats.
                out.append("")
            } else if id == honey {
                out.append(language <= 1 ? "小熊猫·蜜糖" : "Honey red panda")
            } else if id == mist {
                out.append(language <= 1 ? "小熊猫·银霜" : "Frost red panda")
            } else if let a = get(id) {
                out.append(language <= 1 ? a.label : a.english)
            } else {
                out.append("")
            }
        }
        return out
    }
}