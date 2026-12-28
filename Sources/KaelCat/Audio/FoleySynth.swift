import Foundation

enum FoleySynth {
    static let tau = Double.pi * 2.0
    static func smooth(_ start: Double, _ end: Double, _ v: Double) -> Double {
        let t = max(0.0, min(1.0, (v - start) / (end - start)))
        return t * t * (3.0 - 2.0 * t)
    }
    static func clamp(_ x: Double, _ a: Double, _ b: Double) -> Double {
        return max(a, min(b, x))
    }
    static func synthesizeSample(_ id: Int) -> [UInt8] { Foley.synthesize(id) }
    // Short non-musical impacts synthesized into memory. No devices are opened while muted.
    enum Foley {
        /// Exact port of .NET `System.Random(int seed)` (Knuth subtractive generator)
        /// so procedural foley matches the Windows reference bit-for-bit.
        private struct DotNetRandom {
            private static let mbig: Int32 = Int32.max
            private static let mseed: Int32 = 161803398
            private var inext: Int = 0
            private var inextp: Int = 21
            private var seedArray: [Int32] = Array(repeating: 0, count: 56)

            init(seed: Int32) {
                let subtraction: Int32 = (seed == Int32.min) ? Int32.max : abs(seed)
                var mj = DotNetRandom.mseed &- subtraction
                seedArray[55] = mj
                var mk: Int32 = 1
                for i in 1..<55 {
                    let ii = (21 * i) % 55
                    seedArray[ii] = mk
                    mk = mj &- mk
                    if mk < 0 { mk &+= DotNetRandom.mbig }
                    mj = seedArray[ii]
                }
                for _ in 1..<5 {
                    for i in 1..<56 {
                        seedArray[i] &-= seedArray[1 + (i + 30) % 55]
                        if seedArray[i] < 0 { seedArray[i] &+= DotNetRandom.mbig }
                    }
                }
                inext = 0
                inextp = 21
            }

            mutating func internalSample() -> Int32 {
                var locINext = inext + 1
                var locINextp = inextp + 1
                if locINext >= 56 { locINext = 1 }
                if locINextp >= 56 { locINextp = 1 }
                var retVal = seedArray[locINext] &- seedArray[locINextp]
                if retVal == DotNetRandom.mbig { retVal &-= 1 }
                if retVal < 0 { retVal &+= DotNetRandom.mbig }
                seedArray[locINext] = retVal
                inext = locINext
                inextp = locINextp
                return retVal
            }

            mutating func nextDouble() -> Double {
                return Double(internalSample()) * (1.0 / Double(DotNetRandom.mbig))
            }
        }

        private static func appendLE32(_ buf: inout [UInt8], _ value: UInt32) {
            buf.append(UInt8(value & 0xFF))
            buf.append(UInt8((value >> 8) & 0xFF))
            buf.append(UInt8((value >> 16) & 0xFF))
            buf.append(UInt8((value >> 24) & 0xFF))
        }

        private static func appendLE16(_ buf: inout [UInt8], _ value: UInt16) {
            buf.append(UInt8(value & 0xFF))
            buf.append(UInt8((value >> 8) & 0xFF))
        }

        static func synthesize(_ id: Int) -> [UInt8] {
            let rate = 22050
            let n = Int(Double(rate) * (id == 2 ? 0.255 : id == 1 ? 0.2 : 0.135))
            var rng = DotNetRandom(seed: Int32(76 + id))

            var bytes = [UInt8]()
            bytes.reserveCapacity(44 + n * 2)

            appendLE32(&bytes, 0x46464952) // "RIFF"
            appendLE32(&bytes, UInt32(36 + n * 2))
            appendLE32(&bytes, 0x45564157) // "WAVE"
            appendLE32(&bytes, 0x20746D66) // "fmt "
            appendLE32(&bytes, 16)
            appendLE16(&bytes, 1) // PCM
            appendLE16(&bytes, 1) // Mono
            appendLE32(&bytes, UInt32(rate))
            appendLE32(&bytes, UInt32(rate * 2))
            appendLE16(&bytes, 2) // BlockAlign
            appendLE16(&bytes, 16) // BitsPerSample
            appendLE32(&bytes, 0x61746164) // "data"
            appendLE32(&bytes, UInt32(n * 2))

            var phase = 0.0
            var filtered = 0.0
            let invRate = 1.0 / Double(rate)
            let invN = 1.0 / Double(n)
            for i in 0..<n {
                let t = Double(i) * invRate
                let env = (1.0 - exp(-1200.0 * t)) * exp(-(id == 1 ? 28.0 : 46.0) * t)
                    * (1.0 - FoleySynth.smooth(0.66, 1.0, Double(i) * invN))
                let f: Double
                if id == 1 {
                    f = 290.0 + 640.0 * (1.0 - exp(-56.0 * t))
                } else if id == 3 {
                    f = 145.0 + 115.0 * exp(-65.0 * t)
                } else if id == 4 {
                    f = 443.0 + 720.0 * exp(-105.0 * t)
                } else {
                    f = 206.0 + 390.0 * exp(-85.0 * t)
                }
                phase += FoleySynth.tau * f * invRate
                filtered += (rng.nextDouble() * 2.0 - 1.0 - filtered) * 0.28
                var signal = env * (0.74 * sin(phase) + 0.12 * sin(1.63 * phase) + 0.34 * filtered)
                if id == 2 {
                    let s = sin(Double.pi * Double(i) * invN)
                    signal = filtered * s * s * 0.65
                }
                let sample = Int16(FoleySynth.clamp(signal, -1.0, 1.0) * 5600.0)
                appendLE16(&bytes, UInt16(bitPattern: sample))
            }
            return bytes
        }

        static func synthesizeData(_ id: Int) -> Data {
            return Data(synthesize(id))
        }
    }
}
