import Foundation

/// Layered partner sound synthesis ported from upstream PartnerSounds.cs + FootSounds.cs.
/// All samples are 24 kHz mono 16-bit PCM WAV; layers are mixed offline into `@cue` clips.
enum PartnerSoundBank {
    static let hz = 24000

    struct SurfaceProfile {
        let seed: Int
        let pitch: Double
        let decay: Double
        let air: Double
        let interval: Double

        static func of(_ source: String) -> SurfaceProfile {
            switch source {
            case "panda": return SurfaceProfile(seed: 11, pitch: 285, decay: 0.066, air: 0.48, interval: 0.140)
            case "dog": return SurfaceProfile(seed: 13, pitch: 405, decay: 0.055, air: 0.25, interval: 0.106)
            case "fox": return SurfaceProfile(seed: 17, pitch: 441, decay: 0.064, air: 0.57, interval: 0.097)
            case "rabbit": return SurfaceProfile(seed: 19, pitch: 278, decay: 0.078, air: 0.58, interval: 0.049)
            case "raccoon": return SurfaceProfile(seed: 23, pitch: 545, decay: 0.060, air: 0.41, interval: 0.128)
            case "penguin": return SurfaceProfile(seed: 29, pitch: 258, decay: 0.098, air: 0.39, interval: 0.198)
            case "chick": return SurfaceProfile(seed: 31, pitch: 970, decay: 0.046, air: 0.34, interval: 0.079)
            case "mouse": return SurfaceProfile(seed: 37, pitch: 827, decay: 0.041, air: 0.65, interval: 0.083)
            case "winter": return SurfaceProfile(seed: 41, pitch: 967, decay: 0.032, air: 0.73, interval: 0.065)
            case "campbell": return SurfaceProfile(seed: 43, pitch: 1080, decay: 0.029, air: 0.57, interval: 0.071)
            case "robo": return SurfaceProfile(seed: 47, pitch: 1291, decay: 0.026, air: 0.77, interval: 0.048)
            case "chinese": return SurfaceProfile(seed: 53, pitch: 956, decay: 0.037, air: 0.67, interval: 0.060)
            case "frog": return SurfaceProfile(seed: 61, pitch: 649, decay: 0.076, air: 0.26, interval: 0.075)
            case "dart": return SurfaceProfile(seed: 67, pitch: 821, decay: 0.054, air: 0.28, interval: 0.060)
            case "pond": return SurfaceProfile(seed: 71, pitch: 416, decay: 0.095, air: 0.37, interval: 0.102)
            case "snake": return SurfaceProfile(seed: 73, pitch: 906, decay: 0.113, air: 0.97, interval: 0.104)
            case "corn": return SurfaceProfile(seed: 79, pitch: 745, decay: 0.136, air: 0.96, interval: 0.121)
            case "king": return SurfaceProfile(seed: 83, pitch: 618, decay: 0.125, air: 0.94, interval: 0.148)
            case "gecko": return SurfaceProfile(seed: 89, pitch: 751, decay: 0.042, air: 0.58, interval: 0.065)
            case "wall": return SurfaceProfile(seed: 97, pitch: 864, decay: 0.052, air: 0.48, interval: 0.059)
            case "bee": return SurfaceProfile(seed: 101, pitch: 775, decay: 0.047, air: 0.84, interval: 0.042)
            case "butterfly": return SurfaceProfile(seed: 103, pitch: 985, decay: 0.095, air: 0.98, interval: 0.095)
            case "ladybird": return SurfaceProfile(seed: 107, pitch: 1125, decay: 0.036, air: 0.51, interval: 0.084)
            case "ferret": return SurfaceProfile(seed: 137, pitch: 542, decay: 0.052, air: 0.62, interval: 0.088)
            case "weasel": return SurfaceProfile(seed: 139, pitch: 743, decay: 0.048, air: 0.66, interval: 0.062)
            case "duck": return SurfaceProfile(seed: 149, pitch: 285, decay: 0.081, air: 0.47, interval: 0.170)
            case "parrot": return SurfaceProfile(seed: 151, pitch: 736, decay: 0.042, air: 0.46, interval: 0.122)
            case "sparrow": return SurfaceProfile(seed: 157, pitch: 1360, decay: 0.038, air: 0.39, interval: 0.064)
            case "crow": return SurfaceProfile(seed: 163, pitch: 585, decay: 0.053, air: 0.43, interval: 0.142)
            default: return SurfaceProfile(seed: 109, pitch: 370, decay: 0.059, air: 0.46, interval: 0.113)
            }
        }
    }

