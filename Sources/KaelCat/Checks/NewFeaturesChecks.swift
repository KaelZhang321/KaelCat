import Foundation
import CoreGraphics
import AppKit

/// Verification for KaelCat original features added after the 2.3 MIT port:
/// companion modes & classic follow geometry, cursor shape classification & pointer guard,
/// look draft buffering with undo/redo, fox species recipes, and self-update source whitelist.
enum NewFeaturesChecks {
    private static func expect(_ cond: Bool, _ message: String) throws {
        if !cond { throw MotionChecks.CheckError(message: message) }
    }

    static func verify() throws {
        try verifyRosterAndFoxes()
        try verifyClassicGeometry()
        try verifyPointerGuard()
        try verifyCursorClassification()
        try verifyLookDraft()
        try verifyStudioModeAndGuardPages()
        try verifyAppUpdateParsing()
        try verifyKittenGoalMotion()
    }

    // MARK: - Roster spot/pin persistence & fox species recipes

    private static func verifyRosterAndFoxes() throws {
        var r = Roster()
        r.slots[0].spot = Partner.spotClassic
        r.slots[0].pin = .zero
        try expect(r.slots[0].isValid, "classic spot -3 must be valid")
        r.slots[0].spot = Partner.spotCustom
        r.slots[0].pin = CGPoint(x: 412, y: 388)
        try expect(r.slots[0].isValid, "custom pin spot 4 must be valid")
        var parsed = Roster()
        let parseOK = parsed.parse(r.serialize())
        try expect(parseOK && parsed.slots[0].spot == Partner.spotCustom, "custom spot round-trip lost spot")
        try expect(abs(parsed.slots[0].pin.x - 412) < 0.01 && abs(parsed.slots[0].pin.y - 388.0) < 0.01,
                   "custom spot round-trip lost pin")

        var bad = Roster()
        bad.slots[0].spot = -4
        try expect(!bad.slots[0].isValid, "spot -4 must be invalid")
        bad.slots[0].spot = 5
        try expect(!bad.slots[0].isValid, "spot 5 must be invalid")
        bad.slots[0].spot = Partner.spotCustom
        bad.slots[0].pin = CGPoint(x: CGFloat.infinity, y: 10)
        try expect(!bad.slots[0].isValid, "non-finite pin must be invalid")

        // Scale & labels for all modes
        var role = Partner.make(Partner.cat, 0)
        role.size = 1
        role.spot = Partner.spotSmart
        let normalScale = role.catScale
        role.spot = Partner.spotClassic
        try expect(role.effectiveCatScale < normalScale, "classic mode scale should be more compact than smart scale")
        try expect(!role.modeLabel(lang: 0).isEmpty, "mode label must not be empty")

        // 3 new fox recipes
        try expect(AnimalBook.idCount == 92 && AnimalBook.companionCount == 88 && AnimalBook.galleryIds.count == 88,
                   "idCount/companionCount mismatch: \(AnimalBook.idCount) / \(AnimalBook.companionCount)")
        try expect(AnimalBook.galleryIds.suffix(3) == [89, 90, 91], "extra fox ids should be appended at end of galleryIds")
        let groupCount = AnimalBook.companionGroups.count
        try expect(groupCount == 14, "companion group count must stay 14 (fox group reused), got \(groupCount)")
        for id in ExtraAnimalRecipes.ids {
            try expect(AnimalBook.isEnabled(id), "fox id \(id) not enabled")
            try expect(AnimalBook.get(id) != nil, "fox id \(id) recipe missing")
            try expect((AnimalBook.get(id)?.group ?? "") == "fox", "fox id \(id) should belong to fox group")
            try expect(Partner.make(Partner.cat, id).isValid, "fox partner id \(id) must be valid")
            let look = PetLook.original(id)
            let coat = look.colour(id, 0)
            try expect((coat & 0xffffff) != 0, "fox id \(id) default coat colour unresolved")
            try expect(AnimalBook.scale(id) > 0.5 && AnimalBook.scale(id) < 1.3, "fox id \(id) scale out of range")
        }
        // Excluded IDs remain disabled
        for id in 59...62 {
            try expect(!AnimalBook.isEnabled(id) && AnimalBook.get(id) == nil, "excluded milk-frog id \(id) reappeared")
        }
    }

