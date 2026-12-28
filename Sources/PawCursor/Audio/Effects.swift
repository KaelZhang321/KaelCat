import Foundation

/// 1:1 port of `Effects.cs` — manages all 11 bundled cat sound WAV cues and 5 synthesized Pocket foley cues,
/// software PCM16 volume scaling (`0...100`), WAV header validation, cooldowns, and background playback.
final class Effects {
    enum EffectsError: Error, CustomStringConvertible {
        case missingSound(String)
        case invalidPCM16Wav(String)

        var description: String {
            switch self {
            case .missingSound(let name):
                return "Missing sound asset: \(name)"
            case .invalidPCM16Wav(let name):
                return "Expected PCM16 WAV: \(name)"
            }
        }
    }

    static let names: [String] = [
        "meow", "chirp", "pat", "tap", "both", "rub", "drop", "roll", "fall", "purr", "sleep"
    ]

    static let extras: [String] = [
        "pop", "love", "tumble", "land", "cheer"
    ]

    /// v2.3 species voice samples (pal-*.wav), one per companion voice key.
    static let partnerBank: [String] = [
        "pal-bee", "pal-butterfly", "pal-campbell", "pal-chick", "pal-chinese", "pal-corn", "pal-crow", "pal-dart", "pal-dog", "pal-duck", "pal-ferret", "pal-fox", "pal-frog", "pal-gecko", "pal-hmm", "pal-king", "pal-ladybird", "pal-laugh", "pal-milk", "pal-mouse", "pal-panda", "pal-parrot", "pal-penguin", "pal-pond", "pal-rabbit", "pal-raccoon", "pal-robo", "pal-seed", "pal-snake", "pal-sparrow", "pal-wall", "pal-weasel", "pal-winter"
    ]

    static func voiceKey(_ id: Int) -> String {
        if let a = AnimalBook.get(id) { return a.voice }
        return AnimalBook.rig(id) == Cat.redPanda ? "panda" : "cat"
    }

    private var players: [String: Data] = [:]
    private let silent: Bool
    private let condition = NSCondition()
    private var worker: Thread?
    private let workerDone = DispatchSemaphore(value: 0)

    private var exitWorker = false
    private var disposed = false
    private var hasWork = false
    private var pendingOp = 0 // 0=none, 1=play, 2=stop
    private var pendingName = ""

    private var partnerVoice = "cat"
    private var partnerCoat: Int = -1
    private var partnerBankKey: String = ""
    private var performing: String = ""
    private var lastCue: String = ""
    private var lastFootstep: Double = -10
    private var rawPartnerCache: [String: Data] = [:]
    private var previous = ""
    private var playing = ""
    private var lastPat: Double = -1.0
    private var lastVoice: Double = -1.0
    private var lastSleep: Double = -10.0
    private var sleepStart: Double = 0.0
    private var lastFoley: Double = -2.0

    private(set) var volume: Int = 0
    private(set) var validationErrors: [String] = []
    var tested: Set<String> = []

    init(testing: Bool) {
        self.silent = testing
        if !testing {
            let done = self.workerDone
            let t = Thread { [weak self] in
                defer { done.signal() }
                self?.audioLoop()
            }
            t.name = "PawCursor.Audio"
            t.qualityOfService = .userInteractive
            self.worker = t
            t.start()
        }
    }

    deinit {
        dispose()
    }

    /// Triggers Pocket companion foley cue with exact cooldowns from `Effects.cs`.
    func doll(_ cue: Pocket.Cue, now: Double) {
        if volume == 0 || cue == .nap { return }
        if now - lastFoley < (cue == .none ? 0.245 : 0.105) { return }
        let index: Int
        switch cue {
        case .love:
            index = 1
        case .tumble:
            index = 2
        case .none:
            index = 3
        case .cheer, .wave:
            index = 4
        default:
            index = 0
        }
        lastFoley = now
        play(Effects.extras[index])
    }

    /// Stops current clip and resets all sound cooldown timers.
    func resetScene() {
        stop()
        lastFoley = -10.0
        lastVoice = -10.0
        lastPat = -10.0
        lastSleep = -10.0
    }