    struct Lcg {
        var state: UInt64
        init(seed: Int) { state = UInt64(truncatingIfNeeded: seed) &* 6364136223846793005 &+ 1442695040888963407 }
        mutating func nextUnit() -> Double {
            state = state &* 6364136223846793005 &+ 1442695040888963407
            return Double((state >> 11) & ((1 << 53) - 1)) / Double(1 << 53)
        }
    }

    private static func wavData(_ signal: [Double], peakScale: Double, fadeSamples: Int) -> Data {
        let count = signal.count
        let peak = max(1e-6, signal.reduce(0) { max($0, abs($1)) })
        var out = Data(capacity: 44 + count * 2)
        func u32(_ v: UInt32) { out.append(UInt8(v & 0xff)); out.append(UInt8((v >> 8) & 0xff)); out.append(UInt8((v >> 16) & 0xff)); out.append(UInt8((v >> 24) & 0xff)) }
        func u16(_ v: UInt16) { out.append(UInt8(v & 0xff)); out.append(UInt8((v >> 8) & 0xff)) }
        func str(_ s: String) { for b in s.utf8 { out.append(b) } }
        str("RIFF"); u32(UInt32(36 + count * 2)); str("WAVEfmt "); u32(16); u16(1); u16(1)
        u32(UInt32(hz)); u32(UInt32(hz * 2)); u16(2); u16(16); str("data"); u32(UInt32(count * 2))
        for i in 0..<count {
            let fade = min(1.0, Double(count - i - 1) / Double(max(1, fadeSamples)), Double(i + 1) / Double(max(1, min(fadeSamples, 54))))
            let v = Int16(clamping: Int(signal[i] * peakScale / peak * fade))
            u16(UInt16(bitPattern: v))
        }
        return out
    }

    /// Contact noise synthesis (form 0 pad, 1 landing, 2 brushing, 3 scuffs).
    static func makeSurface(_ f: SurfaceProfile, form: Int) -> Data {
        let brush = form >= 2
        let decay = f.decay * (form == 3 ? 3.65 : (form == 2 ? 2.7 : (form == 1 ? 1.43 : 0.93))) + (brush ? 0.036 : 0)
        let count = Int(Double(hz) * decay * 1.56)
        var signal = [Double](repeating: 0, count: count)
        var rng = Lcg(seed: f.seed * 539 + form * 103)
        let resin = f.pitch * (brush ? 0.55 : (form == 1 ? 0.65 : 1))
        let breath = brush ? 0.965 : f.air
        var phase = 0.0, high = 0.0, low = 0.0, soft = 0.0, grain = 0.0
        for i in 0..<count {
            let t = Double(i) / Double(hz), u = t / decay
            let a = rng.nextUnit() * 2 - 1
            high += 0.41 * (a - high)
            low += (brush ? 0.135 : 0.27) * (high - low)
            soft += (brush ? 0.11 : 0.34) * (low - soft)
            grain += 0.025 * (soft - grain)
            phase += (.pi * 2) / Double(hz) * resin * (1.06 + 0.43 * exp(-13 * u) - 0.25 * u)
            var envelope = min(1, t / (brush ? 0.021 : 0.0023)) * exp(-(brush ? 2.19 : 4.0) * u)
            if brush { envelope *= 0.79 + 0.21 * sin(t * (57 + Double(f.seed) * 0.22)) }
            let contact = 0.74 * sin(phase) + 0.19 * sin(phase * 1.88) + 0.07 * sin(phase * 3.42)
            let friction = brush ? 0.78 * soft + 0.21 * grain + 0.055 * (high - soft) : 0.68 * soft + 0.13 * low + 0.08 * (high - low)
            signal[i] = envelope * ((1 - breath) * contact + breath * friction)
        }
        return wavData(signal, peakScale: brush ? 64 : 105, fadeSamples: 88)
    }

    struct Layer {
        let data: Data
        let speed: Double
        let gain: Double
        let delay: Double
        init(_ data: Data, _ speed: Double, _ gain: Double, _ delay: Double = 0) {
            self.data = data; self.speed = speed; self.gain = gain; self.delay = delay
        }
    }

    private static func pcmSamples(_ wav: Data) -> [Int16] {
        guard wav.count > 44 else { return [] }
        let body = wav.subdata(in: (wav.index(wav.startIndex, offsetBy: 44))..<wav.endIndex)
        var out = [Int16](repeating: 0, count: body.count / 2)
        body.withUnsafeBytes { (raw: UnsafeRawBufferPointer) in
            let base = raw.baseAddress!.assumingMemoryBound(to: UInt8.self)
            for i in 0..<out.count {
                let v = UInt16(base[i * 2]) | (UInt16(base[i * 2 + 1]) << 8)
                out[i] = Int16(bitPattern: v)
            }
        }
        return out
    }