    // MARK: - Classic follow & corner/pin geometry

    private static func verifyClassicGeometry() throws {
        let work = CGRect(x: 0, y: 24, width: 1440, height: 876)
        var cursors = [
            CGPoint(x: 720, y: 450), CGPoint(x: 10, y: 30), CGPoint(x: 1435, y: 890),
            CGPoint(x: 0, y: 880), CGPoint(x: 1439, y: 24), CGPoint(x: 900, y: 200)
        ]
        for c in cursors {
            for side in [-1.0, 1.0] {
                let g = ClassicGeometry.classicGoal(cursor: c, work: work, scale: 0.86, side: side)
                try expect(g.x >= work.minX + 40 && g.x <= work.maxX - 40, "classicGoal x out of safe work bounds: \(g)")
                try expect(g.y >= work.minY + 60 && g.y <= work.maxY - 15, "classicGoal y out of safe work bounds: \(g)")
                // Never directly underneath the mouse click point.
                try expect(abs(g.x - c.x) >= 8 || g.y < c.y - 8 || abs(g.x - c.x) > 24, "classicGoal sits directly below cursor tip: \(g) vs \(c)")
            }
            for spot in 0...3 {
                let s = ClassicGeometry.stationGoal(spot: spot, pin: .zero, work: work, scale: 1.16)
                try expect(s.x > work.minX && s.x < work.maxX && s.y > work.minY && s.y < work.maxY, "stationGoal outside work area")
            }
        }
        // Edge inward facing hysteresis
        try expect(ClassicGeometry.followSide(cursorX: 30, catX: 100, work: work, current: -1) == 1, "left edge should face right")
        try expect(ClassicGeometry.followSide(cursorX: 1410, catX: 1300, work: work, current: 1) == -1, "right edge should face left")
        _ = cursors.removeFirst()
    }

    // MARK: - PointerGuard anti-distraction state machine