    private func audioLoop() {
        let output = ClipOutput()
        defer {
            output.dispose()
        }

        var isOpen = false
        while true {
            var clip: Data?
            var op = 0
            var timedOut = false

            condition.lock()
            while !hasWork && !exitWorker {
                if isOpen {
                    let signaled = condition.wait(until: Date(timeIntervalSinceNow: 4.8))
                    if !signaled && !hasWork && !exitWorker {
                        timedOut = true
                        break
                    }
                } else {
                    condition.wait()
                }
            }
            if exitWorker {
                condition.unlock()
                return
            }
            op = pendingOp
            pendingOp = 0
            hasWork = false
            if op == 1 {
                clip = players[pendingName]
            }
            condition.unlock()

            if op == 1, let data = clip {
                output.play(data)
                isOpen = true
            } else if op == 2 || timedOut {
                output.idle()
                isOpen = false
            }
        }
    }

    /// Validates a 16-bit mono 22050Hz/24000Hz PCM WAV buffer (exact byte-level check matching `Effects.cs`).
    static func validatePCM16Wav(_ pcm: [UInt8], name: String) throws {
        guard pcm.count >= 48 else {
            throw EffectsError.invalidPCM16Wav(name)
        }
        let audioFormat = readInt16LE(pcm, offset: 20)
        let channels = readInt16LE(pcm, offset: 22)
        let rate = readInt32LE(pcm, offset: 24)
        let bitsPerSample = readInt16LE(pcm, offset: 34)
        let dataChunkId = readUInt32LE(pcm, offset: 36)
        let dataSize = readInt32LE(pcm, offset: 40)

        if (rate != 22050 && rate != 24000)
            || channels != 1
            || audioFormat != 1
            || Int(dataSize) != pcm.count - 44
            || dataChunkId != 0x61746164 // "data"
            || bitsPerSample != 16
        {
            throw EffectsError.invalidPCM16Wav(name)
        }
    }

    /// Scales PCM16 WAV sample amplitude by `level / 100` (`0...100`) and validates the header.
    static func loadAndScaleClip(name: String, level: Int) throws -> Data {
        var pcm: [UInt8]
        if let synthIndex = Effects.extras.firstIndex(of: name) {
            pcm = Pocket.Foley.synthesize(synthIndex)
        } else {
            guard let rawData = ResourceLoader.loadSoundData("\(name).wav") else {
                throw EffectsError.missingSound(name)
            }
            pcm = [UInt8](rawData)
        }

        try validatePCM16Wav(pcm, name: name)

        let clampedLevel = max(0, min(100, level))
        var i = 44
        while i < pcm.count - 1 {
            let sampleRaw = Int16(bitPattern: UInt16(pcm[i]) | (UInt16(pcm[i + 1]) << 8))
            let scaled = Int(sampleRaw) * clampedLevel / 100
            let clamped = Int16(clamping: scaled)
            let bits = UInt16(bitPattern: clamped)
            pcm[i] = UInt8(bits & 0xFF)
            pcm[i + 1] = UInt8((bits >> 8) & 0xFF)
            i += 2
        }
        return Data(pcm)
    }

    /// Loads and validates all 16 clips (11 embedded WAV + 5 synthesized Foley) scaled to `level` (`0...100`).
    /// Throwing variant for strict verification in `--test`.
    func setVolumeValidating(_ level: Int) throws {
        let clamped = max(0, min(100, level))
        if clamped == volume { return }
        resetScene()

        condition.lock()
        defer { condition.unlock() }

        players.removeAll(keepingCapacity: true)
        partnerBankKey = ""
        validationErrors.removeAll(keepingCapacity: true)
        volume = clamped
        if clamped == 0 {
            return
        }

        let bank = Effects.names + Effects.extras + Effects.partnerBank
        for name in bank {
            let data = try Effects.loadAndScaleClip(name: name, level: clamped)
            players[name] = data
        }
    }

