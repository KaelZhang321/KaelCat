import Foundation
import CoreGraphics

extension Pocket.Art {
    // A shallow convex relief is sufficient for the small costume parts. Derive
    // one rounded bevel from each authored silhouette on first use, preserving
    // the drawing's transparency, print, stitch marks and exact boundaries.
    static func dress(_ p: Pocket.Piece) -> CGImage? {
        if let cached = p.coatingImage { return cached }
        let w = p.pixels.width
        let h = p.pixels.height
        var gain = 0.8
        var depth = Double(min(w, h)) * 0.32
        switch p.kind {
        case .opening, .badge, .rabbitEyes, .light, .flame:
            return p.pixelsImage
        case .leafC, .leafL, .leafR:
            gain = 0.95; depth = 15.0 * p.factor
        case .hood:
            gain = 1.05; depth = Double(min(w, h)) * 0.46
        case .handL, .handR, .shoeL, .shoeR:
            gain = 1.05; depth = Double(min(w, h)) * 0.45
        case .chest, .tie, .lapel, .toyL, .toyR:
            gain = 0.6; depth = 8.0
        case .visor, .earL, .earR:
            depth = 13.0
        case .fixed:
            depth = min(depth, 54.0); gain = 0.87
        default:
            break
        }
        if w < 7 || h < 7 { return p.pixelsImage }

        let totalPixels = w * h
        var pixels = [UInt32](repeating: 0, count: totalPixels)
        pixels.withUnsafeMutableBufferPointer { dst in
            _ = memcpy(dst.baseAddress!, p.pixels.pixels, totalPixels * 4)
        }

        var field = [Float](repeating: 0, count: totalPixels)
        let diag: Float = 1.41421356
        for y in 1..<(h - 1) {
            let row = y * w
            for x in 1..<(w - 1) {
                let at = row + x
                if pixels[at] < 0x64000000 { continue }
                field[at] = min(
                    min(field[at - 1], field[at - w]) + 1.0,
                    min(field[at - w - 1], field[at - w + 1]) + diag
                )
            }
        }
        var peak: Float = 0
        for y in stride(from: h - 2, through: 1, by: -1) {
            let row = y * w
            for x in stride(from: w - 2, through: 1, by: -1) {
                let at = row + x
                if field[at] == 0 { continue }
                field[at] = min(
                    field[at],
                    min(
                        min(field[at + 1], field[at + w]) + 1.0,
                        min(field[at + w - 1], field[at + w + 1]) + diag
                    )
                )
                peak = max(peak, field[at])
            }
        }

        let size = Float(max(2.0, min(depth, Double(peak))))
        let invSize = 1.0 / size
        for i in 0..<totalPixels {
            let r = max(0.0, 1.0 - field[i] * invSize)
            field[i] = sqrt(max(0.0, 1.0 - r * r))
        }

        // Blur height before taking its gradient to avoid ridges inside a leaf.
        var smooth = [Float](repeating: 0, count: totalPixels)
        let radius = min(9, max(2, Int(size * 0.175)))
        let width = Float(radius * 2 + 1)
        let invWidth = 1.0 / width
        for y in 0..<h {
            let row = y * w
            var total: Float = 0
            for x in (-radius)..<w {
                if x + radius < w { total += field[row + x + radius] }
                if x - radius - 1 >= 0 { total -= field[row + x - radius - 1] }
                if x >= 0 { smooth[row + x] = total * invWidth }
            }
        }
        for x in 0..<w {
            var total: Float = 0
            for y in (-radius)..<h {
                if y + radius < h { total += smooth[(y + radius) * w + x] }
                if y - radius - 1 >= 0 { total -= smooth[(y - radius - 1) * w + x] }
                if y >= 0 { field[y * w + x] = total * invWidth }
            }
        }

        let sizeD = Double(size)
        for y in 1..<(h - 1) {
            let row = y * w
            for x in 1..<(w - 1) {
                let at = row + x
                let value = pixels[at]
                let alpha = value >> 24
                if alpha == 0 { continue }
                let dx = Double(field[at - 1] - field[at + 1]) * sizeD * 0.39
                let dy = Double(field[at - w] - field[at + w]) * sizeD * 0.39
                let inv = 1.0 / sqrt(1.0 + dx * dx + dy * dy)
                let key = inv * (0.68 - 0.51 * dx - 0.53 * dy)
                let light = 1.0 + (key - 0.64) * (0.142 * gain)
                var gloss = max(0.0, inv * (0.86 - 0.36 * dx - 0.38 * dy))
                gloss *= gloss; gloss *= gloss; gloss *= gloss
                let spec = (gloss * 10.0 + max(0.0, key - 0.52) * 14.0) * gain * Double(alpha) / 255.0
                let alphaD = Double(alpha)
                let rr = UInt32(max(0.0, min(alphaD, Double((value >> 16) & 255) * light + spec)))
                let gg = UInt32(max(0.0, min(alphaD, Double((value >> 8) & 255) * light + spec)))
                let bb = UInt32(max(0.0, min(alphaD, Double(value & 255) * (0.04 + 0.96 * light) + spec)))
                pixels[at] = (alpha << 24) | (rr << 16) | (gg << 8) | bb
            }
        }

        let coating = PixelBuffer(width: w, height: h)
        pixels.withUnsafeBufferPointer { src in
            _ = memcpy(coating.pixels, src.baseAddress!, totalPixels * 4)
        }
        let img = coating.makeCGImage()
        p.coating = coating
        p.coatingImage = img
        return img
    }
}