    private static func verifyPointerGuard() throws {
        var g = PointerGuard()
        let pt = CGPoint(x: 500, y: 400)
        func stepN(_ n: Int, dt: Double = 0.02, cursor: PointerCursorKind, policy: TextCursorPolicy, reduceMotion: Bool = false, leftDown: Bool = false, edge: Bool = false, rightDown: Bool = false) -> PointerGuardDecision {
            var d = PointerGuardDecision()
            for i in 0..<n {
                d = g.step(dt: dt, time: Double(i) * dt, cursor: cursor, policy: policy, keepClear: true, dragGuard: true,
                           clickMark: true, reduceMotion: reduceMotion, leftDown: leftDown, leftPressedEdge: edge && i == 0,
                           rightDown: rightDown, pointer: pt)
            }
            return d
        }

        // Text hide policy fades to 0 within ~0.12s, then reveals with one resetOnReveal after grace period.
        let hidden = stepN(12, cursor: .text, policy: .hide)
        try expect(hidden.alpha == 0 && !hidden.visible, "text hide policy did not reach alpha=0")
        try expect(!hidden.allowGestures, "text hide policy must disable gestures")

        // Leaving text: grace period 0.32s then fade back in, exactly one resetOnReveal when crossing from 0.
        var sawReset = 0
        var revealed = false
        var nowT = 10.0
        for _ in 0..<80 {
            nowT += 0.016
            let d = g.step(dt: 0.016, time: nowT, cursor: .normal, policy: .hide, keepClear: true, dragGuard: true,
                           clickMark: true, reduceMotion: false, leftDown: false, leftPressedEdge: false, rightDown: false, pointer: pt)
            if d.resetOnReveal { sawReset += 1 }
            if d.alpha >= 0.999 { revealed = true; break }
        }
        try expect(revealed && sawReset == 1, "expected full reveal with exactly 1 resetOnReveal, got revealed=\(revealed) resets=\(sawReset)")

        // Reduce motion: instant hide, instant reveal.
        var rg = PointerGuard()
        _ = rg.step(dt: 0.016, time: 1, cursor: .text, policy: .hide, keepClear: true, dragGuard: true, clickMark: false, reduceMotion: true, leftDown: false, leftPressedEdge: false, rightDown: false, pointer: pt)
        let rm = rg.step(dt: 0.016, time: 2, cursor: .text, policy: .hide, keepClear: true, dragGuard: true, clickMark: false, reduceMotion: true, leftDown: false, leftPressedEdge: false, rightDown: false, pointer: pt)
        try expect(rm.alpha == 0, "reduceMotion should hide immediately")
        // clear policy lifts away without hiding
        var cg = PointerGuard()
        for i in 0..<60 {
            _ = cg.step(dt: 0.016, time: Double(i) * 0.016, cursor: .text, policy: .clear, keepClear: true, dragGuard: true, clickMark: false, reduceMotion: false, leftDown: false, leftPressedEdge: false, rightDown: false, pointer: pt)
        }
        let cd = cg.step(dt: 0.016, time: 10, cursor: .text, policy: .clear, keepClear: true, dragGuard: true, clickMark: false, reduceMotion: false, leftDown: false, leftPressedEdge: false, rightDown: false, pointer: pt)
        try expect(cd.alpha == 1.0 && cd.awayOffset > 0.9, "clear policy should stay visible and lift away, alpha=\(cd.alpha) away=\(cd.awayOffset)")

        // Follow policy over text stays alpha=1, away=0.
        var fg = PointerGuard()
        let fd = fg.step(dt: 0.016, time: 0, cursor: .text, policy: .follow, keepClear: true, dragGuard: true, clickMark: false, reduceMotion: false, leftDown: false, leftPressedEdge: false, rightDown: false, pointer: pt)
        try expect(fd.alpha == 1.0 && fd.awayOffset == 0.0 && fd.allowGestures, "follow policy over text must stay normal")

        // Drag guard: dragging starting on text over a NON-text cursor still protects gestures; right button also blocks.
        var dg = PointerGuard()
        _ = dg.step(dt: 0.016, time: 0, cursor: .text, policy: .follow, keepClear: true, dragGuard: true, clickMark: false, reduceMotion: false, leftDown: true, leftPressedEdge: true, rightDown: false, pointer: pt)
        let dragOverNormal = dg.step(dt: 0.016, time: 0.05, cursor: .normal, policy: .follow, keepClear: true, dragGuard: true, clickMark: false, reduceMotion: false, leftDown: true, leftPressedEdge: false, rightDown: false, pointer: pt)
        try expect(!dragOverNormal.allowGestures, "text-originated drag must be gesture-protected even over normal cursor")
        var rg2 = PointerGuard()
        let rd = rg2.step(dt: 0.016, time: 0, cursor: .normal, policy: .follow, keepClear: true, dragGuard: true, clickMark: false, reduceMotion: false, leftDown: false, leftPressedEdge: false, rightDown: true, pointer: pt)
        try expect(!rd.allowGestures, "right mouse down should suppress paw gestures")

        // Click ring lives for 0.12s and is disabled when clickMark=false.
        var kg = PointerGuard()
        let k0 = kg.step(dt: 0.016, time: 100.0, cursor: .normal, policy: .follow, keepClear: true, dragGuard: true, clickMark: true, reduceMotion: false, leftDown: true, leftPressedEdge: true, rightDown: false, pointer: pt)
        try expect(k0.clickRingAge >= 0, "click ring should start on left press edge")
        let kLater = kg.step(dt: 0.016, time: 100.15, cursor: .normal, policy: .follow, keepClear: true, dragGuard: true, clickMark: true, reduceMotion: false, leftDown: false, leftPressedEdge: false, rightDown: false, pointer: pt)
        try expect(kLater.clickRingAge < 0, "click ring must expire after 0.12s")

        // OS hidden cursor hides kitten.
        var hg = PointerGuard()
        let hd = hg.step(dt: 0.016, time: 0, cursor: .hidden, policy: .follow, keepClear: true, dragGuard: true, clickMark: false, reduceMotion: false, leftDown: false, leftPressedEdge: false, rightDown: false, pointer: pt)
        try expect(!hd.visible, "hidden OS cursor should hide cat")
    }

