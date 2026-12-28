import AppKit
import Foundation

// Headless stress tests covering (1) upstream v2.3.0 species motion + PandaMotion
// across every gallery animal and action, and (2) StudioWindow mode/page/tab
// switching via real NSEvent mouse/key sequences plus adversarial dispatches.
enum StudioAndMotionChecks {
    private struct Rng {
        var state: UInt64
        mutating func next(_ max: Int) -> Int {
            state = state &* 6364136223846793005 &+ 1442695040888963407
            return Int((state >> 32) % UInt64(Swift.max(1, max)))
        }
    }

    private static func checkFinite(_ p: Posture, _ label: String) throws {
        let vectors = [p.hips, p.chest, p.head, p.fl, p.fr, p.bl, p.br, p.look, p.offset, p.cradle]
        for v in vectors {
            if !v.x.isFinite || !v.y.isFinite || !v.z.isFinite {
                throw MotionChecks.CheckError(message: "Non-finite pose vector in \(label)")
            }
        }
        let scalars = [p.yaw, p.pitch, p.roll, p.ground, p.open, p.happy, p.mouth, p.tailRise, p.tailSide, p.cradle.z]
        for s in scalars {
            if !s.isFinite {
                throw MotionChecks.CheckError(message: "Non-finite pose scalar in \(label)")
            }
        }
    }

    private static func verifySpeciesMotion() throws {
        let actions = ["wash", "knead", "switch", "pounce", "meow", "pawLeft", "pawRight", "pawBoth",
                       "purr360", "roll", "spinFall", "swats3", "sleep", "startle", "pet", "peekBug", "earScratch"]
        let states = ["idle", "sit", "loading", "sleep", "lieDown", "wake", "wash", "earScratch",
                      "knead", "peekBug", "pet", "startle", "pounce", "roll", "purr360", "spinFall"]
        // 1. Direct target-level formula sweep across dense timestamps (catches NaN in window formulas).
        for id in AnimalBook.galleryIds {
            guard let species = AnimalBook.get(id) else { continue }
            for state in states {
                for step in 0..<110 {
                    let t = Double(step) * 0.0317
                    var p = Moves.idle(t)
                    if step % 3 == 0 { p = Moves.sit(t, false) }
                    let jump = Ease.fraction(t * 0.41)
                    if step % 5 == 0 {
                        SpeciesMotion.travel(species, &p, phase: t, gallop: jump, length: 40 + 60 * jump)
                    }
                    SpeciesMotion.expression(species, &p, state: state, t: t, jump: jump)
                    for paw in 0...3 {
                        var s = p
                        SpeciesMotion.swipe(species, &s, before: p, paw: paw, t: t.truncatingRemainder(dividingBy: 0.95))
                        try checkFinite(s, "\(species.kind)/\(state)/swipe\(paw)")
                    }
                    SpeciesMotion.reply(species, &p, t, 0.8)
                    SpeciesMotion.play(species, &p, t, 0.7)
                    SpeciesMotion.protectContacts(species, &p, state)
                    try checkFinite(p, "\(species.kind)/\(state)")
                }
            }
        }
        // 2. Full Kitten integration across every gallery resident with pounce/swat/reply/carry and rolling yaw.
        for id in AnimalBook.galleryIds {
            let cat = Kitten()
            var f = FrameInput()
            f.time = 0; f.dt = 1.0 / 60.0
            f.x = 600; f.y = 420; f.width = 1440; f.height = 900; f.unit = 1
            f.resident = id
            cat.reset(V(f.x, 0, f.y), V(f.x, 0, f.y), 0)
            for (idx, demo) in actions.enumerated() {
                for frame in 0..<64 {
                    f.time += f.dt
                    f.dt = 1.0 / 60.0
                    f.demo = frame == 0 ? demo : ""
                    f.press = (demo == "pawLeft" && frame == 3) ? 1 : ((demo == "pawRight" && frame == 5) ? 2 : 0)
                    f.volume = (demo == "meow" && frame == 2) ? 80 : 0
                    f.scroll = demo == "roll" && frame == 10 ? 120 : 0
                    if idx % 3 == 0 && frame > 40 && frame < 70 { f.x += 9 }
                    f.dt = 1.0 / 60.0
                    cat.step(f)
                    try checkFinite(cat.pose, "Kitten resident \(id) demo \(demo) frame \(frame)")
                }
            }
        }
        // 3. PandaMotion-specific static & locomotion coverage.
        for phase in stride(from: 0.0, through: 1.0, by: 0.05) {
            var p = Moves.locomotion(phase, phase, 60)
            PandaMotion.travel(&p, phase, phase)
            for action in ["sit", "idle", "rise", "purr360", "sleep"] {
                PandaMotion.atRest(&p, action, phase * 12, true)
                PandaMotion.atRest(&p, action, phase * 12, false)
            }
            PandaMotion.clearCheeks(&p, 1, phase)
            PandaMotion.clearCheeks(&p, 2, phase)
            PandaMotion.clearCheeks(&p, 3, phase)
            try checkFinite(p, "PandaMotion \(phase)")
        }
    }