    static func renderLayers(_ rows: [Layer]) -> [Int16] {
        let arrays = rows.map { pcmSamples($0.data) }
        var length = 0
        for (i, row) in rows.enumerated() where !arrays[i].isEmpty {
            let last = (Double(arrays[i].count) - 1) / max(0.1, row.speed)
            length = max(length, Int(row.delay * Double(hz) + last) + 1)
        }
        guard length > 0 else { return [] }
        var work = [Double](repeating: 0, count: length)
        for (i, row) in rows.enumerated() where !arrays[i].isEmpty {
            let arr = arrays[i]
            let start = Int(row.delay * Double(hz))
            let step = max(0.1, row.speed)
            var j = 0
            var pos = 0.0
            while start + j < length {
                let idx = Int(pos)
                if idx + 1 >= arr.count { break }
                let frac = pos - Double(idx)
                work[start + j] += (Double(arr[idx]) * (1 - frac) + Double(arr[idx + 1]) * frac) * row.gain
                j += 1
                pos += step
            }
        }
        var peak = 1e-6
        for v in work { peak = max(peak, abs(v)) }
        let scale = min(28200 / peak, 1.6)
        var out = [Int16](repeating: 0, count: length)
        for i in 0..<length {
            let fade = min(1.0, Double(i + 1) / 54.0, Double(length - i) / 54.0)
            out[i] = Int16(clamping: Int(work[i] * scale * fade))
        }
        return out
    }

    static func wavFromPCM(_ pcm: [Int16]) -> Data {
        let signal = pcm.map { Double($0) }
        let peak = max(1, signal.reduce(0) { max($0, abs($1)) })
        var out = Data(capacity: 44 + pcm.count * 2)
        func u32(_ v: UInt32) { out.append(UInt8(v & 0xff)); out.append(UInt8((v >> 8) & 0xff)); out.append(UInt8((v >> 16) & 0xff)); out.append(UInt8((v >> 24) & 0xff)) }
        func u16(_ v: UInt16) { out.append(UInt8(v & 0xff)); out.append(UInt8((v >> 8) & 0xff)) }
        func str(_ s: String) { for b in s.utf8 { out.append(b) } }
        str("RIFF"); u32(UInt32(36 + pcm.count * 2)); str("WAVEfmt "); u32(16); u16(1); u16(1)
        u32(UInt32(hz)); u32(UInt32(hz * 2)); u16(2); u16(16); str("data"); u32(UInt32(pcm.count * 2))
        for v in pcm {
            let scaled = Int16(clamping: Int(Double(v) * min(1.0, 28200.0 / peak)))
            u16(UInt16(bitPattern: scaled))
        }
        _ = peak
        return out
    }

    static func scalePCM(_ pcm: [Int16], _ factor: Double) -> [Int16] {
        return pcm.map { Int16(clamping: Int(Double($0) * factor)) }
    }

    /// Pitch and gain character per species voice key.
    static func pitchAndGain(_ source: String) -> (Double, Double) {
        switch source {
        case "chick": return (1.34, 0.70)
        case "robo": return (1.38, 0.62)
        case "campbell", "winter": return (1.28, 0.70)
        case "mouse": return (1.24, 0.72)
        case "butterfly": return (1.22, 0.60)
        case "bee": return (1.16, 0.74)
        case "sparrow": return (1.30, 0.72)
        case "parrot": return (1.18, 0.82)
        case "snake", "corn", "king": return (1.08, 0.74)
        case "frog": return (1.22, 0.84)
        case "crow": return (0.82, 0.88)
        case "weasel": return (1.12, 0.72)
        case "ferret": return (1.06, 0.76)
        case "panda": return (0.86, 0.82)
        default: return (1.0, 0.85)
        }
    }


    /// Procedurally synthesizes a short species call (WAV PCM16 24kHz) with formant harmonics.
    /// Pure math synthesis — replaces third-party generated audio samples so animal voices stay copyright-clean.
    static func synthesizeVoiceSample(source: String) -> Data {
        let profile = SurfaceProfile.of(source)
        var h = 2166136261
        for u in source.utf8 { h = (h ^ Int(u)) &* 16777619 }
        h = abs(h) % 997
        let baseF = max(140.0, min(2200.0, profile.pitch))
        let dur = max(0.16, min(0.46, profile.decay * 2.4))
        let count = Int(Double(hz) * dur)
        var pcm: [Int16] = []
        pcm.reserveCapacity(count)
        var rng = Lcg(seed: Int(profile.seed) * 31 + h)
        var phase = 0.0
        var filter = 0.0
        for i in 0..<count {
            let t = Double(i) / Double(hz)
            let u = Double(i) / Double(max(1, count - 1))
            let attack = min(1.0, t / 0.014)
            let release = min(1.0, (1.0 - u) * 4.5)
            let env = attack * release * exp(-profile.decay * 4.0 * t * 1.4)
            let glide = 1.0 + 0.18 * sin(Double.pi * u) - 0.10 * u
            let f0 = baseF * glide
            phase += 2.0 * Double.pi * f0 / Double(hz)
            let b1 = sin(phase) * 0.50 + sin(2.0 * phase) * 0.26 + sin(3.0 * phase) * 0.14 + sin(4.0 * phase) * 0.06
            let breath = (rng.nextUnit() * 2.0 - 1.0)
            filter += (breath - filter) * profile.air
            let v = env * (b1 + filter * 0.45)
            pcm.append(Int16(max(-1.0, min(1.0, v)) * 24000.0))
        }
        return wavFromPCM(pcm)
    }