    private static func verifyCursorClassification() throws {
        try expect(GlobalInput.classifyCursorName("arrowCursor") == .normal, "arrow cursor must be normal")
        try expect(GlobalInput.classifyCursorName("pointingHandCursor") == .normal, "pointing hand must be normal")
        try expect(GlobalInput.classifyCursorName("IBeamCursor") == .text, "IBeam must be text")
        try expect(GlobalInput.classifyCursorName("IBeamCursorForVerticalLayout") == .text, "vertical IBeam must be text")
        try expect(GlobalInput.classifyCursorName("crosshairCursor") == .precision, "crosshair must be precision")
        try expect(GlobalInput.classifyCursorName("resizeLeftRightCursor") == .precision, "resize must be precision")
        try expect(GlobalInput.classifyCursorName("arrowCursor", visible: false) == .hidden, "invisible cursor must be hidden")
        try expect(GlobalInput.classifyCursorName("") == .unavailable, "empty name must be unavailable")
        // Real AppKit system cursors resolve consistently.
        try expect(GlobalInput.classifySystemCursor(NSCursor.arrow) == .normal, "NSCursor.arrow instance classification failed")
        try expect(GlobalInput.classifySystemCursor(NSCursor.iBeam) == .text, "NSCursor.iBeam instance classification failed")
        try expect(GlobalInput.classifySystemCursor(nil) == .unavailable, "nil cursor must be unavailable")
    }

    // MARK: - Look draft buffer (undo/redo/random/save/discard)

