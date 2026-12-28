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
            for tab in [0, 1, 2, 3, 4, 5, 6] {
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
                           "lang", "petAction", "doCat", "doFigure", "cat", "figure", "action", "resetLook",
                           "spotMode", "spotCorner", "spotPick", "textPolicy", "pointerKeepClear", "pointerDragGuard",
                           "clickMark", "autoUpdate", "lookUndo", "lookRedo", "lookRandom", "lookSave", "lookResetDraft",
                           "checkUpdate", "openUpdate"]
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
            if st.page < 0 || st.page > 20 || st.family != 0 || st.selection.kind != Partner.cat || st.activeTab < 0 || st.activeTab > 7 {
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
        for id in [16, 58, 63, 69, 72, 75, 80, 82, 87] {
            guard let buf = Cat.portraitBuffer(id), buf.width == buf.height, buf.width > 40 else {
                throw MotionChecks.CheckError(message: "portraitBuffer failed for id \(id)")
            }
        }
    }

    private static func verifyPartnerAndYarnString() throws {
        // 1. Animals-only Studio partner filtering.
        let st = StudioWindow()
        var state = StudioWindow.State()
        state.artReady = true
        st.syncState(state)
        st.beginDraft(state)
        st.dpi = 1.0
        for f in [1, 2, 3, -4, 99] {
            st.selectFamily(f)
            if st.family != 0 || st.selection.kind != Partner.cat {
                throw MotionChecks.CheckError(message: "selectFamily(\(f)) escaped animal family")
            }
        }
        st.dispatch("family", 3)
        if st.family != 0 { throw MotionChecks.CheckError(message: "dispatch family=3 left animal family") }
        let galleryFrame = st.frame(scale: 1.0, darkMode: false)
        _ = galleryFrame
        if st.zones.contains(where: { $0.tag == "family" }) {
            throw MotionChecks.CheckError(message: "Family switcher zones should be removed from gallery")
        }
        if !st.zones.contains(where: { $0.tag == "role" }) || !st.zones.contains(where: { $0.tag == "groupPick" }) {
            throw MotionChecks.CheckError(message: "Animal gallery missing role or group zones")
        }
        st.dispatch("tab", 1)
        _ = st.frame(scale: 1.0, darkMode: false)
        for tag in ["yarnString", "laserTrail", "toyReaction", "yarn"] {
            guard st.zones.contains(where: { $0.tag == tag }) else {
                throw MotionChecks.CheckError(message: "Pointer tab missing toggle zone \(tag)")
            }
        }
        let flagTags = ["yarnString", "laserTrail", "toyReaction", "yarn"]
        for i in 0..<flagTags.count {
            guard let ra = st.zones.first(where: { $0.tag == flagTags[i] })?.rect else { continue }
            for j in (i + 1)..<flagTags.count {
                if let rb = st.zones.first(where: { $0.tag == flagTags[j] })?.rect, ra.intersects(rb) {
                    throw MotionChecks.CheckError(message: "Pointer toggle overlap: \(flagTags[i]) vs \(flagTags[j])")
                }
            }
        }

        // Settings footer exposes non-overlapping MIT LICENSE & commercial EULA viewers, and bundled docs exist.
        st.dispatch("tab", 6)
        _ = st.frame(scale: 1.0, darkMode: false)
        let mitZones = st.zones.filter { $0.tag == "openLicense" }
        guard mitZones.contains(where: { $0.index == 0 }) && mitZones.contains(where: { $0.index == 1 }) else {
            throw MotionChecks.CheckError(message: "Settings footer missing MIT/EULA license buttons")
        }
        if let mitR = mitZones.first(where: { $0.index == 0 })?.rect {
            for other in st.zones where other.tag == "quit" || other.tag == "openLicense" && other.index != 0 || other.tag == "lang" {
                if mitR.intersects(other.rect) {
                    throw MotionChecks.CheckError(message: "MIT license button overlaps zone \(other.tag)")
                }
            }
        }
        if let eulaR = mitZones.first(where: { $0.index == 1 })?.rect {
            for other in st.zones where other.tag == "quit" || other.tag == "lang" {
                if eulaR.intersects(other.rect) {
                    throw MotionChecks.CheckError(message: "EULA button overlaps zone \(other.tag)")
                }
            }
        }
        for idx in 0...2 {
            guard let u = StudioWindow.licenseDocumentURL(index: idx),
                  let text = try? String(contentsOf: u, encoding: .utf8), text.count > 100 else {
                throw MotionChecks.CheckError(message: "Bundled legal document missing at index \(idx)")
            }
            if idx == 0 && !text.contains("miniongk") {
                throw MotionChecks.CheckError(message: "LICENSE missing upstream miniongk MIT attribution")
            }
            if idx == 1 && (!text.contains("MIT") || !text.contains("3 台")) {
                throw MotionChecks.CheckError(message: "EULA missing dual-track MIT / seat terms")
            }
        }
        st.dispatch("openLicense", 0)
        st.dispatch("openLicense", 1)
        st.dispatch("openLicense", 99)

        // Full English EULA & overseas legal documents bundled / discoverable for international buyers.
        if let enEulaURL = StudioWindow.licenseDocumentURL(index: 1, preferEnglish: true),
           enEulaURL.lastPathComponent == "EULA.en.txt",
           let enText = try? String(contentsOf: enEulaURL, encoding: .utf8) {
            guard enText.contains("Merchant of Record") && enText.contains("three (3) Mac computers") && enText.contains("MIT") else {
                throw MotionChecks.CheckError(message: "EULA.en.txt missing core commercial/MIT terms")
            }
        } else {
            throw MotionChecks.CheckError(message: "Full English EULA (EULA.en.txt) not bundled/found")
        }
        if let resURL = Bundle.main.resourceURL {
            for fname in ["PRIVACY_POLICY.en.txt", "REFUND_POLICY.en.txt"] {
                let p = resURL.appendingPathComponent(fname).path
                guard FileManager.default.fileExists(atPath: p) else {
                    throw MotionChecks.CheckError(message: "Bundled app missing English policy: \(fname)")
                }
            }
        }

        // Non-Chinese salary display uses $ symbol (Chinese UI keeps ¥).
        var salarySt = StudioWindow.State()
        let salaryWin = StudioWindow()
        salarySt.lang = 2
        salaryWin.syncState(salarySt)
        guard salaryWin.moneyText(12.5, decimals: 2) == "$12.50" else {
            throw MotionChecks.CheckError(message: "English salary display should use $ symbol")
        }
        salarySt.lang = 0
        salaryWin.syncState(salarySt)
        guard salaryWin.moneyText(12.5, decimals: 2) == "¥12.50" else {
            throw MotionChecks.CheckError(message: "Chinese salary display should keep ¥ symbol")
        }

        st.dispatch("tab", 0)

        // Roster ignores non-animal selections and migrates legacy active slots.
        let r = Roster()
        r.select(Partner.make(1, 0))
        r.select(Partner.make(2, 40))
        r.select(Partner.make(3, 0))
        if r.active != Partner.cat || r.current.kind != Partner.cat {
            throw MotionChecks.CheckError(message: "Roster.select accepted non-animal partner")
        }
        let legacyText = "2,2,0,2,0,0,0\n0,5,1,-1,0,0\n1,0,1,-1,0,0\n2,40,1,-1,0,0\n3,0,1,-1,0,0\n"
        if !r.parse(legacyText) || r.active != Partner.cat || r.current.kind != Partner.cat {
            throw MotionChecks.CheckError(message: "Roster.parse failed to migrate legacy non-animal active slot")
        }

        // 2. Trailing yarn string physics: gravity settle, inertial lag, bounded stretch, teleport safety.
        func assertFiniteAndBounded(_ p: YarnStringPhysics, anchorPtr: CGPoint, label: String) throws {
            let a = p.anchor(for: anchorPtr)
            for (i, pt) in p.points.enumerated() {
                guard pt.x.isFinite && pt.y.isFinite else {
                    throw MotionChecks.CheckError(message: "Yarn node \(i) non-finite during \(label)")
                }
                let reach = hypot(Double(pt.x - a.x), Double(pt.y - a.y))
                if i > 0 && reach > Double(YarnStringPhysics.segmentLength) * Double(i) * 1.13 + 2.0 {
                    throw MotionChecks.CheckError(message: "Yarn string overstretched (\(reach)) during \(label)")
                }
            }
        }

        let phys = YarnStringPhysics()
        let home = CGPoint(x: 600, y: 300)
        phys.reset(pointer: home)
        var t = 0.0
        for _ in 0..<180 {
            t += 1.0 / 60.0
            phys.step(dt: 1.0 / 60.0, pointer: home, time: t)
        }
        try assertFiniteAndBounded(phys, anchorPtr: home, label: "settle")
        // Shorter string: 1/3 shorter rest length (~92.9pt); hangs almost straight down under gravity.
        if phys.restLength < 90 || phys.restLength > 96 {
            throw MotionChecks.CheckError(message: "Yarn rest length not shortened by 1/3: \(phys.restLength)")
        }
        let homeA = phys.anchor(for: home)
        if homeA.y - home.y < 18 || homeA.x - home.x < 7 {
            throw MotionChecks.CheckError(message: "Yarn anchor must attach at cursor tail, not tip: \(homeA) vs \(home)")
        }
        if phys.ballCenter.y < homeA.y + phys.restLength * 0.96 || phys.ballCenter.y > homeA.y + phys.restLength * 1.06 || abs(phys.ballCenter.x - homeA.x) > 10 {
            throw MotionChecks.CheckError(message: "Yarn ball did not hang straight down from cursor tail under gravity: \(phys.ballCenter) anchor=\(homeA)")
        }

        // Pendulum naturalness: after a sideways flick and stop, ball must swing past equilibrium
        // (overshoot) and oscillate with gradually decaying amplitude over several seconds.
        do {
            let pend = YarnStringPhysics()
            pend.reset(pointer: home)
            var tt = 0.0
            for _ in 0..<120 {
                tt += 1.0 / 60.0
                pend.step(dt: 1.0 / 60.0, pointer: home, time: tt)
            }
            var fpos = home
            for f in 0..<18 {
                fpos.x += 10.0
                tt += 1.0 / 60.0
                pend.step(dt: 1.0 / 60.0, pointer: fpos, time: tt)
            }
            let stopAnchor = pend.anchor(for: fpos)
            var maxOvershoot: Double = 0
            var earlyPeak: Double = 0
            var latePeak: Double = 0
            for frame in 0..<480 {
                tt += 1.0 / 60.0
                pend.step(dt: 1.0 / 60.0, pointer: fpos, time: tt)
                let rx = Double(pend.ballCenter.x - stopAnchor.x)
                if rx > maxOvershoot { maxOvershoot = rx }
                if frame < 90 && rx > earlyPeak { earlyPeak = rx }
                if frame >= 180 && frame < 270 && abs(rx) > latePeak { latePeak = abs(rx) }
            }
            let finalDx = abs(Double(pend.ballCenter.x - stopAnchor.x))
            if maxOvershoot < 10 {
                throw MotionChecks.CheckError(message: "Yarn ball failed to swing past equilibrium like a pendulum (overshoot=\(maxOvershoot))")
            }
            if !(earlyPeak > latePeak * 1.5) {
                throw MotionChecks.CheckError(message: "Yarn pendulum did not decay naturally (early=\(earlyPeak), late=\(latePeak))")
            }
            if finalDx > 12 || pend.ballCenter.y < stopAnchor.y + 80 {
                throw MotionChecks.CheckError(message: "Yarn pendulum did not settle back down under gravity (dx=\(finalDx), y=\(pend.ballCenter.y))")
            }
        }

        // End-to-end yarn play: kitten must pounce at least once, land paw hits on the ball,
        // and strikes must visibly knock the yarn ball swinging.
        do {
            let k = Kitten()
            let yp = YarnStringPhysics()
            let pc = YarnPlayController()
            let baseArea = CGPoint(x: 400, y: 300)
            var ptr = CGPoint(x: 560, y: 260)
            yp.reset(pointer: ptr)
            var simTime = 0.0
            var pouncesSeen = 0
            var pawHits = 0
            var prevState = ""
            var maxSwingAfterHit: Double = 0
            var frameSinceHit = 9999
            var kickOrigin: CGPoint = .zero
            var engagedFrames = 0
            var bouts = 0
            var wasEngaged = false
            for _ in 0..<2400 {
                let dt = 1.0 / 60.0
                simTime += dt
                ptr.x = 560 + 150 * CGFloat(sin(simTime * 0.75)) + 40 * CGFloat(sin(simTime * 2.1))
                ptr.y = 230 + 40 * CGFloat(sin(simTime * 1.2))
                yp.step(dt: dt, pointer: ptr, time: simTime)
                let catGround = CGPoint(x: baseArea.x + CGFloat(k.x), y: baseArea.y + CGFloat(k.y))
                let pd = pc.step(dt: dt, catGround: catGround, ball: yp.ballCenter, catState: k.state)
                if pd.engaged {
                    engagedFrames += 1
                    if !wasEngaged { bouts += 1 }
                }
                wasEngaged = pd.engaged
                var fr = FrameInput()
                fr.time = simTime; fr.dt = dt
                let useTarget = pd.engaged ? pd.target : ptr
                fr.x = Double((useTarget.x - baseArea.x) * 2.0)
                fr.y = Double((useTarget.y - baseArea.y) * 2.0)
                fr.width = 2000; fr.height = 1200
                fr.unit = 2.0
                fr.toy = pd.toy; fr.toyReaction = true
                fr.press = pd.engaged ? pd.press : 0
                if pd.engaged && pd.triggerPounce && k.state != "pounce" {
                    k.triggerPlayPounce(pixelsX: fr.x, pixelsY: fr.y, unit: fr.unit)
                }
                k.step(fr)
                if k.state == "pounce" && prevState != "pounce" { pouncesSeen += 1 }
                prevState = k.state
                if k.hit != 0 {
                    pawHits += 1
                    frameSinceHit = 0
                    kickOrigin = yp.ballCenter
                    let cg = CGPoint(x: baseArea.x + CGFloat(k.x), y: baseArea.y + CGFloat(k.y))
                    let dxB = Double(yp.ballCenter.x - cg.x)
                    let dirX = abs(dxB) > 1 ? CGFloat(dxB / abs(dxB)) : CGFloat(1)
                    yp.applyStrike(velocityX: dirX * 540, velocityY: -410)
                } else {
                    frameSinceHit += 1
                }
                if frameSinceHit < 60 {
                    let disp = hypot(Double(yp.ballCenter.x - kickOrigin.x), Double(yp.ballCenter.y - kickOrigin.y))
                    if disp > maxSwingAfterHit { maxSwingAfterHit = disp }
                }
                try assertFiniteAndBounded(yp, anchorPtr: ptr, label: "play e2e")
            }
            if pouncesSeen < 1 {
                throw MotionChecks.CheckError(message: "Kitten never pounced at yarn ball in e2e play test")
            }
            if pawHits < 1 {
                throw MotionChecks.CheckError(message: "Kitten never batted yarn ball with paw in e2e play test (hits=\(pawHits))")
            }
            if maxSwingAfterHit < 10 {
                throw MotionChecks.CheckError(message: "Yarn ball did not swing after paw strike (maxDisp=\(maxSwingAfterHit))")
            }
            // Intermittent play: short play bout (2.8-5.8s) followed by long minute-scale rest (2-5 min); within the 40s window only the initial bout runs.
            let totalF = 2400
            if engagedFrames < 120 || engagedFrames > totalF - 240 || bouts != 1 {
                throw MotionChecks.CheckError(message: "Yarn play must be intermittent (engagedFrames=\(engagedFrames)/\(totalF), bouts=\(bouts))")
            }
            // Once in an engaged bout, pounce controller triggers at 180pt range.
            let ctrl = YarnPlayController()
            var engagedNow = false
            for _ in 0..<200 {
                let d = ctrl.step(dt: 0.1, catGround: CGPoint(x: 0, y: 0), ball: CGPoint(x: 50, y: 0), catState: "idle")
                if d.engaged { engagedNow = true; break }
            }
            if !engagedNow {
                throw MotionChecks.CheckError(message: "Play controller never entered an engaged bout within 20s")
            }
            // Burn pounce cooldown at close bat range (60pt) during the bout if needed.
            var far = ctrl.step(dt: 0.016, catGround: CGPoint(x: 0, y: 0), ball: CGPoint(x: 180, y: 0), catState: "idle")
            if !far.triggerPounce {
                for _ in 0..<80 {
                    _ = ctrl.step(dt: 0.1, catGround: CGPoint(x: 0, y: 0), ball: CGPoint(x: 45, y: 0), catState: "idle")
                    far = ctrl.step(dt: 0.016, catGround: CGPoint(x: 0, y: 0), ball: CGPoint(x: 180, y: 0), catState: "idle")
                    if far.triggerPounce { break }
                }
            }
            if !far.engaged || !far.triggerPounce || far.press != 0 || far.toy != CursorToys.yarn {
                throw MotionChecks.CheckError(message: "Engaged play controller should pounce at 180pt range")
            }
            // Close-range batting check inside one play bout: cat bats the ball repeatedly (alternating paws).
            let batCtrl = YarnPlayController()
            var closeBats = 0
            var sawBothPaws = false
            for _ in 0..<360 { // 6 seconds simulated at 60Hz
                let bd = batCtrl.step(dt: 1.0/60.0, catGround: CGPoint(x: 0, y: 0), ball: CGPoint(x: 60, y: 0), catState: "idle")
                if bd.engaged && bd.press > 0 {
                    closeBats += 1
                    if bd.press == 1 || bd.press == 2 { sawBothPaws = true }
                }
            }
            if closeBats < 3 || !sawBothPaws {
                throw MotionChecks.CheckError(message: "Expected repeated paw batting within close range (bats=\(closeBats))")
            }
            // Ball size scales with animal body scale: small -> smaller ball, large -> larger ball.
            let sphys = YarnStringPhysics()
            sphys.ballScale = CGFloat(0.70 / 1.16)
            let smallR = sphys.effectiveBallRadius
            sphys.ballScale = CGFloat(1.16 / 1.16)
            let midR = sphys.effectiveBallRadius
            sphys.ballScale = CGFloat(1.54 / 1.16)
            let bigR = sphys.effectiveBallRadius
            if !(smallR < midR && midR < bigR && smallR > 6.0 && bigR < 25.0) {
                throw MotionChecks.CheckError(message: "Yarn ball radius failed animal size scaling (\(smallR), \(midR), \(bigR))")
            }
        }

        // Cat chases yarn ball when enabled (and not typing), real cursor otherwise.
        let realP = CGPoint(x: 500, y: 400), ballP = CGPoint(x: 470, y: 495)
        if AppController.catChasePointer(realPointer: realP, yarnActive: true, yarnBall: ballP, typingActive: false) != ballP {
            throw MotionChecks.CheckError(message: "Cat did not switch target to yarn ball")
        }
        if AppController.catChasePointer(realPointer: realP, yarnActive: false, yarnBall: ballP, typingActive: false) != realP ||
           AppController.catChasePointer(realPointer: realP, yarnActive: true, yarnBall: ballP, typingActive: true) != realP {
            throw MotionChecks.CheckError(message: "Cat target override active when it should not be")
        }

        // Sweep right: ball should lag behind pointer due to inertia.
        var cursor = home
        var lagged = false
        for f in 0..<45 {
            cursor.x += 14
            t += 1.0 / 60.0
            phys.step(dt: 1.0 / 60.0, pointer: cursor, time: t)
            if f >= 6 && phys.ballCenter.x < cursor.x - 15 { lagged = true }
            try assertFiniteAndBounded(phys, anchorPtr: cursor, label: "sweep")
        }
        if !lagged {
            throw MotionChecks.CheckError(message: "Yarn ball showed no inertial lag during pointer sweep")
        }

        // Chaotic flicks + teleports + irregular dt must never blow up.
        var seed: UInt64 = 0x9e3779b97f4a7c15
        func nextRand() -> Double {
            seed = seed &* 6364136223846793005 &+ 1442695040888963407
            return Double((seed >> 11) & ((1 << 53) - 1)) / Double(1 << 53)
        }
        for f in 0..<1200 {
            let jump = (f % 55 == 0) ? 900.0 : 85.0
            cursor = CGPoint(x: cursor.x + (nextRand() - 0.5) * jump, y: cursor.y + (nextRand() - 0.5) * jump)
            cursor.x = max(20, min(1920, cursor.x))
            cursor.y = max(20, min(1080, cursor.y))
            let dt = f % 97 == 0 ? 0.0 : (f % 131 == 0 ? 0.2 : 1.0 / 60.0)
            t += max(dt, 0.001)
            phys.step(dt: dt, pointer: cursor, time: t)
            try assertFiniteAndBounded(phys, anchorPtr: cursor, label: "chaos f\(f)")
        }

        // Rendering smoke check: string + yarn ball must paint visible pixels.
        let buf = PixelBuffer(width: 420, height: 420)
        buf.clear()
        let ctx = buf.context
        ctx.saveGState()
        ctx.translateBy(x: 210 - home.x, y: 210 - home.y)
        phys.reset(pointer: home)
        for k in 0..<30 {
            phys.step(dt: 1.0 / 60.0, pointer: CGPoint(x: home.x + CGFloat(k) * 2.5, y: home.y), time: t + Double(k) / 60.0)
        }
        YarnStringRenderer.draw(ctx, physics: phys)
        ctx.restoreGState()
        var lit = 0
        for i in 0..<(buf.width * buf.height) where (buf.pixels[i] >> 24) > 120 { lit += 1 }
        if lit < 300 {
            throw MotionChecks.CheckError(message: "Yarn string rendering produced too few visible pixels (\(lit))")
        }
    }


    private static func verifyCompanionCareAndQuips() throws {
        // 1. Reminder scheduler: fires on due time, defers during typing/busy bubble, disabled resets.
        let sch = ReminderScheduler(intervalSeconds: 100, deferSeconds: 20)
        if sch.tick(now: 0, enabled: true, typing: false, paused: false, busyBubble: false) {
            throw MotionChecks.CheckError(message: "Reminder must not fire immediately on first tick before interval elapses")
        }
        var firedEarly = false
        for t in stride(from: 1.0, through: 99.0, by: 1.0) {
            if sch.tick(now: t, enabled: true, typing: false, paused: false, busyBubble: false) { firedEarly = true }
        }
        if firedEarly {
            throw MotionChecks.CheckError(message: "Reminder fired before its interval")
        }
        if sch.tick(now: 100.0, enabled: true, typing: true, paused: false, busyBubble: false) || abs(sch.nextDueAt - 120.0) > 0.001 {
            throw MotionChecks.CheckError(message: "Reminder should defer (not drop) when typing at due time")
        }
        if sch.tick(now: 110.0, enabled: true, typing: false, paused: false, busyBubble: false) {
            throw MotionChecks.CheckError(message: "Reminder fired inside its defer window")
        }
        if !sch.tick(now: 120.0, enabled: true, typing: false, paused: false, busyBubble: false) {
            throw MotionChecks.CheckError(message: "Deferred reminder did not fire once user stopped typing")
        }
        if sch.tick(now: 221.0, enabled: false, typing: false, paused: false, busyBubble: false) || sch.nextDueAt != -1 {
            throw MotionChecks.CheckError(message: "Disabled reminder scheduler should stay inactive with cleared nextDueAt")
        }
        sch.requestNow(now: 300.0)
        if !sch.tick(now: 300.0, enabled: true, typing: false, paused: false, busyBubble: false) {
            throw MotionChecks.CheckError(message: "requestNow did not trigger immediate reminder")
        }
        let savedRem = try tempURL("reminders-test.txt")
        let customRem = Quips.normalize("喝水\n远眺 20 秒\n\n喝水")
        try HealthReminders.save(customRem, to: savedRem)
        let loadedRem = HealthReminders.load(from: savedRem)
        try? FileManager.default.removeItem(at: savedRem)
        if loadedRem != ["喝水", "远眺 20 秒"] {
            throw MotionChecks.CheckError(message: "Reminder file round-trip failed: \(loadedRem)")
        }

        // 2. Companion tab exists (index 3), renders Reminder zones, and dispatches callbacks.
        let st = StudioWindow()
        var state = StudioWindow.State()
        state.artReady = true
        state.reminderEnabled = true
        state.reminderPreview = "自定义提醒测试句"
        st.syncState(state)
        st.beginDraft(state)
        st.dispatch("tab", 3)
        _ = st.frame(scale: 1.0, darkMode: false)
        let tags = Set(st.zones.map { $0.tag })
        for required in ["quips", "editQuips", "reminderEnabled", "editReminder", "reminderInterval", "remindNow"] {
            if !tags.contains(required) {
                throw MotionChecks.CheckError(message: "Companion tab missing zone \(required)")
            }
        }
        var toggledRem = false
        var pickedRemInterval = -1
        var editRemHit = false
        var nowRemHit = false
        st.onReminderToggled = { toggledRem = true }
        st.onReminderIntervalPicked = { pickedRemInterval = $0 }
        st.onEditRemindersRequested = { editRemHit = true }
        st.onRemindNowRequested = { nowRemHit = true }
        st.dispatch("reminderEnabled", 0)
        st.dispatch("reminderInterval", 2)
        st.dispatch("editReminder", 0)
        st.dispatch("remindNow", 0)
        if !toggledRem || pickedRemInterval != 2 || !editRemHit || !nowRemHit {
            throw MotionChecks.CheckError(message: "Reminder Studio callbacks failed")
        }
        // Quip phrase packs & cooldown policy.
        if Quips.lines(forPreset: 0, custom: ["x"]).count != 100 || Quips.gentleLines.count < 30 || Quips.englishLines.count < 30 {
            throw MotionChecks.CheckError(message: "Quip preset sizes wrong")
        }
        for pack in [Quips.defaultLines, Quips.gentleLines, Quips.englishLines] {
            if pack.contains(where: { $0.trimmingCharacters(in: .whitespaces).isEmpty || $0.count > Quips.maxLineLength }) {
                throw MotionChecks.CheckError(message: "Quip pack has empty or over-length line")
            }
        }
        let customQ = ["第一条", "第二条"]
        if Quips.lines(forPreset: 3, custom: customQ) != customQ || Quips.lines(forPreset: 3, custom: []).isEmpty {
            throw MotionChecks.CheckError(message: "Custom quip pack fallback wrong")
        }
        for cd in Quips.cooldownSeconds {
            if Quips.cooldownAllowed(now: 100 + cd - 0.5, lastShownAt: 100, cooldown: cd) ||
               !Quips.cooldownAllowed(now: 100 + cd, lastShownAt: 100, cooldown: cd) ||
               Quips.cooldownAllowed(now: .nan, lastShownAt: 100, cooldown: cd) {
                throw MotionChecks.CheckError(message: "Quip cooldown boundary failed for \(cd)")
            }
        }
        st.syncState(state)
        st.dispatch("tab", 3)
        _ = st.frame(scale: 1.0, darkMode: false)
        for tag in ["quipPreset", "quipTrigger", "quipCooldown"] {
            if !st.zones.contains(where: { $0.tag == tag }) {
                throw MotionChecks.CheckError(message: "Companion tab missing \(tag) zones")
            }
        }
        var pickedPreset = -1, pickedTrig = -1, pickedCd = -1
        st.onQuipPresetPicked = { pickedPreset = $0 }
        st.onQuipTriggerPicked = { pickedTrig = $0 }
        st.onQuipCooldownPicked = { pickedCd = $0 }
        st.dispatch("quipPreset", 1)
        st.dispatch("quipTrigger", 2)
        st.dispatch("quipCooldown", 3)
        if pickedPreset != 1 || pickedTrig != 2 || pickedCd != 3 {
            throw MotionChecks.CheckError(message: "Quip preset/trigger/cooldown callbacks failed")
        }
        st.dispatch("tab", 6)
        _ = st.frame(scale: 1.0, darkMode: false)
        if st.zones.contains(where: { $0.tag == "editQuips" || $0.tag == "quips" }) {
            throw MotionChecks.CheckError(message: "Legacy quip controls should live only on Companion tab")
        }

        // Yarn pace presets: play & rest durations fall in preset-specific ranges.
        do {
            for (p, expPlay, expRest) in [(0, (2.0, 4.0), (300.0, 600.0)), (1, (2.8, 5.8), (120.0, 300.0)), (2, (4.0, 7.0), (30.0, 90.0))] {
                let pc = YarnPlayController()
                pc.pace = p
                var t = 0.0
                var dt = 0.05
                // advance to first play bout
                var playStart = -1.0
                var playEnd = -1.0
                var nextPlayStart = -1.0
                while t < 720 {
                    _ = pc.step(dt: dt, catGround: .zero, ball: CGPoint(x: 200, y: 0), catState: "idle")
                    t += dt
                    if pc.engaged {
                        if playStart < 0 { playStart = t }
                        else if playEnd > 0 { nextPlayStart = t; break }
                    } else if playStart >= 0 && playEnd < 0 {
                        playEnd = t
                    }
                }
                guard playStart >= 0, nextPlayStart > 0 else {
                    throw MotionChecks.CheckError(message: "Pace preset \(p) never entered a full play+rest+play cycle")
                }
                let playDur = playEnd - playStart
                let restDur = nextPlayStart - playEnd
                let ep = expPlay as (Double, Double), er = expRest as (Double, Double)
                if playDur < ep.0 - 0.2 || playDur > ep.1 + 0.2 || restDur < er.0 - 0.5 || restDur > er.1 + 0.5 {
                    throw MotionChecks.CheckError(message: "Pace \(p) out of range: play=\(playDur), rest=\(restDur)")
                }
            }
            let pc = YarnPlayController()
            pc.pace = 3
            pc.customRestMinutes = 5.0 // 300s target ±15% => [255, 345]
            var t = 0.0, playEnd = -1.0, restEnd = -1.0, prevEngaged = false
            while t < 600 {
                _ = pc.step(dt: 0.05, catGround: .zero, ball: CGPoint(x: 200, y: 0), catState: "idle")
                t += 0.05
                if prevEngaged && !pc.engaged { playEnd = t }
                else if playEnd > 0 && pc.engaged { restEnd = t; break }
                prevEngaged = pc.engaged
            }
            let customRest = restEnd - playEnd
            if playEnd < 0 || restEnd < 0 || customRest < 254 || customRest > 346 {
                throw MotionChecks.CheckError(message: "Custom pace rest minutes out of range: \(customRest)")
            }
        }
        // Pointer tab pace controls exist and dispatch.
        st.syncState(state)
        st.dispatch("tab", 1)
        _ = st.frame(scale: 1.0, darkMode: false)
        for tag in ["yarnPace", "yarnRest"] {
            if !st.zones.contains(where: { $0.tag == tag }) {
                throw MotionChecks.CheckError(message: "Pointer tab missing \(tag) control")
            }
        }
        var pickedPace = -1, pickedRest = -1
        st.onYarnPacePicked = { pickedPace = $0 }
        st.onYarnRestPicked = { pickedRest = $0 }
        st.dispatch("yarnPace", 2)
        st.dispatch("yarnRest", 3)
        if pickedPace != 2 || pickedRest != 3 {
            throw MotionChecks.CheckError(message: "Yarn pace callback dispatch failed")
        }

        // MoodModel: petting and play lift hidden mood; neglect lowers it into lonely nap state within bounds.
        let m = MoodModel()
        let startVal = m.value
        for _ in 0..<40 { m.recordPet(dt: 0.2) }
        if !(m.value > startVal + 20 && m.value >= 80 && m.value <= 100 && m.isHigh) {
            throw MotionChecks.CheckError(message: "MoodModel petting failed to lift mood (value=\(m.value))")
        }
        // Simulate 90 minutes of neglect at 1s ticks (within clamped max 5s per tick).
        for _ in 0..<5400 { m.tick(dt: 1.0, enabled: true) }
        if !(m.value < 32 && m.isLonely && m.value >= 0 && m.sinceAttention > 5000) {
            throw MotionChecks.CheckError(message: "MoodModel neglect did not produce lonely low mood (value=\(m.value), since=\(m.sinceAttention))")
        }
        m.recordPlay(bonus: 40)
        if m.value <= 50 || m.isLonely || m.sinceAttention != 0 {
            throw MotionChecks.CheckError(message: "MoodModel play recovery failed (value=\(m.value))")
        }
        m.tick(dt: .nan, enabled: true)
        if !m.value.isFinite {
            throw MotionChecks.CheckError(message: "MoodModel non-finite dt guard failed")
        }
        // Studio mood toggle & label render
        st.syncState(state)
        st.dispatch("tab", 3)
        _ = st.frame(scale: 1.0, darkMode: false)
        var moodToggled = false
        st.onMoodToggled = { moodToggled = true }
        if !st.zones.contains(where: { $0.tag == "moodEnabled" }) {
            throw MotionChecks.CheckError(message: "Companion tab missing moodEnabled toggle zone")
        }
        st.dispatch("moodEnabled", 0)
        if !moodToggled {
            throw MotionChecks.CheckError(message: "Mood toggle callback failed")
        }

        // Permission classification policy boundaries.
        if KeyPermissionPolicy.issue(inputMonitoringGranted: false, hidGranted: false, keyMonitorReady: false) != 1 ||
           KeyPermissionPolicy.issue(inputMonitoringGranted: true, hidGranted: false, keyMonitorReady: false) != 2 ||
           KeyPermissionPolicy.issue(inputMonitoringGranted: false, hidGranted: true, keyMonitorReady: false) != 2 ||
           KeyPermissionPolicy.issue(inputMonitoringGranted: true, hidGranted: true, keyMonitorReady: true) != 0 ||
           KeyPermissionPolicy.issue(inputMonitoringGranted: true, hidGranted: true, keyMonitorReady: false) != 2 {
            throw MotionChecks.CheckError(message: "KeyPermissionPolicy classification wrong")
        }

        // Permission banner renders when issue flagged and keyPermFix dispatches.
        state.keyPermIssue = 2
        st.syncState(state)
        _ = st.frame(scale: 1.0, darkMode: false)
        var permHit = false
        st.onOpenInputMonitoringRequested = { permHit = true }
        if !st.zones.contains(where: { $0.tag == "keyPermFix" }) {
            throw MotionChecks.CheckError(message: "Permission banner button zone missing")
        }
        st.dispatch("keyPermFix", 0)
        if !permHit {
            throw MotionChecks.CheckError(message: "Permission banner callback failed")
        }
    }

    private static func tempURL(_ name: String) -> URL {
        FileManager.default.temporaryDirectory.appendingPathComponent(name)
    }

    static func verify() throws {
        try verifyPlayfulInteractions()
        try verifySalaryAndSpeech()
        try verifyVocab()
        try verifyKaelCatBrandAndSettings()
        try verifySpeciesMotion()
        print("PASS: species motion parity sweep (all gallery animals, 16+ actions, swipes, PandaMotion)")
        fflush(stdout)
        try verifyAppearanceAlignment()
        print("PASS: animal appearance alignment (species scale in catScale + portrait buffers)")
        fflush(stdout)
        try verifyPartnerAndYarnString()
        try verifyCompanionCareAndQuips()
        print("PASS: health reminder scheduler + light mood model (pet/lonely/recover/bounds) + companion tab zones")
        fflush(stdout)
        // Studio stage must render the trailing yarn string in stage-local space even after
        // paintActors mutates/restores its CTM (regression guard for paintActors transform leak).
        do {
            let stageWin = StudioWindow()
            var stState = StudioWindow.State()
            stState.artReady = true
            stState.yarnString = true
            stageWin.syncState(stState)
            stageWin.beginDraft(stState)
            stageWin.dpi = 1.0
            stageWin.inside = true
            for i in 0..<25 {
                stageWin.stagePointer = CGPoint(x: 95 + CGFloat(i) * 3, y: 80 + CGFloat(i))
                stageWin.stepPreview(1.0 / 60.0)
            }
            let fb = stageWin.frame(scale: 1.0, darkMode: false)
            var pinkPx = 0
            for py in Int(stageWin.stage.minY)..<Int(stageWin.stage.maxY) {
                for px in Int(stageWin.stage.minX)..<Int(stageWin.stage.maxX) {
                    let v = fb.pixels[py * fb.width + px]
                    let r = Int((v >> 16) & 0xff), g = Int((v >> 8) & 0xff), b = Int(v & 0xff)
                    if r > 215 && g >= 125 && g <= 195 && b >= 150 && b <= 210 && (r - g) >= 45 {
                        pinkPx += 1
                    }
                }
            }
            if pinkPx < 80 {
                print("TEST FAILED: Studio stage yarn string drew too few pink pixels (\(pinkPx))")
                exit(1)
            }
        }
        print("PASS: animals-only partner filter + trailing yarn string physics and rendering")
        fflush(stdout)
        // Studio preview flicker guards: pure draw (no clock/pose mutation inside draw),
        // deduplicated telemetry invalidation, and partial-vs-full stage pixel equivalence.
        do {
            let pw = StudioWindow()
            var pst = StudioWindow.State()
            pst.artReady = true
            pw.beginDraft(pst)
            pw.dpi = 1.0
            pw.resetStage()
            let nowBefore = pw.now
            let poseBefore = pw.previewKitten.pose.head
            for darkMode in [false, true] {
                pw.dark = darkMode
                let full = pw.frame(scale: 1.0, darkMode: darkMode)
                let dirty = CGRect(x: 24, y: floor(pw.stage.minY), width: 362, height: ceil(pw.stage.height + 1))
                let part = PixelBuffer(width: full.width, height: full.height)
                memcpy(part.pixels, full.pixels, full.width * full.height * 4)
                pw.handleDraw(part.context, dirtyRect: dirty)
                for py in Int(pw.stage.minY)..<Int(pw.stage.maxY) {
                    for px in Int(pw.stage.minX)..<Int(pw.stage.maxX) {
                        let a = full.pixels[py * full.width + px], b = part.pixels[py * part.width + px]
                        let dr = abs(Int((a >> 16) & 0xff) - Int((b >> 16) & 0xff))
                        let dg = abs(Int((a >> 8) & 0xff) - Int((b >> 8) & 0xff))
                        let db = abs(Int(a & 0xff) - Int(b & 0xff))
                        if max(dr, max(dg, db)) > 8 {
                            throw MotionChecks.CheckError(message: "Studio stage partial/full mismatch (dark=\(darkMode)) at \(px),\(py)")
                        }
                    }
                }
            }
            if pw.now != nowBefore || (pw.previewKitten.pose.head - poseBefore).length > 0.0001 {
                throw MotionChecks.CheckError(message: "Studio draw mutated preview simulation state")
            }
            let curMood = pst.moodLabel, curKey = pst.keyPermIssue
            pw.openNear(
                cursorScreenTopLeft: CGPoint(x: 240, y: 240),
                workAreaTopLeft: CGRect(x: 0, y: 0, width: 1200, height: 800),
                state: pst
            )
            pw.hidePanel()
            pw.updateLiveTelemetry(moodLabel: "baseline", keyPermIssue: 0)
            let redrawCount = pw.fullRedrawRequestCount
            pw.updateLiveTelemetry(moodLabel: "baseline", keyPermIssue: 0)
            if pw.fullRedrawRequestCount != redrawCount {
                throw MotionChecks.CheckError(message: "Unchanged Studio telemetry triggered full redraw")
            }
            pw.updateLiveTelemetry(moodLabel: "baseline2", keyPermIssue: 0)
            if pw.fullRedrawRequestCount != redrawCount + 1 {
                throw MotionChecks.CheckError(message: "Changed Studio telemetry did not request redraw")
            }
            pw.dispose()
        }
        print("PASS: Studio preview draw purity, telemetry dedup and partial/full pixel parity (light/dark)")
        fflush(stdout)
        try verifyStudioCrashPaths()
        print("PASS: Studio mode/tab/page switching stress (60,000 random ops + family/page-next sequences, zero crashes)")
        fflush(stdout)
    }

    private static func verifyPlayfulInteractions() throws {
        // 1. Mouse circle spin followed by stop emits once, then latches.
        do {
            var tracker = MouseGestureTracker()
            var fired = 0
            var t = 0.0
            let dt = 1.0 / 60.0
            // settle
            for _ in 0..<30 { t += dt; _ = tracker.step(now: t, point: CGPoint(x: 300, y: 300)) }
            // 2.6 turns over 1.2s radius 60pt
            let totalAngle = 2.0 * Double.pi * 2.6
            for i in 0...72 {
                t += 1.2 / 72.0
                let a = Double(i) / 72.0 * totalAngle
                let pt = CGPoint(x: 300 + 60 * cos(a), y: 300 + 60 * sin(a))
                if case .circleSpinStop = tracker.step(now: t, point: pt) { fired += 1 }
            }
            // stop and hold 0.8s
            for _ in 0..<48 {
                t += dt
                if case .circleSpinStop = tracker.step(now: t, point: CGPoint(x: 300, y: 360)) { fired += 1 }
            }
            if fired != 1 {
                throw MotionChecks.CheckError(message: "Circle spin + stop should emit exactly once, got \(fired)")
            }
        }
        // 2. Straight line or scribble should NOT trigger circle faint.
        do {
            var straight = MouseGestureTracker()
            var t = 0.0, evCount = 0
            for i in 0..<120 {
                t += 1.0 / 60.0
                let x = i < 60 ? 100.0 + Double(i) * 4.0 : 340.0
                if case .circleSpinStop? = straight.step(now: t, point: CGPoint(x: x, y: 300)) { evCount += 1 }
            }
            if evCount != 0 { throw MotionChecks.CheckError(message: "Straight motion falsely triggered circleSpinStop") }
        }
        // 3. Rapid horizontal shake emits mouseShake.
        do {
            var sh = MouseGestureTracker()
            var t = 0.0, shakes = 0
            for i in 0..<60 {
                t += 1.0 / 60.0
                let x = 400.0 + (i % 4 < 2 ? -60.0 : 60.0)
                if case .mouseShake? = sh.step(now: t, point: CGPoint(x: x, y: 300)) { shakes += 1 }
            }
            if shakes < 1 { throw MotionChecks.CheckError(message: "Rapid shake failed to trigger mouseShake") }
        }
        // 4. New poses finite & expressive.
        for fn: (Double) -> Posture in [Moves.dizzyFaint, Moves.humph, Moves.taunt] {
            for u in stride(from: 0.0, through: 1.0, by: 0.05) {
                let p = fn(Double(u))
                let vals = [p.head.x, p.head.y, p.chest.y, p.roll, p.look.x, p.look.z, p.dizzy, p.stars]
                if vals.contains(where: { !$0.isFinite }) {
                    throw MotionChecks.CheckError(message: "New pose produced non-finite Posture fields")
                }
            }
        }
        let flatP = Moves.dizzyFaint(0.55)
        if flatP.stars < 0.6 || flatP.dizzy < 0.4 {
            throw MotionChecks.CheckError(message: "dizzyFaint flat phase missing stars/dizzy expression")
        }
        let hP = Moves.humph(0.4)
        if abs(hP.look.x) < 0.3 {
            throw MotionChecks.CheckError(message: "humph pose missing head turn away")
        }
        // 5. Kitten runs dizzyFaint via demo input and recovers cleanly.
        do {
            let cat = Kitten()
            var t = 10.0
            for i in 0..<420 {
                t += 1.0 / 60.0
                var sample = FrameInput()
                sample.time = t
                sample.dt = 1.0 / 60.0
                sample.width = 1920
                sample.height = 1080
                sample.unit = 1.16
                sample.x = 600
                sample.y = 800
                sample.demo = (i == 30) ? "dizzyFaint" : ""
                cat.step(sample)
            }
            if cat.state == "dizzyFaint" {
                throw MotionChecks.CheckError(message: "Kitten stayed stuck in dizzyFaint after duration")
            }
        }
        // 6. Studio action tab has tsundere toggle & preview buttons without overlap.
        let st = StudioWindow()
        var s2 = StudioWindow.State()
        st.syncState(s2)
        st.dispatch("tab", 2)
        _ = st.frame(scale: 1.0, darkMode: false)
        for tag in ["tsundere", "previewDizzy", "previewHumph"] {
            if !st.zones.contains(where: { $0.tag == tag }) {
                throw MotionChecks.CheckError(message: "Actions tab missing \(tag) zone")
            }
        }
        var gotDesktop = ""
        st.onDesktopDemoRequested = { gotDesktop = $0 }
        st.dispatch("previewDizzy", 0)
        if gotDesktop != "dizzyFaint" {
            throw MotionChecks.CheckError(message: "previewDizzy did not request desktop dizzyFaint demo")
        }
    }

    private static func verifySalaryAndSpeech() throws {
        func expect(_ cond: Bool, _ msg: String) throws {
            if !cond { throw MotionChecks.CheckError(message: msg) }
        }
        // Hourly rate: 21750 / 22 days / 8 paid hours = 123.579545...
        var cfg = SalaryConfig(monthlySalary: 21750, startMinute: 9 * 60, endMinute: 18 * 60,
                               workDaysPerMonth: 22, lunchMinutes: 60, scheduleMode: 0)
        try expect(abs(SalaryCalculator.hourlyRate(cfg) - (21750.0 / 22.0 / 8.0)) < 0.001, "salary hourly rate mismatch")
        try expect(SalaryCalculator.dailyPaidMinutes(cfg) == 8 * 60, "daily paid minutes should be 480")
        // Overnight shift 21:00 -> 05:00 = 8 hours, lunch 0 => 960/day
        cfg.lunchMinutes = 0
        cfg.startMinute = 21 * 60; cfg.endMinute = 5 * 60
        try expect(SalaryCalculator.workSpanMinutes(cfg) == 8 * 60, "overnight work span should be 8h")
        // Schedule rules: weekday 1=Sun, 2=Mon, 6=Fri, 7=Sat
        try expect(SalaryCalculator.isWorkday(weekday: 2, scheduleMode: 0), "Mon should be workday in double rest")
        try expect(!SalaryCalculator.isWorkday(weekday: 7, scheduleMode: 0), "Sat should be off in double rest")
        try expect(SalaryCalculator.isWorkday(weekday: 7, scheduleMode: 1), "Sat should be workday in single rest")
        try expect(!SalaryCalculator.isWorkday(weekday: 1, scheduleMode: 1), "Sun should be off in single rest")
        try expect(SalaryCalculator.isWorkday(weekday: 1, scheduleMode: 2), "Sun should be workday in every-day mode")

        // earnedToday: before start 0, at end full daily salary, monotonic, lunch deduction applied
        cfg = SalaryConfig(monthlySalary: 20000, startMinute: 540, endMinute: 1080, workDaysPerMonth: 20, lunchMinutes: 60)
        try expect(SalaryCalculator.earnedToday(cfg, minuteOfDay: 500) == 0, "earned before work should be 0")
        try expect(abs(SalaryCalculator.earnedToday(cfg, minuteOfDay: 1080) - 1000.0) < 0.001, "earned at end should equal full day pay")
        var prev = -1.0
        for m in stride(from: 540, through: 1080, by: 15) {
            let e = SalaryCalculator.earnedToday(cfg, minuteOfDay: Double(m))
            try expect(e >= prev - 0.0001, "earnedToday must be monotonically non-decreasing")
            prev = e
        }

        // reportDue on a known Wednesday 2026-12-30 (weekday 4): use UTC calendar for deterministic components
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "UTC")!
        let baseDate = cal.date(from: DateComponents(timeZone: TimeZone(identifier: "UTC"), year: 2026, month: 12, day: 30, hour: 10, minute: 0, second: 12))!
        let dueWall = baseDate.timeIntervalSince1970
        cfg = SalaryConfig(monthlySalary: 20000, startMinute: 540, endMinute: 1080, workDaysPerMonth: 21.75, lunchMinutes: 0, scheduleMode: 0)
        try expect(SalaryCalculator.reportDue(nowWall: dueWall, cfg: cfg, calendar: cal), "10:00:12 on Wed within hours should be due")
        var reportedCfg = cfg
        reportedCfg.lastReportKey = SalaryCalculator.hourKey(nowWall: dueWall, calendar: cal)
        try expect(!SalaryCalculator.reportDue(nowWall: dueWall, cfg: reportedCfg, calendar: cal), "same hour must not report twice")
        let offMinute = baseDate.timeIntervalSince1970 + 125 // 10:02
        try expect(!SalaryCalculator.reportDue(nowWall: offMinute, cfg: cfg, calendar: cal), "10:02 must not report")
        let weekend = cal.date(from: DateComponents(timeZone: TimeZone(identifier: "UTC"), year: 2027, month: 1, day: 2, hour: 10, minute: 0, second: 5))!.timeIntervalSince1970 // Sat
        try expect(!SalaryCalculator.reportDue(nowWall: weekend, cfg: cfg, calendar: cal), "Saturday must not report in Mon-Fri schedule")
        // Salary JSON persistence round trip
        let tmpURL = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("pc-salary-test-\(UUID().uuidString).json")
        SalaryCalculator.save(cfg, to: tmpURL)
        let loaded = SalaryCalculator.load(from: tmpURL)
        try? FileManager.default.removeItem(at: tmpURL)
        try expect(loaded == cfg, "salary config JSON round-trip mismatch")

        // Speech language detection
        try expect(SpeechManager.languageForText("今天也要加油呀") == "zh-CN", "Chinese text should detect zh-CN")
        try expect(SpeechManager.languageForText("Perseverance") == "en-US", "English word should detect en-US")

        // Studio 7 tabs + salary page + voice page zones & callbacks
        try expect(StudioWindow.tabCount == 8, "tabCount must be 8")
        let st = StudioWindow()
        var stState = StudioWindow.State()
        st.syncState(stState)
        st.beginDraft(stState)
        st.dpi = 1.0
        st.dispatch("tab", 4)
        try expect(st.activeTab == 4, "dispatch tab 4 should activate salary page")
        _ = st.frame(scale: 1.0, darkMode: false)
        let salaryTags = Set(st.zones.map { $0.tag })
        for tag in ["salaryAmount", "salaryStart", "salaryEnd", "salaryLunch", "salaryDays", "salarySchedule", "salaryEnabled", "salaryTest", "speechSalary"] {
            try expect(salaryTags.contains(tag), "salary page missing zone \(tag)")
        }
        var lunchGot = -1, daysGot = -1, schedGot = -1
        st.onSalaryLunchPicked = { lunchGot = $0 }
        st.onSalaryDaysPicked = { daysGot = $0 }
        st.onSalarySchedulePicked = { schedGot = $0 }
        st.dispatch("salaryLunch", 2)
        st.dispatch("salaryDays", 3)
        st.dispatch("salarySchedule", 1)
        try expect(lunchGot == 2 && daysGot == 3 && schedGot == 1, "salary bar dispatch callbacks mismatch")
        st.dispatch("salaryLunch", 99)
        try expect(lunchGot == 2, "out-of-range salaryLunch must be ignored")

        st.dispatch("tab", 5)
        try expect(st.activeTab == 5, "dispatch tab 5 should activate voice page")
        _ = st.frame(scale: 1.0, darkMode: false)
        let voiceTags = Set(st.zones.map { $0.tag })
        for tag in ["speechQuips", "speechSalary", "speechRate", "speechPreview"] {
            try expect(voiceTags.contains(tag), "voice page missing zone \(tag)")
        }
        var rateGot = -1
        st.onSpeechRatePicked = { rateGot = $0 }
        st.dispatch("speechRate", 2)
        try expect(rateGot == 2, "speechRate dispatch mismatch")
        st.dispatch("audio", 0)
        try expect(st.activeTab == 6, "audio shortcut should jump to settings tab 6")

        // Check new pages' clickable zones don't overlap each other
        for tabIdx in [4, 5] {
            st.dispatch("tab", tabIdx)
            _ = st.frame(scale: 1.0, darkMode: false)
            let rightZones = st.zones.filter { $0.rect.minX >= 405 }
            let zs = rightZones.map { $0.rect }
            for i in 0..<zs.count {
                for j in (i + 1)..<zs.count {
                    let inter = zs[i].intersection(zs[j])
                    if !inter.isNull && inter.width > 0.5 && inter.height > 0.5 {
                        // addZone for flagW or btn — overlapping clickable zones indicate a layout bug
                        throw MotionChecks.CheckError(message: "overlapping zones on tab \(tabIdx): \(rightZones[i].tag)[\(rightZones[i].index)] \(rightZones[i].rect) vs \(rightZones[j].tag)[\(rightZones[j].index)] \(rightZones[j].rect)")
                    }
                }
            }
        }
    }



    private static func verifyVocab() throws {
        func expect(_ cond: Bool, _ msg: String) throws {
            if !cond { throw MotionChecks.CheckError(message: msg) }
        }
        for b in 0..<3 {
            let bank = Vocab.bank(b)
            try expect(bank.count >= 120, "bank \(b) should have >= 120 words")
            try expect(Set(bank.map { $0.en }).count == bank.count, "bank \(b) has duplicate en words")
            try expect(bank.allSatisfy { !$0.zh.isEmpty && !$0.phonetic.isEmpty }, "bank \(b) has empty translation/phonetic")
        }
        let day = "2026-12-28"
        let p10a = Vocab.dailyPool(bankIndex: 0, count: 10, dayKey: day)
        let p10b = Vocab.dailyPool(bankIndex: 0, count: 10, dayKey: day)
        try expect(p10a == p10b, "daily pool must be deterministic for same day/bank/count")
        let p15 = Vocab.dailyPool(bankIndex: 0, count: 15, dayKey: day)
        try expect(Array(p15.prefix(10)) == p10a, "increasing count from 10 to 15 must keep first 10 words")
        for n in [5, 10, 15, 20, 30] {
            let pool = Vocab.dailyPool(bankIndex: 1, count: n, dayKey: day)
            try expect(pool.count == n && Set(pool.map { $0.en }).count == n, "pool size/uniqueness for N=\(n)")
        }

        // Cyclic scheduler: 5 words -> first 5 draws cover all 5 without repeat; 6th starts new cycle.
        var state = VocabProgress()
        var seq: [String] = []
        let t0: TimeInterval = 1_800_000_000
        for i in 0..<10 {
            let r = Vocab.nextWord(bankIndex: 0, count: 5, intervalIndex: 1, nowWall: t0 + Double(i) * 1000,
                                   dayKey: day, state: &state, unitRandom: { 0.5 })
            seq.append(r.word.en)
            try expect(r.total == 5, "cycle total should be 5")
            try expect(r.pos == (i % 5) + 1, "cycle position should be 1..5 repeating")
        }
        try expect(Set(Array(seq[0..<5])).count == 5, "first 5 draws must cover all 5 pool words once")
        try expect(Set(Array(seq[5..<10])).count == 5, "next 5 draws must form another full cycle")
        try expect(seq[4] != seq[5], "cycle boundary should avoid immediate back-to-back repeat")

        // Interval bounds respected
        for idx in 0..<3 {
            let range = Vocab.intervalRange(idx)
            let st1 = Vocab.nextWord(bankIndex: 0, count: 5, intervalIndex: idx, nowWall: t0, dayKey: day,
                                     state: &state, unitRandom: { 0.0 }).word
            _ = st1
            try expect(state.nextAt - t0 >= range.0 - 0.001 && state.nextAt - t0 <= range.1, "interval lower/upper bound idx \(idx)")
        }

        // VocabProgress persistence
        let url = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("pc-vocab-test-\(UUID().uuidString).json")
        Vocab.saveProgress(state, to: url)
        let back = Vocab.loadProgress(from: url)
        try? FileManager.default.removeItem(at: url)
        try expect(back == state, "vocab progress JSON round-trip mismatch")

        // Studio voice page vocab zones & callbacks (right column only)
        let st = StudioWindow()
        var stState = StudioWindow.State()
        st.syncState(stState)
        st.beginDraft(stState)
        st.dpi = 1.0
        st.dispatch("tab", 5)
        _ = st.frame(scale: 1.0, darkMode: false)
        let tags = Set(st.zones.filter { $0.rect.minX >= 405 }.map { $0.tag })
        for tag in ["vocabEnabled", "vocabDailyCount", "vocabBank", "vocabInterval", "vocabNow", "speechQuips", "speechSalary", "speechRate", "speechPreview"] {
            try expect(tags.contains(tag), "voice page missing vocab/voice zone \(tag)")
        }
        var dc = -1, bk = -1, iv = -1, nowClicked = 0
        st.onVocabDailyCountPicked = { dc = $0 }
        st.onVocabBankPicked = { bk = $0 }
        st.onVocabIntervalPicked = { iv = $0 }
        st.onVocabNowRequested = { nowClicked += 1 }
        st.dispatch("vocabDailyCount", 3)
        st.dispatch("vocabBank", 2)
        st.dispatch("vocabInterval", 0)
        st.dispatch("vocabNow", 0)
        try expect(dc == 3 && bk == 2 && iv == 0 && nowClicked == 1, "vocab Studio callbacks mismatch")

        // Non-overlapping right-column zones on voice & salary pages
        for tabIdx in [4, 5] {
            st.dispatch("tab", tabIdx)
            _ = st.frame(scale: 1.0, darkMode: false)
            let right = st.zones.filter { $0.rect.minX >= 405 }
            for i in 0..<right.count {
                for j in (i + 1)..<right.count {
                    let inter = right[i].rect.intersection(right[j].rect)
                    if !inter.isNull && inter.width > 0.5 && inter.height > 0.5 {
                        throw MotionChecks.CheckError(message: "tab \(tabIdx) zone overlap \(right[i].tag) vs \(right[j].tag)")
                    }
                }
            }
        }
    }



    private static func verifyKaelCatBrandAndSettings() throws {
        func expect(_ cond: Bool, _ msg: String) throws {
            if !cond { throw MotionChecks.CheckError(message: msg) }
        }
        try expect(AppLocale.get(0).studioTitle == "KaelCat Studio", "zh studio title must be KaelCat Studio")
        try expect(AppLocale.get(2).studioTitle == "KaelCat Studio" && AppLocale.get(2).quit == "Quit KaelCat", "en brand strings must be KaelCat")
        try expect(!AppLocale.get(0).quit.contains("PawCursor"), "quit label must not contain legacy brand")
        if let bname = Bundle.main.object(forInfoDictionaryKey: "CFBundleName") as? String,
           let bexec = Bundle.main.object(forInfoDictionaryKey: "CFBundleExecutable") as? String {
            try expect(bname == "KaelCat" && bexec == "KaelCat", "app bundle name and executable must be KaelCat")
            try expect(Bundle.main.bundleIdentifier == "com.pawcursor.macos", "bundle identifier intentionally stable for TCC permissions")
        }

        let st = StudioWindow()
        var stState = StudioWindow.State()
        st.syncState(stState)
        st.beginDraft(stState)
        st.dpi = 1.0
        st.dispatch("tab", 6)
        _ = st.frame(scale: 1.0, darkMode: false)
        let right = st.zones.filter { $0.rect.minX >= 405 }
        let tags = Set(right.map { $0.tag })
        for tag in ["mute", "vol", "typingCompanion", "reduceMotion", "bodyOutline", "smartSpace", "captureHide", "typingDistance", "lang", "quit"] {
            try expect(tags.contains(tag), "settings page missing zone \(tag)")
        }
        for i in 0..<right.count {
            try expect(right[i].rect.maxY <= 606, "settings zone extends too low: \(right[i].tag)")
            for j in (i + 1)..<right.count {
                let inter = right[i].rect.intersection(right[j].rect)
                try expect(inter.isNull || inter.width <= 0.5 || inter.height <= 0.5, "settings zones overlap: \(right[i].tag) vs \(right[j].tag)")
            }
        }
    }

}