    private static func mouseEvent(_ type: NSEvent.EventType, _ pt: CGPoint, _ windowNumber: Int) -> NSEvent {
        return NSEvent.mouseEvent(with: type, location: pt, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
                                  windowNumber: windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1.0)!
    }

    private static func verifyStudioCrashPaths() throws {
        let st = StudioWindow()
        var state = StudioWindow.State()
        state.artReady = true
        state.coat = 0
        st.syncState(state)
        st.beginDraft(state)
        st.dpi = 1.0
        // Wire callbacks defensively like AppController does in production.
        var chosenCount = 0
        st.onChosen = { _ in chosenCount += 1 }
        st.onRolePreviewed = { _ in }
        st.onVolumePicked = { id in
            guard (0...8).contains(id) else {
                fatalError("Studio emitted invalid volume id \(id)")
            }
        }

        func clickZone(at index: Int) {
            guard index >= 0 && index < st.zones.count else { return }
            let z = st.zones[index]
            let rect = z.rect
            let client = CGPoint(x: rect.midX * st.dpi, y: rect.midY * st.dpi)
            st.handleMouseMove(client)
            st.handleMouseDown(client, button: 0, event: mouseEvent(.leftMouseDown, client, 777))
            st.handleMouseUp(client, button: 0)
        }

        func clickTag(_ tag: String, index: Int? = nil) {
            _ = st.frame(scale: 1.0, darkMode: false)
            for (i, z) in st.zones.enumerated() where z.tag == tag && (index == nil || z.index == index!) {
                clickZone(at: i)
                return
            }
        }

        // A. Reproduce & hammer user scenario: switch family/mode -> page/tab 3 -> click next page (mouse + dispatch).
        for fam in [0, 1, 2, 3] {
            for tab in [0, 1, 2, 3] {
                for round in 0..<3 {
                    st.selectFamily(fam)
                    st.activeTab = tab
                    st.page = round % 4
                    _ = st.frame(scale: 1.0, darkMode: round % 2 == 0)
                    st.now += 0.05; st.stepPreview(0.05)
                    // Click ‹ / › buttons via real mouse down/up events.
                    clickTag("pageNext")
                    clickTag("pagePrev")
                    clickTag("page", index: 0)
                    clickTag("page", index: 1)
                    // Cycle pages forward repeatedly through real buttons.
                    for _ in 0..<8 {
                        st.dispatch("pageNext", 0)
                        st.stepPreview(0.033)
                        _ = st.frame(scale: 1.0, darkMode: false)
                    }
                    st.handleKeyDown(NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: [], timestamp: 0,
                                                      windowNumber: 777, context: nil, characters: "", charactersIgnoringModifiers: "",
                                                      isARepeat: false, keyCode: 121)!)
                    st.handleKeyDown(NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: [], timestamp: 0,
                                                      windowNumber: 777, context: nil, characters: "", charactersIgnoringModifiers: "",
                                                      isARepeat: false, keyCode: 116)!)
                }
            }
        }

        // B. Cross-family / cross-tab switching in rapid succession followed immediately by next-page clicks.
        for _ in 0..<200 {
            st.dispatch("family", 0)
            st.dispatch("pageNext", 0)
            st.dispatch("family", 1)
            st.dispatch("pageNext", 1)
            st.dispatch("family", 2)
            st.dispatch("pageNext", 2)
            st.dispatch("family", 3)
            st.dispatch("pageNext", 3)
            st.dispatch("tab", 2)
            st.dispatch("pageNext", 0)
        }

        // C. 60,000-step deterministic random click/keyboard/adversarial-dispatch fuzz with full rendering.
        var rng = Rng(state: 0x9E3779B97F4A7C15)
        let hostileTags = ["pageNext", "pagePrev", "page", "tab", "family", "groupPick", "pick", "grid",
                           "lookPart", "lookTab", "lookColor", "colorPart", "size", "spot", "cursor", "vol",
                           "lang", "petAction", "doCat", "doFigure", "cat", "figure", "action", "resetLook"]
        let keyCodes: [UInt16] = [116, 121, 123, 124, 125, 126, 48, 36, 53, 120]
        for step in 0..<60_000 {
            st.now = Double(step) * 0.017
            let mode = rng.next(100)
            if mode < 58 {
                if step % 30 == 0 || st.zones.isEmpty {
                    _ = st.frame(scale: CGFloat([1.0, 1.25, 1.5, 2.0][rng.next(4)]), darkMode: rng.next(2) == 0)
                }
                if !st.zones.isEmpty {
                    clickZone(at: rng.next(st.zones.count))
                }
            } else if mode < 80 {
                let tag = hostileTags[rng.next(hostileTags.count)]
                let idx = [-99, -2, -1, 0, 1, 2, 3, 4, 7, 15, 16, 63, 64, 99, 128, 999, Int.max / 2][rng.next(17)]
                st.dispatch(tag, idx)
            } else if mode < 92 {
                let key = keyCodes[rng.next(keyCodes.count)]
                let flags: NSEvent.ModifierFlags = rng.next(3) == 0 ? [.shift] : []
                if let ev = NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: flags, timestamp: 0,
                                             windowNumber: 777, context: nil, characters: "", charactersIgnoringModifiers: "",
                                             isARepeat: false, keyCode: key) {
                    _ = st.handleKeyDown(ev)
                }
            } else if mode < 96 {
                st.chooseId(rng.next(150) - 10)
            } else {
                st.selectFamily(rng.next(8) - 2)
            }
            st.stepPreview(Double(rng.next(5)) * 0.016)
            if step % 30 == 15 {
                _ = st.frame(scale: 1.0, darkMode: step % 60 == 15)
            }
            if st.page < 0 || st.page > 20 || (st.family == 1 && st.page > 1) || st.family < 0 || st.family > 3 || st.activeTab < 0 || st.activeTab > 3 {
                throw MotionChecks.CheckError(message: "Studio state escaped valid bounds at step \(step): family=\(st.family) tab=\(st.activeTab) page=\(st.page)")
            }
        }
        _ = chosenCount
    }

    private static func verifyAppearanceAlignment() throws {
        // Species scale must be part of Partner.catScale (upstream Partner.CatScale).
        for id in [16, 34, 50, 63, 72, 75, 80, 82, 85, 87] {
            guard let spec = AnimalBook.get(id) else {
                throw MotionChecks.CheckError(message: "Expected non-cat species at id \(id)")
            }
            let small = Partner(kind: Partner.cat, id: id, size: 0, spot: -1, pin: .zero)
            let medium = Partner.make(Partner.cat, id)
            if abs(medium.catScale - 1.16 * AnimalBook.scale(id)) > 1e-9
                || abs(small.catScale - 0.70 * AnimalBook.scale(id)) > 1e-9 {
                throw MotionChecks.CheckError(message: "catScale missing species scale for \(spec.kind)")
            }
            if id == 85 && abs(AnimalBook.scale(id) - 0.8) > 1e-9 {
                throw MotionChecks.CheckError(message: "Sparrow scale expected 0.8, got \(AnimalBook.scale(id))")
            }
        }
        // Species portraits must render non-empty square buffers via the shared helper.
        for id in [16, 63, 69, 72, 75, 80, 82, 87] {
            guard let buf = Cat.portraitBuffer(id), buf.width == buf.height, buf.width > 40 else {
                throw MotionChecks.CheckError(message: "portraitBuffer failed for id \(id)")
            }
        }
    }

    static func verify() throws {
        try verifySpeciesMotion()
        print("PASS: species motion parity sweep (all gallery animals, 16+ actions, swipes, PandaMotion)")
        fflush(stdout)
        try verifyAppearanceAlignment()
        print("PASS: animal appearance alignment (species scale in catScale + portrait buffers)")
        fflush(stdout)
        try verifyStudioCrashPaths()
        print("PASS: Studio mode/tab/page switching stress (60,000 random ops + family/page-next sequences, zero crashes)")
        fflush(stdout)
    }
}