    private static func verifyLookDraft() throws {
        Outfits.ensureSize()
        let snapshot = Outfits.saved
        defer {
            Outfits.saved = snapshot
            Outfits.ensureSize()
        }

        let st = StudioWindow()
        var state = StudioWindow.State()
        state.coat = 0
        st.syncState(state)
        st.beginDraft(state)
        st.dpi = 1.0
        var savedCallbacks = 0
        st.onLooksChanged = { savedCallbacks += 1 }

        st.dispatch("lookEdit", 0)
        try expect(st.editingLook, "lookEdit should open editor")
        st.dispatch("lookTab", 0)
        st.dispatch("lookPart", 0)
        let originalSaved = Outfits.saved[0]
        let swPick = (originalSaved[0] == (0xff000000 | StudioWindow.swatches[5])) ? 6 : 5
        st.dispatch("lookPaint", swPick)
        let expectedPainted = 0xff000000 | StudioWindow.swatches[swPick]
        try expect(st.draftLook(for: 0)[0] == expectedPainted, "draft paint did not apply to draftLooks")
        try expect(Outfits.saved[0] == originalSaved, "draft paint must NOT mutate Outfits.saved")
        try expect(savedCallbacks == 0, "draft paint must NOT fire onLooksChanged before Save")
        try expect(st.hasUnsavedLookChanges, "unsaved flag must be true after draft edit")
        try expect(st.previewCat?.lookOverride?[0] == expectedPainted || st.previewCat == nil || st.previewCat!.lookOverride == st.draftLook(for: 0),
                   "preview lookOverride must mirror draft")

        st.dispatch("lookUndo", 0)
        try expect(st.draftLook(for: 0) == originalSaved, "undo did not restore draft")
        st.dispatch("lookRedo", 0)
        try expect(st.draftLook(for: 0)[0] == expectedPainted, "redo did not restore edit")

        // Randomize produces undoable change; reset restores default in draft
        st.dispatch("lookRandom", 0)
        try expect(st.lookUndoStack.count >= 2, "randomize should push onto undo stack")
        st.dispatch("lookResetDraft", 0)
        try expect(st.draftLook(for: 0) == PetLook.original(0), "lookResetDraft did not set default in draft")

        // Save commits to Outfits.saved once, clears stacks
        let saveSw = (st.draftLook(for: 0)[0] == (0xff000000 | StudioWindow.swatches[9])) ? 10 : 9
        st.dispatch("lookPaint", saveSw)
        st.dispatch("lookSave", 0)
        try expect(Outfits.saved[0] == st.draftLook(for: 0), "saveLookDraft did not write Outfits.saved")
        try expect(Outfits.saved[0][0] == (0xff000000 | StudioWindow.swatches[saveSw]), "saved colour mismatch")
        try expect(savedCallbacks == 1, "save should fire onLooksChanged exactly once")
        try expect(!st.hasUnsavedLookChanges && st.lookUndoStack.isEmpty && st.lookRedoStack.isEmpty,
                   "save should clear dirty flag and undo/redo stacks")
        try expect(st.previewCat?.lookOverride == nil, "save should clear preview override")

        // Leaving editor discards unsaved draft edits
        let committedBeforeDiscard = Outfits.saved[0]
        st.dispatch("lookEdit", 0)
        st.dispatch("lookPart", 0)
        st.dispatch("lookPaint", 11)
        try expect(Outfits.saved[0] == committedBeforeDiscard, "unsaved pink edit leaked into Outfits.saved")
        st.dispatch("lookBack", 0)
        try expect(!st.editingLook && Outfits.saved[0] == committedBeforeDiscard && st.draftLook(for: 0) == committedBeforeDiscard,
                   "discard on close must not write unsaved changes to Outfits.saved")

        // Rendering look editor across all 3 tabs must succeed and zones must not overlap
        for lt in [0, 1, 2] {
            st.dispatch("lookEdit", 0)
            st.dispatch("lookTab", lt)
            _ = st.frame(scale: 1.0, darkMode: false)
            try expect(st.zones.contains { $0.tag == "lookSave" }, "look editor missing save bar on lookTab \(lt)")
            let zs = st.zones.filter { $0.rect.minX >= 400 && $0.rect.minY >= 210 }
            for i in 0..<zs.count {
                for j in (i + 1)..<zs.count {
                    let inter = zs[i].rect.intersection(zs[j].rect)
                    try expect(inter.isNull || inter.width <= 0.5 || inter.height <= 0.5,
                               "look editor overlapping zones: \(zs[i].tag) vs \(zs[j].tag)")
                }
            }
            st.dispatch("lookBack", 0)
        }
    }