    /// Sets volume (`0...100`), reloading and software-scaling all 16 sound clips.
    /// Records any asset/header validation issues in `validationErrors` without crashing normal runtime.
    func setVolume(_ level: Int) {
        let clamped = max(0, min(100, level))
        if clamped == volume { return }
        resetScene()

        condition.lock()
        defer { condition.unlock() }

        players.removeAll(keepingCapacity: true)
        partnerBankKey = ""
        validationErrors.removeAll(keepingCapacity: true)
        volume = clamped
        if clamped == 0 {
            return
        }

        let bank = Effects.names + Effects.extras + Effects.partnerBank
        for name in bank {
            do {
                let data = try Effects.loadAndScaleClip(name: name, level: clamped)
                players[name] = data
            } catch {
                validationErrors.append("\(error)")
            }
        }
    }

    /// Number of currently loaded audio clips in the sound bank (16 when volume > 0 and all valid).
    var loadedClipCount: Int {
        condition.lock()
        defer { condition.unlock() }
        return players.count
    }

    private func voiceBankActive() -> Bool { partnerVoice != "cat" }

    /// Switches the active companion's species voice; rebuilds the layered sound bank when needed.
    func setPartnerVoice(coat id: Int) {
        let key = Effects.voiceKey(id)
        condition.lock()
        let changed = key != partnerVoice || id != partnerCoat
        if changed {
            partnerVoice = key
            partnerCoat = id
            lastVoice = -10.0
            lastPat = -10.0
            lastSleep = -10.0
            lastFootstep = -10.0
        }
        let wantBank = key != "cat" && volume > 0
        let cacheKey = "\(key):\(volume)"
        var bankToInstall: [String: Data] = [:]
        if wantBank && partnerBankKey != cacheKey {
            let sampleName = "pal-" + key
            if rawPartnerCache[sampleName] == nil {
                rawPartnerCache[sampleName] = try? Effects.loadAndScaleClip(name: sampleName, level: 35)
            }
            if let sampleData = rawPartnerCache[sampleName],
               let popData = (try? Effects.loadAndScaleClip(name: "pop", level: 35)) ?? nil {
                bankToInstall = PartnerSoundBank.buildBank(source: key, sampleData: sampleData, popData: popData, volume: volume)
                for (k2, v2) in bankToInstall { players[k2] = v2 }
                partnerBankKey = cacheKey
            }
        } else if !wantBank {
            // Strip any stale species layers left in the player dictionary.
            for k2 in Array(players.keys) where k2.hasPrefix("@") { players.removeValue(forKey: k2) }
            partnerBankKey = ""
        }
        condition.unlock()
        _ = bankToInstall
        if changed { stop() }
    }

    private func resolveClip(_ name: String) -> String {
        guard voiceBankActive() else { return name }
        let mapped: String
        switch name {
        case "meow": mapped = "@reply"
        case "chirp": mapped = performing == "wake" ? "@rise" : "@reply"
        case "pat": mapped = "@left"
        case "tap": mapped = "@right"
        case "both": mapped = "@double"
        case "sleep": mapped = "@nap"
        case "purr": mapped = performing == "purr360" ? "@happy" : (performing == "knead" ? "@rub" : "@love")
        case "roll": mapped = "@over"
        case "fall": mapped = "@dizzy"
        case "drop": mapped = "@land"
        case "rub": mapped = performing == "wake" ? "@rise" : "@wash"
        default: mapped = "@" + name
        }
        condition.lock()
        let exists = players[mapped] != nil
        condition.unlock()
        return exists ? mapped : name
    }

    /// Plays a named sound cue (or records it into `tested` in silent `--test` mode).
    func play(_ name: String) {
        if volume == 0 { return }
        lastCue = name
        let resolved = resolveClip(name)
        if silent {
            tested.insert(resolved)
            return
        }
        playing = resolved
        condition.lock()
        pendingOp = 1
        pendingName = resolved
        hasWork = true
        condition.signal()
        condition.unlock()
    }

