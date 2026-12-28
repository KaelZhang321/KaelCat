import Foundation

/// Three original fox-family companions built purely with Swift parameter recipes on top of
/// KaelCat's existing MIT fox template (external id 16). No upstream .paw files, no RSA trust chain,
/// and no reuse of the permanently removed slots 59...62.
enum ExtraAnimalRecipes {
    static let ids: [Int] = [89, 90, 91]

    static var speciesByID: [Int: Creature] = {
        let base = AnimalBookData.items[0] // fox template (Red fox, id 16)

        var dune = base
        dune.label = "耳廓狐·沙丘"
        dune.english = "Fennec Dune"
        dune.ear = 32
        dune.spread = 0.35
        dune.length = 48
        dune.cheek = 3.2
        dune.coat = 0xffeab476
        dune.cream = 0xfffff7dd
        dune.ink = 0xff33232b
        dune.detail = 0xff8c5a36
        dune.inner = 0xfff2a58f
        dune.iris = 0xff4ba69b
        dune.accent = 0xff2d9b9e
        dune.edge = 0xff5f3b28
        dune.sole = 0xff4a2f26
        dune.collar = .none
        dune.wear = .none
        dune.hat = .none
        dune.defaultPrint = .natural

        var dusk = dune
        dusk.label = "耳廓狐·暮沙"
        dusk.english = "Fennec Dusk"
        dusk.length = 49
        dusk.coat = 0xffc97b4c
        dusk.cream = 0xffffeed4
        dusk.detail = 0xff703c2b
        dusk.edge = 0xff4a261f
        dusk.iris = 0xff67b3a7
        dusk.accent = 0xffc94b3f
        dusk.collar = .scarf
        dusk.wear = .scarf

        var moonveil = base
        moonveil.label = "月纱狐"
        moonveil.english = "Moonveil Fox"
        moonveil.ear = 24
        moonveil.spread = 0.30
        moonveil.length = 54
        moonveil.fluff = 12
        moonveil.coat = 0xff9d8587
        moonveil.cream = 0xfffff3e4
        moonveil.detail = 0xff53404b
        moonveil.edge = 0xff362834
        moonveil.iris = 0xff3aa798
        moonveil.accent = 0xffc2584e
        moonveil.collar = .scarf
        moonveil.wear = .scarf
        moonveil.defaultPrint = .tips

        return [89: dune, 90: dusk, 91: moonveil]
    }()

    static func scale(_ id: Int) -> Double {
        switch id {
        case 89: return 0.86
        case 90: return 0.91
        default: return 1.0
        }
    }
}