    private static func verifyStudioModeAndGuardPages() throws {
        let st = StudioWindow()
        var state = StudioWindow.State()
        state.book = Roster()
        state.textPolicy = 0
        st.syncState(state)
        st.beginDraft(state)
        st.dpi = 1.0

        var picked: (Int, CGPoint)? = nil
        var policies: [Int] = []
        var toggles: [String] = []
        st.onSpotPicked = { picked = ($0, $1) }
        st.onPointerPolicyPicked = { policies.append($0) }
        st.onPointerKeepClearToggled = { toggles.append("keepClear") }
        st.onPointerDragGuardToggled = { toggles.append("dragGuard") }
        st.onClickMarkToggled = { toggles.append("clickMark") }
        st.onAutoCheckUpdatesToggled = { toggles.append("autoUpdate") }
        var checkCalls = 0, openCalls = 0
        st.onCheckUpdatesRequested = { checkCalls += 1 }
        st.onOpenUpdateRequested = { openCalls += 1 }

        st.dispatch("tab", 7)
        try expect(st.activeTab == 7, "tab 7 must be Modes page")
        _ = st.frame(scale: 1.0, darkMode: false)
        let tags = Set(st.zones.map { $0.tag })
        for t in ["spotMode", "spotCorner", "spotPick", "textPolicy", "pointerKeepClear", "pointerDragGuard", "clickMark"] {
            try expect(tags.contains(t), "Modes page missing zone \(t)")
        }
        // Non-overlap of clickable zones on Modes page (right column x >= 400, y >= 130)
        let zs = st.zones.filter { $0.rect.minX >= 400 && $0.rect.minY >= 130 }
        for i in 0..<zs.count {
            for j in (i + 1)..<zs.count {
                let inter = zs[i].rect.intersection(zs[j].rect)
                try expect(inter.isNull || inter.width <= 0.5 || inter.height <= 0.5,
                           "Modes page overlapping zones: \(zs[i].tag) vs \(zs[j].tag)")
            }
        }

        st.dispatch("spotMode", 0)
        try expect(picked?.0 == Partner.spotClassic && st.drafts[0].spot == Partner.spotClassic, "spotMode 0 -> classic -3 failed")
        st.dispatch("spotMode", 1)
        try expect(picked?.0 == Partner.spotPlayful, "spotMode 1 -> playful -2 failed")
        st.dispatch("spotMode", 2)
        try expect(picked?.0 == Partner.spotSmart, "spotMode 2 -> smart -1 failed")
        st.dispatch("spotMode", 99)
        try expect(st.drafts[0].spot == Partner.spotSmart, "hostile spotMode idx 99 must be ignored")
        st.dispatch("spotCorner", 2)
        try expect(st.drafts[0].spot == 2, "spotCorner 2 must pin bottom-left (2)")
        st.dispatch("spotPick", 0)
        try expect(st.drafts[0].spot == Partner.spotCustom, "spotPick in test mode must apply custom spot synchronously")

        st.dispatch("textPolicy", 1)
        st.dispatch("textPolicy", 9) // ignored
        try expect(policies == [1] && st.current.textPolicy == 1, "textPolicy dispatch / clamp failed")
        st.dispatch("pointerKeepClear", 0)
        st.dispatch("pointerDragGuard", 0)
        st.dispatch("clickMark", 0)
        try expect(toggles.contains("keepClear") && toggles.contains("dragGuard") && toggles.contains("clickMark"),
                   "pointer toggle callbacks failed")

        st.dispatch("tab", 6)
        _ = st.frame(scale: 1.0, darkMode: false)
        st.dispatch("autoUpdate", 0)
        st.dispatch("checkUpdate", 0)
        st.dispatch("openUpdate", 0)
        try expect(toggles.contains("autoUpdate") && checkCalls == 1 && openCalls == 1, "update row callbacks failed")
    }

    // MARK: - AppUpdate source whitelist & version compare

