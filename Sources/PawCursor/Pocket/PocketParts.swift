import Foundation
import CoreGraphics

extension Pocket {
    // The order of these values is also the binary format used by tools/bake.cjs.
    enum Kind: Int {
        case fixed = 0, leafL, leafR, leafC, white, iris, brow, mouth, lens, earL, earR, wingL, wingR, bell
        case hat, tie, tail, toyL, toyR, handL, handR, shoeL, shoeR, flame, light, star, fluff, rim
        case rabbitEyes, lapel, badge, core, faceTrim, nose, opening, visor, chest, hood, beard
    }

    enum PartsError: Error {
        case missingPartsBin
        case invalidFormat(String)
        case unexpectedEOF
        case inflateFailed
        case outOfRange(Int)
    }

    fileprivate struct BinaryReader {
        let data: Data
        var offset: Int = 0

        var remaining: Int { data.count - offset }

        mutating func readInt32() throws -> Int32 {
            guard remaining >= 4 else { throw PartsError.unexpectedEOF }
            let b0 = UInt32(data[offset])
            let b1 = UInt32(data[offset + 1]) << 8
            let b2 = UInt32(data[offset + 2]) << 16
            let b3 = UInt32(data[offset + 3]) << 24
            offset += 4
            return Int32(bitPattern: b0 | b1 | b2 | b3)
        }

        mutating func readFloat32() throws -> Float {
            guard remaining >= 4 else { throw PartsError.unexpectedEOF }
            let b0 = UInt32(data[offset])
            let b1 = UInt32(data[offset + 1]) << 8
            let b2 = UInt32(data[offset + 2]) << 16
            let b3 = UInt32(data[offset + 3]) << 24
            offset += 4
            return Float(bitPattern: b0 | b1 | b2 | b3)
        }

        mutating func readBytes(_ count: Int) throws -> [UInt8] {
            guard count >= 0, remaining >= count else { throw PartsError.unexpectedEOF }
            var out = [UInt8](repeating: 0, count: count)
            if count > 0 {
                data.copyBytes(to: &out, from: offset..<(offset + count))
                offset += count
            }
            return out
        }

        mutating func skip(_ count: Int) throws {
            guard count >= 0, remaining >= count else { throw PartsError.unexpectedEOF }
            offset += count
        }
    }

    final class Piece {
        let kind: Kind
        let x: Double
        let y: Double
        let width: Double
        let height: Double
        let pinX: Double
        let pinY: Double
        let factor: Double
        let halfEyes: Double
        let hull: [CGPoint]
        let pixels: PixelBuffer
        let pixelsImage: CGImage?
        var coating: PixelBuffer?
        var coatingImage: CGImage?

        fileprivate init(reader r: inout BinaryReader, density: Int) throws {
            let rawKind = Int(try r.readInt32())
            guard let parsedKind = Kind(rawValue: rawKind) else {
                throw PartsError.invalidFormat("Invalid piece kind \(rawKind)")
            }
            self.kind = parsedKind

            let px = Int(try r.readInt32())
            let py = Int(try r.readInt32())
            let w = Int(try r.readInt32())
            let h = Int(try r.readInt32())
            let points = Int(try r.readInt32())

            if w < 1 || h < 1 || w > 180 * density || h > 180 * density || points < 2 || points > 1400 {
                throw PartsError.invalidFormat("Invalid art bounds.")
            }

            let d = Double(density)
            self.x = Double(px) / d
            self.y = Double(py) / d
            self.width = Double(w) / d
            self.height = Double(h) / d
            self.pinX = Double(try r.readFloat32())
            self.pinY = Double(try r.readFloat32())
            self.factor = Double(try r.readFloat32())
            self.halfEyes = Double(try r.readFloat32())

            var hullPts = [CGPoint]()
            hullPts.reserveCapacity(points)
            for _ in 0..<points {
                let hx = Double(try r.readFloat32())
                let hy = Double(try r.readFloat32())
                hullPts.append(CGPoint(x: hx, y: hy))
            }
            self.hull = hullPts

            let byteCount = w * h * 4
            let rawBytes = try r.readBytes(byteCount)
            self.pixels = PixelBuffer.fromRawBGRA32(width: w, height: h, bytes: rawBytes)
            self.pixelsImage = self.pixels.makeCGImage()
        }
    }