    /// Builds the `@cue` layered clips for a species voice sample, scaled to volume (0..100).
    static func buildBank(source: String, sampleData: Data, popData: Data, volume: Int) -> [String: Data] {
        let profile = SurfaceProfile.of(source)
        let texture = makeSurface(profile, form: 0)
        let brush = makeSurface(profile, form: 2)
        let land = makeSurface(profile, form: 1)
        let over = makeSurface(profile, form: 3)
        let pg = pitchAndGain(source)
        let k = pg.0, g = pg.1

        let silentLayer = Layer(Data(), 1, 0)
        _ = silentLayer
        var bank: [String: Data] = [:]
        func add(_ key: String, _ rows: [Layer]) {
            let pcm = scalePCM(renderLayers(rows), Double(volume) / 35.0)
            if !pcm.isEmpty { bank["@" + key] = wavFromPCM(pcm) }
        }

        add("reply", [Layer(sampleData, k, g), Layer(brush, 0.68, 0.20, 0.025), Layer(sampleData, k * 0.96, 0.22 * g, 0.085)])
        add("rise", [Layer(sampleData, k * 1.16, 0.85 * g, 0.05), Layer(sampleData, k * 1.31, 0.78 * g, 0.18)])
        add("left", [Layer(brush, 1.0, 0.85), Layer(sampleData, k * 0.96, 0.45 * g, 0.045), Layer(texture, 1.12, 0.62, 0.06)])
        add("right", [Layer(brush, 1.04, 0.85), Layer(sampleData, k * 1.04, 0.45 * g, 0.045), Layer(texture, 1.22, 0.62, 0.06)])
        add("double", [Layer(land, 0.78, 0.88), Layer(sampleData, k * 1.06, 0.72 * g, 0.035), Layer(texture, 1.12, 0.72, 0.095)])
        add("step", [Layer(texture, 1.0, 0.86), Layer(land, 0.54, 0.38)])
        add("land", [Layer(land, 1.0, 0.94), Layer(texture, 1.12, 0.45, 0.018)])
        add("wash", [Layer(brush, 0.82, 0.72), Layer(brush, 0.93, 0.68, 0.22), Layer(brush, 0.88, 0.62, 0.44), Layer(sampleData, k * 0.98, 0.18 * g, 0.56)])
        add("over", [Layer(over, 0.86, 0.92), Layer(sampleData, k * 1.24, 0.56 * g, 0.42)])
        add("dizzy", [Layer(over, 1.02, 0.90), Layer(sampleData, k * 1.12, 0.52 * g, 0.18), Layer(sampleData, k * 0.86, 0.56 * g, 0.34), Layer(sampleData, k * 1.3, 0.50 * g, 0.50)])
        add("rub", [Layer(brush, 0.84, 0.56), Layer(brush, 0.96, 0.52, 0.24), Layer(brush, 0.80, 0.50, 0.48), Layer(sampleData, k, 0.20 * g, 0.12)])
        add("happy", [Layer(brush, 0.90, 0.56), Layer(sampleData, k * 1.05, 0.72 * g), Layer(sampleData, k * 1.26, 0.62 * g, 0.16)])
        add("love", [Layer(sampleData, k * 0.93, 0.80 * g), Layer(sampleData, k * 0.88, 0.72 * g, 0.19), Layer(brush, 0.74, 0.40, 0.03)])
        add("nap", [Layer(over, 0.42, 0.42), Layer(over, 0.46, 0.34, 0.36)])
        add("pop", [Layer(popData, k, 0.95), Layer(texture, 1.1, 0.55, 0.02)])
        add("cheer", [Layer(popData, k * 1.12, 0.88), Layer(sampleData, k * 1.2, 0.70 * g, 0.11)])
        _ = land; _ = texture
        return bank
    }
}