    private static func verifyAppUpdateParsing() throws {
        try expect(AppUpdate.isNewer(remote: "v1.4", than: "1.3"), "1.4 should be newer than 1.3")
        try expect(AppUpdate.isNewer(remote: "v1.3.1", than: "1.3"), "1.3.1 should be newer than 1.3")
        try expect(!AppUpdate.isNewer(remote: "v1.3", than: "1.3"), "same version not newer")
        try expect(!AppUpdate.isNewer(remote: "v1.2.9", than: "1.3"), "1.2.9 not newer than 1.3")
        try expect(!AppUpdate.isNewer(remote: "v1.10", than: "v2.0"), "1.10 < 2.0 numeric compare")

        func json(_ html: String, tag: String = "v1.5.0", draft: Bool = false, assetURL: String = "https://github.com/KaelZhang321/KaelCat/releases/download/v1.5.0/KaelCat-macOS.dmg") -> Data {
            let obj: [String: Any] = [
                "tag_name": tag,
                "html_url": html,
                "draft": draft,
                "prerelease": false,
                "assets": [
                    ["name": "KaelCat-Windows.zip", "browser_download_url": assetURL.replacingOccurrences(of: ".dmg", with: ".zip"), "size": 10_000],
                    ["name": "KaelCat-macOS-universal.dmg", "browser_download_url": assetURL, "size": 20_000]
                ]
            ]
            return try! JSONSerialization.data(withJSONObject: obj)
        }
        let valid = AppUpdate.parseLatestRelease(json: json("https://github.com/KaelZhang321/KaelCat/releases/tag/v1.5.0"))
        try expect(valid != nil && valid!.version == "1.5.0" && valid!.macAssetName == "KaelCat-macOS-universal.dmg" && valid!.macAssetURL != nil,
                   "valid own-repo release JSON was rejected or mis-parsed: \(String(describing: valid))")
        try expect(AppUpdate.parseLatestRelease(json: json("https://github.com/miniongk/PawCursor/releases/tag/v1.5.0")) == nil,
                   "upstream repo release URL must be rejected!")
        try expect(AppUpdate.parseLatestRelease(json: json("http://github.com/KaelZhang321/KaelCat/releases/tag/v1.5.0")) == nil,
                   "non-https release URL must be rejected")
        try expect(AppUpdate.parseLatestRelease(json: json("https://evil.com/KaelZhang321/KaelCat/releases/tag/v1.5.0")) == nil,
                   "non-github host must be rejected")
        try expect(AppUpdate.parseLatestRelease(json: json("https://github.com/KaelZhang321/KaelCat/releases/tag/v1.5.0", draft: true)) == nil,
                   "draft release must be rejected")
        let badAsset = AppUpdate.parseLatestRelease(json: json("https://github.com/KaelZhang321/KaelCat/releases/tag/v1.5.0",
                                                              assetURL: "https://evil.com/KaelZhang321/KaelCat/releases/download/v1.5.0/KaelCat-macOS.dmg"))
        try expect(badAsset != nil && badAsset!.macAssetURL == nil, "foreign asset download URL must be stripped")
        try expect(AppUpdate.apiURL.absoluteString == "https://api.github.com/repos/KaelZhang321/KaelCat/releases/latest",
                   "update API must point to KaelZhang321/KaelCat only")
    }

    // MARK: - Kitten goal motion (no teleport, finite, smooth, never under cursor)

    private static func verifyKittenGoalMotion() throws {
        for (tether, stationary) in [(true, false), (false, true), (true, false)] {
            let k = Kitten()
            var f = FrameInput()
            f.width = 1440; f.height = 900; f.unit = 2.3; f.time = 0; f.dt = 1.0 / 60.0
            f.x = 700; f.y = 500
            f.goalX = 730; f.goalY = 480
            f.tether = tether
            f.stationary = stationary
            f.reach = 11
            k.step(f)
            var maxStep: Double = 0
            var prev = CGPoint(x: k.x, y: k.y)
            for frame in 1...240 {
                f.time = Double(frame) / 60.0
                if frame > 60 && !stationary {
                    f.goalX = 730 + cos(Double(frame) * 0.04) * 110
                    f.goalY = 480 + sin(Double(frame) * 0.03) * 70
                }
                k.step(f)
                try expect(k.x.isFinite && k.y.isFinite, "kitten position non-finite in goal mode")
                let stepDist = hypot(k.x - prev.x, k.y - prev.y)
                if frame > 2 { maxStep = max(maxStep, stepDist) }
                prev = CGPoint(x: k.x, y: k.y)
            }
            try expect(maxStep < 48, "goal movement jumped too far in one frame (\(maxStep) px) — possible teleport")
            // Stationary kitten with unmoved goal should settle close to goal (screen plane).
            if stationary {
                let targetLocalX = 730.0, targetLocalY = 480.0
                let err = hypot(k.x - targetLocalX, k.y - targetLocalY)
                try expect(err < 50, "stationary kitten did not settle near pin (dist \(err))")
            }
        }
    }
}