    final class Figure {
        let pieces: [Piece]
        var surface: Art.Body?
        var lastUse: Int64 = 0
        let scale: Double
        let left: Double
        let top: Double
        let right: Double
        let bottom: Double
        let midX: Double
        let midY: Double

        init(compressed: Data, density: Int) throws {
            guard let inflated = ResourceLoader.inflateRawDeflate(compressed) else {
                throw PartsError.inflateFailed
            }
            var r = BinaryReader(data: inflated)
            let n = Int(try r.readInt32())
            if n < 1 || n > 128 {
                throw PartsError.invalidFormat("Invalid layer count.")
            }
            self.scale = Double(try r.readFloat32())
            self.left = Double(try r.readFloat32())
            self.top = Double(try r.readFloat32())
            self.right = Double(try r.readFloat32())
            self.bottom = Double(try r.readFloat32())
            self.midX = (self.left + self.right) * 0.5
            self.midY = (self.top + self.bottom) * 0.5

            var list = [Piece]()
            list.reserveCapacity(n)
            for _ in 0..<n {
                list.append(try Piece(reader: &r, density: density))
            }
            self.pieces = list
        }
    }

    enum Wardrobe {
        static let firstBall = 25
        static let group = 40
        static let count = 41

        private static var figures: [Figure?] = Array(repeating: nil, count: group)
        private static var ranges: [Range<Int>] = Array(repeating: 0..<0, count: group)
        private static var resourceData: Data?
        private static var density: Int = 0
        private static let cacheLimit = 8 // Five in formation plus the two demo characters and one spare.
        private static var loaded: Int = 0
        private static var serial: Int64 = 0

        private static func open() throws {
            guard let data = ResourceLoader.loadAssetData("Parts.bin") else {
                throw PartsError.missingPartsBin
            }
            var r = BinaryReader(data: data)
            let magic = try r.readInt32()
            let sectionCount = Int(try r.readInt32())
            if magic != 0x344C5050 || sectionCount != group {
                throw PartsError.invalidFormat("Unexpected art format")
            }
            let dens = Int(try r.readInt32())
            if dens < 1 || dens > 4 {
                throw PartsError.invalidFormat("Art resolution")
            }
            var table = [Range<Int>](repeating: 0..<0, count: group)
            for i in 0..<group {
                let len = Int(try r.readInt32())
                let start = r.offset
                if len < 1 || r.remaining < len {
                    throw PartsError.invalidFormat("Layer section length")
                }
                table[i] = start..<(start + len)
                try r.skip(len)
            }
            if r.offset != data.count {
                throw PartsError.invalidFormat("Layer table")
            }
            self.resourceData = data
            self.density = dens
            self.ranges = table
        }

        // All drawing occurs on the same UI thread. Inflate only the currently requested figures.
        static func get(_ id: Int) -> Figure {
            precondition(id >= 0 && id < group, "Wardrobe.get id out of range: \(id)")
            if figures[id] == nil {
                do {
                    if resourceData == nil {
                        try open()
                    }
                    if loaded == cacheLimit {
                        var oldest = -1
                        for i in 0..<group {
                            if let f = figures[i], oldest < 0 || f.lastUse < figures[oldest]!.lastUse {
                                oldest = i
                            }
                        }
                        if oldest >= 0 {
                            figures[oldest] = nil
                            loaded -= 1
                        }
                    }
                    guard let data = resourceData else {
                        fatalError("Missing Parts.bin resource data")
                    }
                    let slice = data.subdata(in: ranges[id])
                    figures[id] = try Figure(compressed: slice, density: density)
                    loaded += 1
                } catch {
                    fatalError("Failed to load Pocket figure \(id): \(error)")
                }
            }
            serial += 1
            figures[id]!.lastUse = serial
            return figures[id]!
        }

        static func width(_ id: Int) -> Double {
            if id == group { return 4 * 77 + width(firstBall) }
            let shape = get(id)
            return (shape.right - shape.left) * shape.scale
        }

        static func height(_ id: Int) -> Double {
            if id == group { return height(firstBall) + 20 }
            let shape = get(id)
            return (shape.bottom - shape.top) * shape.scale
        }

        static func release() {
            for id in 0..<group {
                figures[id] = nil
            }
            resourceData = nil
            loaded = 0
            serial = 0
        }
    }
}