    /// Exact 1:1 port of `Effects.Step(string state, double now, bool orange, int hit, bool voice, string motionCue)`.
    func step(state: String, now: Double, orange: Bool, hit: Int, voice: Bool, motionCue: String?) {
        var triggerVoice = voice
        performing = state
        if state != previous {
            if lastCue == "sleep" || lastCue == "purr" || lastCue == "roll" {
                stop()
            }
            if previous == "stretch" && state != "spinFall" {
                play("drop")
            }
            switch state {
            case "stretch":
                play("rub")
            case "spinFall":
                play("fall")
            case "roll":
                play("roll")
            case "knead", "purr360", "pet":
                play("purr")
            case "sleep":
                sleepStart = now
                lastSleep = now - 4.0
            case "meow":
                triggerVoice = true
            default:
                break
            }
            previous = state
        }
        if let cue = motionCue, !cue.isEmpty, !triggerVoice, hit == 0 {
            play(cue)
        }
        if state == "sleep" && now - lastSleep > 3.5 && now - sleepStart < 14.0 {
            lastSleep = now
            play("sleep")
        }
        if hit > 0 && now - lastPat > 0.105 {
            lastPat = now
            play(hit == 3 ? "both" : hit == 2 ? "tap" : "pat")
        }
        if triggerVoice && now - lastVoice > 0.52 {
            lastVoice = now
            play(orange ? "chirp" : "meow")
        }
    }

    /// Unlabeled convenience overload matching C# call sites (`effects.step(state, now, orange, hit, voice, motionCue)`).
    func step(_ state: String, _ now: Double, _ orange: Bool, _ hit: Int, _ voice: Bool, _ motionCue: String?) {
        step(state: state, now: now, orange: orange, hit: hit, voice: voice, motionCue: motionCue)
    }

    /// Species-aware step with paw-step foley cadence and layered cue routing.
    func partnerStep(id: Int, state: String, now: Double, orange: Bool, hit: Int, voice: Bool, motionCue: String?) {
        setPartnerVoice(coat: id)
        let wasWalking = previous == "walk" || previous == "run"
        step(state: state, now: now, orange: orange, hit: hit, voice: voice, motionCue: motionCue)
        let walking = state == "walk" || state == "run"
        if walking && voiceBankActive() && hit == 0 && !voice && motionCue == nil {
            let profile = PartnerSoundBank.SurfaceProfile.of(partnerVoice)
            let interval = max(0.14, profile.interval * 1.6)
            if now - lastFootstep >= interval || !wasWalking {
                if now - lastFootstep >= 0.08 || !wasWalking {
                    lastFootstep = now
                    play("step")
                }
            }
        }
    }

    /// Alias for `step(...)`.
    func react(state: String, now: Double, orange: Bool, hit: Int, voice: Bool, motionCue: String?) {
        step(state: state, now: now, orange: orange, hit: hit, voice: voice, motionCue: motionCue)
    }

    /// Stops current sound playback and resets state tracking.
    func stop() {
        let toStop = playing
        playing = ""
        previous = ""
        if silent || toStop.isEmpty {
            return
        }
        condition.lock()
        pendingOp = 2
        pendingName = toStop
        hasWork = true
        condition.signal()
        condition.unlock()
    }

    /// Shuts down the background audio thread cleanly and releases all buffered clips.
    func dispose() {
        var shouldWait = false
        condition.lock()
        if !disposed {
            disposed = true
            exitWorker = true
            pendingOp = 0
            hasWork = true
            shouldWait = (worker != nil)
            condition.signal()
        }
        condition.unlock()

        if shouldWait {
            workerDone.wait()
            worker = nil
        }

        condition.lock()
        players.removeAll()
        condition.unlock()
    }

    // MARK: - Little-Endian Binary Helpers

    private static func readInt16LE(_ data: [UInt8], offset: Int) -> Int16 {
        let bits = UInt16(data[offset]) | (UInt16(data[offset + 1]) << 8)
        return Int16(bitPattern: bits)
    }

    private static func readInt32LE(_ data: [UInt8], offset: Int) -> Int32 {
        let bits = readUInt32LE(data, offset: offset)
        return Int32(bitPattern: bits)
    }

    private static func readUInt32LE(_ data: [UInt8], offset: Int) -> UInt32 {
        return UInt32(data[offset])
            | (UInt32(data[offset + 1]) << 8)
            | (UInt32(data[offset + 2]) << 16)
            | (UInt32(data[offset + 3]) << 24)
    }
}
