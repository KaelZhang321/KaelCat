import Foundation
import AppKit
import CoreGraphics
import ImageIO
import QuartzCore

/// Procedural cursor toys artwork, custom PNG/ICO/CUR importer, `NSCursor` builder,
/// SIP-safe desktop `FloatingToyCursorWindow`, and click-through `LaserOverlay`.
/// 1:1 port of `CursorToys.cs` to macOS CoreGraphics + AppKit.
enum CursorToys {
    static let defaultId = 0
    static let laser = 1
    static let fish = 2
    static let yarn = 3
    static let feather = 4
    static let mouse = 5
    static let custom = 6
    static let count = 7

    private static let sync = NSLock()
    private static var applied = false
    private static var currentId = defaultId
    private static var currentCustomPath = ""
    private static var sharedFloatingWindow: FloatingToyCursorWindow?

    static var isActive: Bool {
        sync.lock()
        defer { sync.unlock() }
        return applied
    }

    static var activeToyId: Int {
        sync.lock()
        defer { sync.unlock() }
        return applied ? currentId : defaultId
    }

    /// Logical cursor size (clamped to `32...96`, honoring macOS Universal Access cursor scale).
    static func getCursorSize() -> Int {
        var scale = 1.0
        if let ua = UserDefaults(suiteName: "com.apple.universalaccess"),
           let val = ua.object(forKey: "mouseDriverCursorSize") as? Double,
           val > 0.5 {
            scale = val
        }
        let sz = Int(round(32.0 * scale))
        return max(32, min(96, sz))
    }

    /// Restores default desktop cursor state and hides any active floating toy cursor overlay.
    static func restore() {
        sync.lock()
        let wasApplied = applied
        applied = false
        currentId = defaultId
        let win = sharedFloatingWindow
        sync.unlock()

        guard wasApplied || win != nil else { return }
        if Thread.isMainThread {
            win?.hide()
        } else {
            DispatchQueue.main.async {
                win?.hide()
            }
        }
    }

    /// Activates a toy cursor on desktop via SIP-safe `FloatingToyCursorWindow` (no-op returning `true` in `testMode`).
    @discardableResult
    static func apply(toyId: Int, customPath: String, testMode: Bool, hideFromCapture: Bool = false) -> Bool {
        if testMode { return true }

        if toyId <= defaultId || toyId >= count {
            restore()
            return true
        }

        if toyId == custom {
            if customPath.isEmpty || !FileManager.default.fileExists(atPath: customPath) {
                restore()
                return false
            }
            guard loadCustomBitmap(path: customPath, size: getCursorSize()) != nil else {
                restore()
                return false
            }
        }

        sync.lock()
        applied = true
        currentId = toyId
        currentCustomPath = customPath
        sync.unlock()

        let configureWork = {
            let win: FloatingToyCursorWindow
            if let existing = sharedFloatingWindow {
                win = existing
            } else {
                win = FloatingToyCursorWindow()
                sharedFloatingWindow = win
            }
            win.configure(toyId: toyId, customPath: customPath, hideFromCapture: hideFromCapture)
        }

        if Thread.isMainThread {
            configureWork()
        } else {
            DispatchQueue.main.async(execute: configureWork)
        }
        return true
    }

    /// Updates the shared floating toy cursor window position (called from main desktop loop).
    /// `cursorPos` is in global top-left screen points.
    static func updateFloatingCursor(at cursorPos: CGPoint, enabled: Bool, hideFromCapture: Bool) {
        assert(Thread.isMainThread)
        sync.lock()
        let isApplied = applied
        let toy = currentId
        let path = currentCustomPath
        sync.unlock()

        if !enabled || !isApplied || toy <= defaultId || toy >= count {
            sharedFloatingWindow?.hide()
            return
        }
        if sharedFloatingWindow == nil {
            let win = FloatingToyCursorWindow()
            win.configure(toyId: toy, customPath: path, hideFromCapture: hideFromCapture)
            sharedFloatingWindow = win
        }
        sharedFloatingWindow?.update(cursorPos: cursorPos, enabled: true, hideFromCapture: hideFromCapture)
    }

    // MARK: - Custom Image Loading (.png / .ico / .cur / any ImageIO format)

    /// Loads a custom cursor image (PNG, ICO, CUR, etc.) fitted cleanly into a `size x size` `PixelBuffer`.
    static func loadCustomBitmap(path: String, size: Int) -> PixelBuffer? {
        guard !path.isEmpty, FileManager.default.fileExists(atPath: path) else {
            return nil
        }
        let targetSize = max(1, size)
        let url = URL(fileURLWithPath: path)

        if let cg = loadBestCGImage(from: url, targetSize: targetSize) {
            return fitToSquare(cg, size: targetSize)
        }
        if let nsImg = NSImage(contentsOfFile: path),
           let cg = nsImg.cgImage(forProposedRect: nil, context: nil, hints: nil) {
            return fitToSquare(cg, size: targetSize)
        }
        return nil
    }

    private static func loadBestCGImage(from url: URL, targetSize: Int) -> CGImage? {
        guard let src = CGImageSourceCreateWithURL(url as CFURL, nil) else {
            return nil
        }
        let count = CGImageSourceGetCount(src)
        guard count > 0 else { return nil }
        if count == 1 {
            return CGImageSourceCreateImageAtIndex(src, 0, nil)
        }
        // For multi-resolution .ico / .cur files, pick the entry closest to (preferring >=) targetSize.
        var bestIndex = 0
        var bestScore = Int.max
        for i in 0..<count {
            guard let props = CGImageSourceCopyPropertiesAtIndex(src, i, nil) as? [CFString: Any],
                  let w = props[kCGImagePropertyPixelWidth] as? Int,
                  let h = props[kCGImagePropertyPixelHeight] as? Int else {
                continue
            }
            let dim = max(w, h)
            let diff = dim >= targetSize ? (dim - targetSize) : (targetSize - dim) + 1000
            if diff < bestScore {
                bestScore = diff
                bestIndex = i
            }
        }
        return CGImageSourceCreateImageAtIndex(src, bestIndex, nil)
    }

    private static func fitToSquare(_ src: CGImage, size: Int) -> PixelBuffer {
        let dst = PixelBuffer(width: size, height: size)
        let s = CGFloat(size)
        let pad = s * 0.04
        let avail = s - pad * 2.0
        let sw = max(1.0, CGFloat(src.width))
        let sh = max(1.0, CGFloat(src.height))
        let scale = min(avail / sw, avail / sh)
        let dw = sw * scale
        let dh = sh * scale
        let rect = CGRect(x: (s - dw) * 0.5, y: (s - dh) * 0.5, width: dw, height: dh)
        dst.context.interpolationQuality = .high
        dst.context.drawImageTopLeft(src, in: rect)
        return dst
    }

    /// Reads an embedded Windows `.cur` hotspot if present, scaled to `targetSize`.
    private static func readCurHotspot(path: String, targetSize: Int) -> (x: Int, y: Int)? {
        guard path.lowercased().hasSuffix(".cur"),
              let data = try? Data(contentsOf: URL(fileURLWithPath: path)),
              data.count >= 22 else {
            return nil
        }
        let bytes = [UInt8](data)
        let reserved = UInt16(bytes[0]) | (UInt16(bytes[1]) << 8)
        let type = UInt16(bytes[2]) | (UInt16(bytes[3]) << 8)
        let imgCount = Int(UInt16(bytes[4]) | (UInt16(bytes[5]) << 8))
        guard reserved == 0, type == 2, imgCount >= 1 else { return nil }

        // Pick entry matching targetSize best (each ICONDIRENTRY is 16 bytes starting at offset 6).
        var bestEntry = -1
        var bestScore = Int.max
        for i in 0..<imgCount {
            let off = 6 + i * 16
            guard off + 16 <= bytes.count else { break }
            let rawW = Int(bytes[off])
            let rawH = Int(bytes[off + 1])
            let w = rawW == 0 ? 256 : rawW
            let h = rawH == 0 ? 256 : rawH
            let dim = max(w, h)
            let score = dim >= targetSize ? (dim - targetSize) : (targetSize - dim) + 1000
            if score < bestScore {
                bestScore = score
                bestEntry = i
            }
        }
        guard bestEntry >= 0 else { return nil }
        let off = 6 + bestEntry * 16
        let w = bytes[off] == 0 ? 256 : Int(bytes[off])
        let h = bytes[off + 1] == 0 ? 256 : Int(bytes[off + 1])
        let hx = Int(UInt16(bytes[off + 4]) | (UInt16(bytes[off + 5]) << 8))
        let hy = Int(UInt16(bytes[off + 6]) | (UInt16(bytes[off + 7]) << 8))

        let pad = Double(targetSize) * 0.04
        let avail = Double(targetSize) - pad * 2.0
        let scale = min(avail / Double(max(1, w)), avail / Double(max(1, h)))
        let ox = (Double(targetSize) - Double(w) * scale) * 0.5
        let oy = (Double(targetSize) - Double(h) * scale) * 0.5
        let sx = max(0, min(targetSize - 1, Int(round(ox + Double(hx) * scale))))
        let sy = max(0, min(targetSize - 1, Int(round(oy + Double(hy) * scale))))
        return (sx, sy)
    }

    /// Finds the top-left-most opaque pixel (`alpha > 140`) as cursor hotspot (1:1 port of `DetectHotspot`).
    static func detectHotspot(_ bmp: PixelBuffer) -> (x: Int, y: Int) {
        let w = bmp.width
        let h = bmp.height
        var bestDist = Int.max
        var bx = 2
        var by = 2
        for y in 0..<h {
            let rowBase = y * w
            for x in 0..<w {
                let a = Int((bmp.pixels[rowBase + x] >> 24) & 0xFF)
                if a > 140 {
                    let d = x + y
                    if d < bestDist {
                        bestDist = d
                        bx = x
                        by = y
                    }
                }
            }
        }
        if bestDist == Int.max {
            return (w / 2, h / 2)
        }
        return (min(w - 1, max(0, bx)), min(h - 1, max(0, by)))
    }

    // MARK: - Rendering API (Cursor Bitmaps, Previews, NSCursor)

    /// Computes procedural cursor hotspot in pixel coordinates for built-in toys (`0...5`).
    static func hotspotForToy(_ toyId: Int, size: Int) -> (x: Int, y: Int) {
        let ds = Double(size)
        switch toyId {
        case laser:
            return (size / 2, size / 2)
        case yarn:
            let p = max(2, Int(round(ds * 0.22)))
            return (p, p)
        case fish, feather:
            let p = max(2, Int(round(ds * 0.18)))
            return (p, p)
        case mouse:
            let p = max(2, Int(round(ds * 0.16)))
            return (p, p)
        default:
            return (max(1, Int(round(ds * 0.14))), max(1, Int(round(ds * 0.10))))
        }
    }

    /// Renders a cursor toy into a `size x size` `PixelBuffer` along with its `(hotX, hotY)` pixel hotspot.
    static func renderCursorBitmap(toyId: Int, size: Int, customPath: String = "") -> (buffer: PixelBuffer, hotX: Int, hotY: Int)? {
        let s = max(1, size)
        if toyId == custom {
            guard let bmp = loadCustomBitmap(path: customPath, size: s) else {
                return nil
            }
            let hot = readCurHotspot(path: customPath, targetSize: s) ?? detectHotspot(bmp)
            return (bmp, hot.x, hot.y)
        }
        let bmp = PixelBuffer(width: s, height: s)
        drawToyIcon(
            in: bmp.context,
            rect: CGRect(x: 0, y: 0, width: CGFloat(s), height: CGFloat(s)),
            toyId: toyId,
            darkBg: false,
            customThumb: nil,
            forCursor: true
        )
        let hot = hotspotForToy(toyId, size: s)
        return (bmp, hot.x, hot.y)
    }

    /// Renders a preview `PixelBuffer` for Studio cursor cards (supports both built-in toys and custom images).
    static func renderPreview(toyId: Int, customPath: String, size: Int, darkBg: Bool = false) -> PixelBuffer? {
        let s = max(1, size)
        let bmp = PixelBuffer(width: s, height: s)
        let customThumb: PixelBuffer? = (toyId == custom && !customPath.isEmpty)
            ? loadCustomBitmap(path: customPath, size: s)
            : nil
        drawToyIcon(
            in: bmp.context,
            rect: CGRect(x: 0, y: 0, width: CGFloat(s), height: CGFloat(s)),
            toyId: toyId,
            darkBg: darkBg,
            customThumb: customThumb,
            forCursor: false
        )
        return bmp
    }

    /// Builds a crisp Retina (2x) `NSCursor` for use inside Studio's preview stage.
    /// Returns `nil` for `defaultId` or when a custom path cannot be loaded.
    static func makeNSCursor(toyId: Int, customPath: String, pointSize: Int? = nil) -> NSCursor? {
        if toyId <= defaultId || toyId >= count {
            return nil
        }
        let ptSize = max(16, min(96, pointSize ?? getCursorSize()))
        let pixelSize = ptSize * 2
        guard let rendered = renderCursorBitmap(toyId: toyId, size: pixelSize, customPath: customPath),
              let cg = rendered.buffer.makeCGImage() else {
            return nil
        }
        let img = NSImage(cgImage: cg, size: NSSize(width: ptSize, height: ptSize))
        let hotPoint = NSPoint(
            x: CGFloat(rendered.hotX) * 0.5,
            y: CGFloat(rendered.hotY) * 0.5
        )
        return NSCursor(image: img, hotSpot: hotPoint)
    }

    // MARK: - Shared Procedural Vector Artwork (1:1 port of CursorToys.cs)

    /// Shared crisp vector artwork rendered both as real cursors and as Studio preview icons.
    static func drawToyIcon(
        in ctx: CGContext,
        rect r: CGRect,
        toyId: Int,
        darkBg: Bool,
        customThumb: PixelBuffer?,
        forCursor: Bool = false
    ) {
        let s = min(r.width, r.height)
        let ox = r.minX + (r.width - s) * 0.5
        let oy = r.minY + (r.height - s) * 0.5

        ctx.saveGState()
        ctx.translateBy(x: ox, y: oy)
        ctx.scaleBy(x: s / 32.0, y: s / 32.0)

        switch toyId {
        case defaultId:
            drawArrowIcon(ctx)
        case laser:
            drawLaserIcon(ctx, forCursor: forCursor)
        case fish:
            drawFishIcon(ctx)
        case yarn:
            drawYarnIcon(ctx)
        case feather:
            drawFeatherIcon(ctx)
        case mouse:
            drawMouseIcon(ctx)
        case custom:
            if let thumb = customThumb, let cg = thumb.makeCGImage() {
                ctx.drawImageTopLeft(cg, in: CGRect(x: 2.0, y: 2.0, width: 28.0, height: 28.0))
            } else {
                drawCustomPlaceholderIcon(ctx, darkBg: darkBg)
            }
        default:
            break
        }

        ctx.restoreGState()
    }

    private static func drawArrowIcon(_ ctx: CGContext) {
        let arrow: [CGPoint] = [
            CGPoint(x: 5.5, y: 3.5),
            CGPoint(x: 5.5, y: 25.5),
            CGPoint(x: 10.8, y: 20.6),
            CGPoint(x: 14.8, y: 28.4),
            CGPoint(x: 18.0, y: 26.8),
            CGPoint(x: 14.0, y: 19.0),
            CGPoint(x: 21.4, y: 18.6)
        ]

        // Soft drop shadow
        let shadowPts = arrow.map { CGPoint(x: $0.x + 1.1, y: $0.y + 1.4) }
        ctx.setFillColor(ARGBColor(a: 42, r: 20, g: 18, b: 16).cgColor)
        ctx.addLines(between: shadowPts)
        ctx.closePath()
        ctx.fillPath()

        // Crisp white body with dark outline
        ctx.setFillColor(ARGBColor.white.cgColor)
        ctx.addLines(between: arrow)
        ctx.closePath()
        ctx.fillPath()

        ctx.setStrokeColor(ARGBColor(r: 34, g: 30, b: 34).cgColor)
        ctx.setLineWidth(1.85)
        ctx.setLineJoin(.round)
        ctx.addLines(between: arrow)
        ctx.closePath()
        ctx.strokePath()
    }

    private static func drawLaserIcon(_ ctx: CGContext, forCursor: Bool) {
        // Multi-layered ruby laser dot with soft outer halo & bright hot core
        let haloRect = CGRect(x: 1.0, y: 1.0, width: 30.0, height: 30.0)
        let centerColor = ARGBColor(a: forCursor ? 210 : 185, r: 255, g: 36, b: 48).cgColor
        let surroundColor = ARGBColor(a: 0, r: 255, g: 24, b: 38).cgColor
        if let grad = CGGradient(
            colorsSpace: PixelBuffer.colorSpace,
            colors: [centerColor, centerColor, surroundColor] as CFArray,
            locations: [0.0, 0.28, 1.0]
        ) {
            ctx.saveGState()
            ctx.addEllipse(in: haloRect)
            ctx.clip()
            ctx.drawRadialGradient(
                grad,
                startCenter: CGPoint(x: 16.0, y: 16.0),
                startRadius: 0.0,
                endCenter: CGPoint(x: 16.0, y: 16.0),
                endRadius: 15.0,
                options: []
            )
            ctx.restoreGState()
        }

        ctx.setFillColor(ARGBColor(a: 242, r: 255, g: 42, b: 52).cgColor)
        ctx.fillEllipse(in: CGRect(x: 10.2, y: 10.2, width: 11.6, height: 11.6))

        ctx.setStrokeColor(ARGBColor(a: 145, r: 255, g: 196, b: 202).cgColor)
        ctx.setLineWidth(1.0)
        ctx.strokeEllipse(in: CGRect(x: 10.8, y: 10.8, width: 10.4, height: 10.4))

        ctx.setFillColor(ARGBColor(a: 255, r: 255, g: 246, b: 246).cgColor)
        ctx.fillEllipse(in: CGRect(x: 13.0, y: 13.0, width: 6.0, height: 6.0))
    }

    private static func drawFishIcon(_ ctx: CGContext) {
        // Diagonal golden dried fish (Niboshi), mouth pointing cleanly to top-left (3,3)
        ctx.saveGState()
        ctx.translateBy(x: 16.0, y: 16.0)
        ctx.rotate(by: 45.0 * .pi / 180.0)

        let tFill = ARGBColor(r: 228, g: 154, b: 68).cgColor
        let outlineColor = ARGBColor(r: 72, g: 38, b: 16).cgColor

        // Forked tail fin on the right (+X)
        let tail: [CGPoint] = [
            CGPoint(x: 6.5, y: 0.0),
            CGPoint(x: 14.5, y: -5.8),
            CGPoint(x: 12.2, y: 0.0),
            CGPoint(x: 14.5, y: 5.8)
        ]
        ctx.setFillColor(tFill)
        ctx.addLines(between: tail)
        ctx.closePath()
        ctx.fillPath()

        ctx.setStrokeColor(outlineColor)
        ctx.setLineWidth(1.75)
        ctx.setLineJoin(.round)
        ctx.addLines(between: tail)
        ctx.closePath()
        ctx.strokePath()

        // Dorsal fin
        let fin = CGMutablePath()
        fin.move(to: CGPoint(x: -2.0, y: -4.5))
        fin.addCurve(
            to: CGPoint(x: 5.5, y: -3.8),
            control1: CGPoint(x: 1.5, y: -8.8),
            control2: CGPoint(x: 5.2, y: -7.8)
        )
        fin.closeSubpath()
        ctx.setFillColor(tFill)
        ctx.addPath(fin)
        ctx.fillPath()
        ctx.setStrokeColor(outlineColor)
        ctx.setLineWidth(1.75)
        ctx.setLineJoin(.round)
        ctx.addPath(fin)
        ctx.strokePath()

        // Plump tapered fish body pointing left (-14.5, 0)
        let body = CGMutablePath()
        body.move(to: CGPoint(x: -14.5, y: 0.0))
        body.addCurve(
            to: CGPoint(x: 8.8, y: 0.0),
            control1: CGPoint(x: -9.5, y: -7.2),
            control2: CGPoint(x: 3.0, y: -6.5)
        )
        body.addCurve(
            to: CGPoint(x: -14.5, y: 0.0),
            control1: CGPoint(x: 3.0, y: 6.5),
            control2: CGPoint(x: -9.5, y: 7.2)
        )
        body.closeSubpath()

        fillLinearGradient(
            in: ctx,
            path: body,
            bounds: CGRect(x: -15.0, y: -7.0, width: 25.0, height: 14.0),
            color1: ARGBColor(r: 255, g: 224, b: 140),
            color2: ARGBColor(r: 204, g: 118, b: 42),
            angleDeg: 90.0
        )

        // Crisp roasted belly highlight
        ctx.setFillColor(ARGBColor(a: 145, r: 255, g: 245, b: 212).cgColor)
        ctx.fillEllipse(in: CGRect(x: -9.5, y: -3.5, width: 12.0, height: 3.6))

        // Roasted grill marks
        ctx.setStrokeColor(ARGBColor(a: 135, r: 134, g: 66, b: 22).cgColor)
        ctx.setLineWidth(1.25)
        ctx.setLineCap(.round)
        strokeArc(ctx, x: -4.2, y: -3.8, w: 3.4, h: 7.6, startDeg: 250.0, sweepDeg: 140.0)
        strokeArc(ctx, x: -0.2, y: -3.4, w: 3.2, h: 6.8, startDeg: 250.0, sweepDeg: 140.0)
        strokeArc(ctx, x: 3.4, y: -2.6, w: 2.6, h: 5.2, startDeg: 250.0, sweepDeg: 140.0)

        // Body outline
        ctx.setStrokeColor(outlineColor)
        ctx.setLineWidth(1.75)
        ctx.setLineJoin(.round)
        ctx.addPath(body)
        ctx.strokePath()

        // Cute gill curve & shiny eye
        ctx.setStrokeColor(ARGBColor(a: 145, r: 86, g: 44, b: 18).cgColor)
        ctx.setLineWidth(1.3)
        ctx.setLineCap(.round)
        strokeArc(ctx, x: -7.8, y: -3.4, w: 3.8, h: 6.8, startDeg: 290.0, sweepDeg: 140.0)

        ctx.setFillColor(ARGBColor(r: 36, g: 24, b: 18).cgColor)
        ctx.fillEllipse(in: CGRect(x: -10.8, y: -2.5, width: 3.1, height: 3.1))

        ctx.setFillColor(ARGBColor.white.cgColor)
        ctx.fillEllipse(in: CGRect(x: -10.3, y: -2.1, width: 1.2, height: 1.2))

        ctx.restoreGState()
    }

    private static func drawYarnIcon(_ ctx: CGContext) {
        // Cute dangling thread tail at bottom-right
        ctx.setStrokeColor(ARGBColor(r: 218, g: 72, b: 122).cgColor)
        ctx.setLineWidth(2.1)
        ctx.setLineCap(.round)
        ctx.beginPath()
        ctx.move(to: CGPoint(x: 21.5, y: 22.5))
        ctx.addCurve(
            to: CGPoint(x: 29.2, y: 28.4),
            control1: CGPoint(x: 26.8, y: 24.0),
            control2: CGPoint(x: 23.2, y: 28.8)
        )
        ctx.strokePath()

        // Main plump pink yarn ball positioned toward top-left for snappy click feel
        let ball = CGRect(x: 4.2, y: 4.2, width: 21.2, height: 21.2)
        let ballPath = CGPath(ellipseIn: ball, transform: nil)
        fillLinearGradient(
            in: ctx,
            path: ballPath,
            bounds: ball,
            color1: ARGBColor(r: 255, g: 158, b: 192),
            color2: ARGBColor(r: 222, g: 72, b: 124),
            angleDeg: 135.0
        )

        ctx.saveGState()
        ctx.addPath(ballPath)
        ctx.clip()

        let arcHiColor = ARGBColor(a: 185, r: 255, g: 218, b: 232).cgColor
        let arcLoColor = ARGBColor(a: 145, r: 162, g: 34, b: 82).cgColor
        ctx.setLineCap(.round)

        // Woven criss-cross yarn strand arcs
        ctx.setStrokeColor(arcLoColor); ctx.setLineWidth(1.45)
        strokeArc(ctx, x: 2.0, y: 8.0, w: 19.0, h: 14.0, startDeg: 195.0, sweepDeg: 150.0)
        ctx.setStrokeColor(arcHiColor); ctx.setLineWidth(1.55)
        strokeArc(ctx, x: 2.0, y: 6.4, w: 19.0, h: 14.0, startDeg: 195.0, sweepDeg: 150.0)

        ctx.setStrokeColor(arcLoColor); ctx.setLineWidth(1.45)
        strokeArc(ctx, x: 6.0, y: 13.0, w: 20.0, h: 14.0, startDeg: 195.0, sweepDeg: 145.0)
        ctx.setStrokeColor(arcHiColor); ctx.setLineWidth(1.55)
        strokeArc(ctx, x: 6.0, y: 11.4, w: 20.0, h: 14.0, startDeg: 195.0, sweepDeg: 145.0)

        ctx.setStrokeColor(arcLoColor); ctx.setLineWidth(1.45)
        strokeArc(ctx, x: 10.0, y: 1.0, w: 14.0, h: 22.0, startDeg: 105.0, sweepDeg: 145.0)
        ctx.setStrokeColor(arcHiColor); ctx.setLineWidth(1.55)
        strokeArc(ctx, x: 11.6, y: 1.0, w: 14.0, h: 22.0, startDeg: 105.0, sweepDeg: 145.0)

        ctx.setStrokeColor(arcLoColor); ctx.setLineWidth(1.45)
        strokeArc(ctx, x: 4.0, y: 1.0, w: 14.0, h: 22.0, startDeg: 110.0, sweepDeg: 140.0)

        // Soft top-left highlight
        ctx.setFillColor(ARGBColor(a: 120, r: 255, g: 250, b: 252).cgColor)
        ctx.fillEllipse(in: CGRect(x: 7.6, y: 6.8, width: 6.2, height: 4.2))

        ctx.restoreGState()

        ctx.setStrokeColor(ARGBColor(r: 92, g: 26, b: 54).cgColor)
        ctx.setLineWidth(1.75)
        ctx.addPath(ballPath)
        ctx.strokePath()
    }

    private static func drawFeatherIcon(_ ctx: CGContext) {
        // Graceful diagonal teasing feather pointing cleanly to top-left (2,2)
        ctx.saveGState()
        ctx.translateBy(x: 16.0, y: 16.0)
        ctx.rotate(by: 45.0 * .pi / 180.0)

        let plume = CGMutablePath()
        plume.move(to: CGPoint(x: -14.5, y: 0.0))
        plume.addCurve(
            to: CGPoint(x: 2.0, y: -5.8),
            control1: CGPoint(x: -9.5, y: -6.2),
            control2: CGPoint(x: -3.0, y: -7.2)
        )
        plume.addLine(to: CGPoint(x: 0.5, y: -3.2))
        plume.addLine(to: CGPoint(x: 4.2, y: -5.4))
        plume.addCurve(
            to: CGPoint(x: 11.5, y: 0.0),
            control1: CGPoint(x: 8.8, y: -4.6),
            control2: CGPoint(x: 11.2, y: -2.2)
        )
        plume.addCurve(
            to: CGPoint(x: -0.5, y: 6.2),
            control1: CGPoint(x: 10.5, y: 3.8),
            control2: CGPoint(x: 5.5, y: 6.2)
        )
        plume.addLine(to: CGPoint(x: 0.6, y: 3.5))
        plume.addLine(to: CGPoint(x: -3.2, y: 6.0))
        plume.addCurve(
            to: CGPoint(x: -14.5, y: 0.0),
            control1: CGPoint(x: -8.8, y: 5.6),
            control2: CGPoint(x: -12.5, y: 2.8)
        )
        plume.closeSubpath()

        fillLinearGradient(
            in: ctx,
            path: plume,
            bounds: CGRect(x: -15.0, y: -7.0, width: 28.0, height: 14.0),
            color1: ARGBColor(r: 88, g: 224, b: 198),
            color2: ARGBColor(r: 255, g: 134, b: 102),
            angleDeg: 18.0
        )

        ctx.setStrokeColor(ARGBColor(r: 44, g: 58, b: 66).cgColor)
        ctx.setLineWidth(1.7)
        ctx.setLineJoin(.round)
        ctx.addPath(plume)
        ctx.strokePath()

        // White quill shaft extending to tiny teaser wand handle at bottom-right
        ctx.setStrokeColor(ARGBColor(a: 245, r: 255, g: 252, b: 246).cgColor)
        ctx.setLineWidth(1.8)
        ctx.setLineCap(.round)
        ctx.beginPath()
        ctx.move(to: CGPoint(x: -11.5, y: 0.0))
        ctx.addLine(to: CGPoint(x: 14.5, y: 0.0))
        ctx.strokePath()

        ctx.setFillColor(ARGBColor(r: 255, g: 246, b: 226).cgColor)
        ctx.fillEllipse(in: CGRect(x: -14.8, y: -1.6, width: 3.2, height: 3.2))

        ctx.restoreGState()
    }

    private static func drawMouseIcon(_ ctx: CGContext) {
        // Adorable diagonal plush toy mouse pointing cleanly to top-left (nose at ~3,3)
        ctx.saveGState()
        ctx.translateBy(x: 15.5, y: 15.5)
        ctx.rotate(by: 45.0 * .pi / 180.0)

        // Curled pink string tail at bottom-right
        ctx.setStrokeColor(ARGBColor(r: 240, g: 140, b: 166).cgColor)
        ctx.setLineWidth(1.85)
        ctx.setLineCap(.round)
        ctx.beginPath()
        ctx.move(to: CGPoint(x: 8.2, y: 0.5))
        ctx.addCurve(
            to: CGPoint(x: 14.0, y: 3.6),
            control1: CGPoint(x: 12.6, y: -1.2),
            control2: CGPoint(x: 11.4, y: 5.4)
        )
        ctx.strokePath()

        let outlineColor = ARGBColor(r: 52, g: 56, b: 68).cgColor

        // Plump pear-shaped mouse body pointing left (-13.2, 0)
        let body = CGMutablePath()
        body.move(to: CGPoint(x: -13.2, y: 0.0))
        body.addCurve(
            to: CGPoint(x: 8.2, y: -4.6),
            control1: CGPoint(x: -8.5, y: -5.8),
            control2: CGPoint(x: 2.5, y: -8.2)
        )
        body.addCurve(
            to: CGPoint(x: 8.2, y: 4.6),
            control1: CGPoint(x: 11.4, y: -2.5),
            control2: CGPoint(x: 11.4, y: 2.5)
        )
        body.addCurve(
            to: CGPoint(x: -13.2, y: 0.0),
            control1: CGPoint(x: 2.5, y: 8.2),
            control2: CGPoint(x: -8.5, y: 5.8)
        )
        body.closeSubpath()

        fillLinearGradient(
            in: ctx,
            path: body,
            bounds: CGRect(x: -14.0, y: -8.0, width: 26.0, height: 16.0),
            color1: ARGBColor(r: 228, g: 232, b: 240),
            color2: ARGBColor(r: 148, g: 156, b: 172),
            angleDeg: 90.0
        )

        // Soft dorsal highlight
        ctx.setFillColor(ARGBColor(a: 125, r: 255, g: 255, b: 255).cgColor)
        ctx.fillEllipse(in: CGRect(x: -4.5, y: -4.5, width: 9.8, height: 4.2))

        ctx.setStrokeColor(outlineColor)
        ctx.setLineWidth(1.7)
        ctx.setLineJoin(.round)
        ctx.addPath(body)
        ctx.strokePath()

        // Two round ears with sweet pink insides
        let earOuter = ARGBColor(r: 182, g: 188, b: 202).cgColor
        let earPink = ARGBColor(r: 250, g: 166, b: 188).cgColor

        // Top ear
        let topEar = CGRect(x: -5.6, y: -9.2, width: 6.2, height: 6.2)
        ctx.setFillColor(earOuter); ctx.fillEllipse(in: topEar)
        ctx.setFillColor(earPink); ctx.fillEllipse(in: CGRect(x: -4.3, y: -7.9, width: 3.6, height: 3.6))
        ctx.setStrokeColor(outlineColor); ctx.setLineWidth(1.7); ctx.strokeEllipse(in: topEar)

        // Bottom ear
        let botEar = CGRect(x: -5.6, y: 3.0, width: 6.2, height: 6.2)
        ctx.setFillColor(earOuter); ctx.fillEllipse(in: botEar)
        ctx.setFillColor(earPink); ctx.fillEllipse(in: CGRect(x: -4.3, y: 4.3, width: 3.6, height: 3.6))
        ctx.setStrokeColor(outlineColor); ctx.setLineWidth(1.7); ctx.strokeEllipse(in: botEar)

        // Tiny shiny bead eyes
        ctx.setFillColor(ARGBColor(r: 30, g: 30, b: 38).cgColor)
        ctx.fillEllipse(in: CGRect(x: -9.2, y: -2.8, width: 2.2, height: 2.2))
        ctx.fillEllipse(in: CGRect(x: -9.2, y: 0.8, width: 2.2, height: 2.2))

        // Cute pink button nose right at the pointer tip
        ctx.setFillColor(ARGBColor(r: 246, g: 118, b: 146).cgColor)
        ctx.fillEllipse(in: CGRect(x: -14.4, y: -1.6, width: 3.2, height: 3.2))

        ctx.restoreGState()
    }

    private static func drawCustomPlaceholderIcon(_ ctx: CGContext, darkBg: Bool) {
        let stroke = darkBg
            ? ARGBColor(r: 180, g: 186, b: 204)
            : ARGBColor(r: 124, g: 116, b: 108)

        let rr = CGContext.roundedRectPath(CGRect(x: 4.0, y: 4.0, width: 24.0, height: 24.0), radius: 6.0)
        ctx.saveGState()
        ctx.setStrokeColor(stroke.cgColor)
        ctx.setLineWidth(1.8)
        ctx.setLineDash(phase: 0, lengths: [5.4, 2.2])
        ctx.addPath(rr)
        ctx.strokePath()
        ctx.restoreGState()

        ctx.setStrokeColor(ARGBColor(r: 232, g: 114, b: 42).cgColor)
        ctx.setLineWidth(2.3)
        ctx.setLineCap(.round)
        ctx.beginPath()
        ctx.move(to: CGPoint(x: 16.0, y: 10.5))
        ctx.addLine(to: CGPoint(x: 16.0, y: 21.5))
        ctx.move(to: CGPoint(x: 10.5, y: 16.0))
        ctx.addLine(to: CGPoint(x: 21.5, y: 16.0))
        ctx.strokePath()
    }

    // MARK: - CoreGraphics GDI+ Geometry Helpers

    /// Exact equivalent of GDI+ `LinearGradientBrush(rect, color1, color2, angleDeg)` filled into `path`.
    private static func fillLinearGradient(
        in ctx: CGContext,
        path: CGPath,
        bounds: CGRect,
        color1: ARGBColor,
        color2: ARGBColor,
        angleDeg: CGFloat
    ) {
        guard let grad = CGGradient(
            colorsSpace: PixelBuffer.colorSpace,
            colors: [color1.cgColor, color2.cgColor] as CFArray,
            locations: [0.0, 1.0]
        ) else { return }

        let rad = angleDeg * .pi / 180.0
        let dx = cos(rad)
        let dy = sin(rad)
        let hw = bounds.width * 0.5
        let hh = bounds.height * 0.5
        let proj = hw * abs(dx) + hh * abs(dy)
        let cx = bounds.midX
        let cy = bounds.midY
        let start = CGPoint(x: cx - dx * proj, y: cy - dy * proj)
        let end = CGPoint(x: cx + dx * proj, y: cy + dy * proj)

        ctx.saveGState()
        ctx.addPath(path)
        ctx.clip()
        ctx.drawLinearGradient(
            grad,
            start: start,
            end: end,
            options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
        )
        ctx.restoreGState()
    }

    /// Exact equivalent of GDI+ `Graphics.DrawArc(pen, x, y, w, h, startDeg, sweepDeg)` in top-left coords.
    private static func strokeArc(
        _ ctx: CGContext,
        x: CGFloat, y: CGFloat, w: CGFloat, h: CGFloat,
        startDeg: CGFloat, sweepDeg: CGFloat
    ) {
        let rx = w * 0.5
        let ry = h * 0.5
        guard rx > 0, ry > 0 else { return }
        let cx = x + rx
        let cy = y + ry
        let startRad = startDeg * .pi / 180.0
        let deltaRad = sweepDeg * .pi / 180.0

        let transform = CGAffineTransform(translationX: cx, y: cy).scaledBy(x: rx, y: ry)
        let path = CGMutablePath()
        path.addRelativeArc(
            center: .zero,
            radius: 1.0,
            startAngle: startRad,
            delta: deltaRad,
            transform: transform
        )
        ctx.addPath(path)
        ctx.strokePath()
    }

    // MARK: - macOS Top-Left <-> AppKit Screen Coordinate Conversion

    static func primaryScreenHeight() -> CGFloat {
        if let first = NSScreen.screens.first {
            return first.frame.height
        }
        return CGFloat(CGDisplayPixelsHigh(CGMainDisplayID()))
    }

    /// Converts a top-left global screen rect (points) to AppKit bottom-left `NSRect`.
    static func topLeftRectToAppKit(_ rect: CGRect) -> NSRect {
        let h = primaryScreenHeight()
        return NSRect(x: rect.origin.x, y: h - rect.origin.y - rect.height, width: rect.width, height: rect.height)
    }

    /// Returns the Retina `backingScaleFactor` of the screen containing `topLeftPoint`.
    static func backingScale(forTopLeftPoint pt: CGPoint) -> CGFloat {
        let h = primaryScreenHeight()
        let appKitPt = NSPoint(x: pt.x, y: h - pt.y)
        for screen in NSScreen.screens {
            if screen.frame.contains(appKitPt) {
                return max(1.0, screen.backingScaleFactor)
            }
        }
        return max(1.0, NSScreen.main?.backingScaleFactor ?? 2.0)
    }
}

// MARK: - Non-Activating Transparent Overlay Panel Base

final class PassiveOverlayPanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

// MARK: - SIP-Safe Desktop Floating Toy Cursor Window

/// Lightweight click-through topmost transparent `NSWindow` that tracks global cursor position
/// whenever a non-default toy cursor is active (macOS SIP-safe equivalent of Windows `SetSystemCursor`).
final class FloatingToyCursorWindow {
    private let panel: PassiveOverlayPanel
    private let contentLayer: CALayer
    private var toyId: Int = CursorToys.defaultId
    private var customPath: String = ""
    private var logicalSize: CGFloat = 32.0
    private var hotX: CGFloat = 0.0
    private var hotY: CGFloat = 0.0
    private var currentHide = false
    private var hasImage = false
    private var lastOrigin = CGPoint(x: -99999, y: -99999)

    init(hideFromCapture: Bool = false) {
        self.currentHide = hideFromCapture
        let p = PassiveOverlayPanel(
            contentRect: NSRect(x: -20000, y: -20000, width: 32, height: 32),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        p.isOpaque = false
        p.backgroundColor = .clear
        p.hasShadow = false
        p.ignoresMouseEvents = true
        p.level = .screenSaver
        p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        p.sharingType = hideFromCapture ? .none : .readOnly
        p.isReleasedWhenClosed = false
        p.hidesOnDeactivate = false
        p.title = "KaelCat Toy"

        let view = NSView(frame: NSRect(x: 0, y: 0, width: 32, height: 32))
        view.wantsLayer = true
        let layer = CALayer()
        layer.isOpaque = false
        layer.contentsGravity = .resize
        layer.contentsScale = 2.0
        view.layer = layer
        p.contentView = view

        self.panel = p
        self.contentLayer = layer
    }

    deinit {
        panel.orderOut(nil)
    }

    /// Updates screen-capture visibility (`NSWindow.SharingType`).
    func setCapture(_ exclude: Bool) {
        currentHide = exclude
        panel.sharingType = exclude ? .none : .readOnly
    }

    /// Configures active toy artwork (re-renders only when toyId or customPath changes).
    func configure(toyId: Int, customPath: String, hideFromCapture: Bool) {
        if currentHide != hideFromCapture {
            setCapture(hideFromCapture)
        }
        if toyId <= CursorToys.defaultId || toyId >= CursorToys.count {
            self.toyId = CursorToys.defaultId
            self.customPath = ""
            self.hasImage = false
            hide()
            return
        }
        if self.toyId == toyId && self.customPath == customPath && hasImage {
            return
        }

        let ptSize = CursorToys.getCursorSize()
        let pixelSize = ptSize * 2
        guard let rendered = CursorToys.renderCursorBitmap(toyId: toyId, size: pixelSize, customPath: customPath),
              let cg = rendered.buffer.makeCGImage() else {
            self.toyId = CursorToys.defaultId
            self.customPath = ""
            self.hasImage = false
            hide()
            return
        }

        self.toyId = toyId
        self.customPath = customPath
        self.logicalSize = CGFloat(ptSize)
        self.hotX = CGFloat(rendered.hotX) * 0.5
        self.hotY = CGFloat(rendered.hotY) * 0.5
        self.hasImage = true

        CATransaction.begin()
        CATransaction.setDisableActions(true)
        contentLayer.contentsScale = 2.0
        contentLayer.contents = cg
        contentLayer.frame = CGRect(x: 0, y: 0, width: logicalSize, height: logicalSize)
        CATransaction.commit()

        let frame = panel.frame
        if frame.width != logicalSize || frame.height != logicalSize {
            panel.setContentSize(NSSize(width: logicalSize, height: logicalSize))
        }
    }

    /// Repositions the floating toy window to track global top-left `cursorPos`, or hides when disabled.
    func update(cursorPos: CGPoint, enabled: Bool, hideFromCapture: Bool) {
        if currentHide != hideFromCapture {
            setCapture(hideFromCapture)
        }
        if !enabled || !hasImage || toyId <= CursorToys.defaultId || toyId >= CursorToys.count {
            hide()
            return
        }

        let ox = floor(cursorPos.x - hotX)
        let oy = floor(cursorPos.y - hotY)
        let topLeftRect = CGRect(x: ox, y: oy, width: logicalSize, height: logicalSize)
        let appKitRect = CursorToys.topLeftRectToAppKit(topLeftRect)

        if abs(appKitRect.origin.x - lastOrigin.x) >= 0.5 || abs(appKitRect.origin.y - lastOrigin.y) >= 0.5 {
            panel.setFrame(appKitRect, display: false)
            lastOrigin = appKitRect.origin
        }
        if !panel.isVisible {
            panel.orderFrontRegardless()
        }
    }

    func hide() {
        if panel.isVisible {
            panel.orderOut(nil)
        }
        lastOrigin = CGPoint(x: -99999, y: -99999)
    }

    func restore() {
        toyId = CursorToys.defaultId
        customPath = ""
        hasImage = false
        hide()
    }
}

// MARK: - Click-Through Laser Trail Overlay (1:1 port of LaserOverlay in CursorToys.cs)

/// Ultra-lightweight click-through transparent `NSWindow` rendering a silky crimson laser trail & pulsing halo
/// ONLY when `CursorToys.laser` + `laserTrail` are active. Costs 0% CPU when hidden or idle.
final class LaserOverlay {
    private struct TrailPt {
        var x: CGFloat
        var y: CGFloat
        var time: Double
    }

    private static let maxPts = 14
    private static let trailLife: Double = 0.20
    private static let maxBox = 380
    private static let haloGradient: CGGradient? = CGGradient(
        colorsSpace: PixelBuffer.colorSpace,
        colors: [
            ARGBColor(a: 105, r: 255, g: 32, b: 48).cgColor,
            ARGBColor(a: 0, r: 255, g: 20, b: 38).cgColor
        ] as CFArray,
        locations: [0.0, 1.0]
    )

    private var pts = [TrailPt](repeating: TrailPt(x: 0, y: 0, time: 0), count: LaserOverlay.maxPts)
    private var ptCount = 0
    /// True only while the laser cursor is actively leaving a moving trail (false when stationary).
    var isTrailActive: Bool { ptCount > 1 }

    private let panel: PassiveOverlayPanel
    private let contentLayer: CALayer
    private var surfaces: [PixelBuffer?] = [nil, nil]
    private var surfaceIdx = 0
    private var bufW = 0
    private var bufH = 0
    private var bufScale: CGFloat = 1.0
    private var lastFrame: CGRect = .null
    private var lastLayerSize: CGSize = .zero
    private var lastScale: CGFloat = 0

    private var affinityApplied = false
    private var currentHide = false
    private var lastIdlePaint: Double = -1.0

    init() {
        let p = PassiveOverlayPanel(
            contentRect: NSRect(x: -20000, y: -20000, width: 1, height: 1),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        p.isOpaque = false
        p.backgroundColor = .clear
        p.hasShadow = false
        p.ignoresMouseEvents = true
        p.level = .screenSaver
        p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        p.sharingType = .readOnly
        p.isReleasedWhenClosed = false
        p.hidesOnDeactivate = false
        p.title = "KaelCat Laser"

        let view = NSView(frame: NSRect(x: 0, y: 0, width: 1, height: 1))
        view.wantsLayer = true
        let layer = CALayer()
        layer.isOpaque = false
        layer.contentsGravity = .resize
        view.layer = layer
        p.contentView = view

        self.panel = p
        self.contentLayer = layer
    }

    deinit {
        dispose()
    }

    private func ensureSurface(widthPt w: Int, heightPt h: Int, scale: CGFloat) -> PixelBuffer {
        let pw = max(4, ((Int(ceil(CGFloat(w) * scale)) + 3) / 4) * 4)
        let ph = max(1, Int(ceil(CGFloat(h) * scale)))
        if pw != bufW || ph != bufH || abs(scale - bufScale) >= 0.01 || surfaces[0] == nil || surfaces[1] == nil {
            surfaces[0] = PixelBuffer(ioSurfaceWidth: pw, height: ph)
            surfaces[1] = PixelBuffer(ioSurfaceWidth: pw, height: ph)
            self.bufW = pw
            self.bufH = ph
            self.bufScale = scale
            self.surfaceIdx = 0
        } else {
            self.surfaceIdx ^= 1
        }
        return surfaces[surfaceIdx]!
    }

    func hideOverlay() {
        ptCount = 0
        lastIdlePaint = -1.0
        lastFrame = .null
        if panel.isVisible {
            panel.orderOut(nil)
        }
    }

    /// Sets whether the laser overlay is excluded from screen capture (`NSWindow.SharingType`).
    func setCapture(_ exclude: Bool) {
        currentHide = exclude
        panel.sharingType = exclude ? .none : .readOnly
        affinityApplied = true
    }

    /// Alias matching C# `SetCaptureHide(bool hide)`.
    func setCaptureHide(_ hide: Bool) {
        setCapture(hide)
    }

    /// Steps trail physics and repaints the crimson laser trail + pulsing ruby halo.
    /// `cursorPos` is in global top-left screen points.
    func step(cursorPos: CGPoint, time: Double, dpi: CGFloat = 1.0, enabled: Bool, hideFromCapture: Bool) {
        if !enabled {
            hideOverlay()
            return
        }

        if !affinityApplied || currentHide != hideFromCapture {
            setCapture(hideFromCapture)
        }

        let moved = ptCount == 0
            || abs(pts[ptCount - 1].x - cursorPos.x) + abs(pts[ptCount - 1].y - cursorPos.y) >= 2.0

        if moved {
            if ptCount == LaserOverlay.maxPts {
                for i in 1..<LaserOverlay.maxPts {
                    pts[i - 1] = pts[i]
                }
                ptCount = LaserOverlay.maxPts - 1
            }
            pts[ptCount] = TrailPt(x: cursorPos.x, y: cursorPos.y, time: time)
            ptCount += 1
        } else if ptCount > 0 {
            pts[ptCount - 1].time = time
        }

        // Expire old trail tail points while always keeping the live cursor point
        var keep = 0
        if ptCount > 1 {
            for i in 0..<(ptCount - 1) {
                if time - pts[i].time <= LaserOverlay.trailLife {
                    pts[keep] = pts[i]
                    keep += 1
                }
            }
        }
        if ptCount > 0 {
            pts[keep] = pts[ptCount - 1]
            keep += 1
        }
        ptCount = keep

        // Throttle gentle breathing halo repaints when stationary (~10Hz is smooth & ultra-low CPU)
        if ptCount <= 1 && lastIdlePaint > 0.0 && time - lastIdlePaint < 0.10 {
            return
        }
        if ptCount <= 1 {
            lastIdlePaint = time
        } else {
            lastIdlePaint = -1.0
        }

        // On macOS, screen coordinates are logical points (1pt = 2px on Retina).
        // Geometry stays in point-space (`geomScale = 1.0`) while the PixelBuffer renders at `renderScale`.
        let geomScale: CGFloat = 1.0
        let renderScale = max(1.0, CursorToys.backingScale(forTopLeftPoint: cursorPos), dpi > 1.0 ? dpi : 1.0)

        let pad = max(26.0, 28.0 * geomScale)
        var minX = cursorPos.x - pad
        var maxX = cursorPos.x + pad
        var minY = cursorPos.y - pad
        var maxY = cursorPos.y + pad
        for i in 0..<ptCount {
            if pts[i].x - pad < minX { minX = pts[i].x - pad }
            if pts[i].x + pad > maxX { maxX = pts[i].x + pad }
            if pts[i].y - pad < minY { minY = pts[i].y - pad }
            if pts[i].y + pad > maxY { maxY = pts[i].y + pad }
        }

        var ox = floor(minX)
        var oy = floor(minY)
        let w = min(LaserOverlay.maxBox, max(64, Int(ceil(maxX - ox))))
        let h = min(LaserOverlay.maxBox, max(64, Int(ceil(maxY - oy))))

        // Re-center box on cursor if clamped by MaxBox during ultra-fast flicks
        if maxX - minX > CGFloat(LaserOverlay.maxBox) {
            ox = floor(cursorPos.x - CGFloat(w) * 0.5)
        }
        if maxY - minY > CGFloat(LaserOverlay.maxBox) {
            oy = floor(cursorPos.y - CGFloat(h) * 0.5)
        }

        let buf = ensureSurface(widthPt: w, heightPt: h, scale: renderScale)
        buf.lockForWrite()
        buf.clear()

        let ctx = buf.context
        ctx.saveGState()
        ctx.scaleBy(x: renderScale, y: renderScale)
        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)

        // Draw silky tapered crimson laser trail
        if ptCount > 1 {
            let denom = CGFloat(max(1, ptCount - 1))
            for i in 1..<ptCount {
                let age = (time - pts[i - 1].time) / LaserOverlay.trailLife
                var fade = max(0.0, 1.0 - age)
                fade = fade * fade
                if fade <= 0.02 { continue }

                let x0 = pts[i - 1].x - ox
                let y0 = pts[i - 1].y - oy
                let x1 = pts[i].x - ox
                let y1 = pts[i].y - oy
                let prog = CGFloat(i) / denom

                let outerW = (3.2 + 7.2 * prog) * geomScale
                let coreW = (1.2 + 2.8 * prog) * geomScale

                let outerAlpha = Int(92.0 * fade * Double(prog))
                ctx.setStrokeColor(ARGBColor(a: outerAlpha, r: 255, g: 36, b: 52).cgColor)
                ctx.setLineWidth(outerW)
                ctx.beginPath()
                ctx.move(to: CGPoint(x: x0, y: y0))
                ctx.addLine(to: CGPoint(x: x1, y: y1))
                ctx.strokePath()

                let innerAlpha = Int(185.0 * fade * Double(prog))
                ctx.setStrokeColor(ARGBColor(a: innerAlpha, r: 255, g: 165, b: 175).cgColor)
                ctx.setLineWidth(coreW)
                ctx.beginPath()
                ctx.move(to: CGPoint(x: x0, y: y0))
                ctx.addLine(to: CGPoint(x: x1, y: y1))
                ctx.strokePath()
            }
        }

        // Subtle pulsing ruby halo right under the live laser dot (reusing cached CGGradient)
        let cx = cursorPos.x - ox
        let cy = cursorPos.y - oy
        let pulse = 1.0 + 0.14 * CGFloat(sin(time * 5.2))
        let haloR = 16.0 * geomScale * pulse
        if let grad = LaserOverlay.haloGradient {
            ctx.saveGState()
            ctx.addEllipse(in: CGRect(x: cx - haloR, y: cy - haloR, width: haloR * 2.0, height: haloR * 2.0))
            ctx.clip()
            ctx.drawRadialGradient(
                grad,
                startCenter: CGPoint(x: cx, y: cy),
                startRadius: 0.0,
                endCenter: CGPoint(x: cx, y: cy),
                endRadius: haloR,
                options: []
            )
            ctx.restoreGState()
        }

        ctx.restoreGState()
        buf.unlockAfterWrite()

        let appKitRect = CursorToys.topLeftRectToAppKit(CGRect(x: ox, y: oy, width: CGFloat(w), height: CGFloat(h)))
        let layerContents: Any? = buf.ioSurface ?? buf.makeCGImage()
        let layerSize = CGSize(width: CGFloat(w), height: CGFloat(h))

        CATransaction.begin()
        CATransaction.setDisableActions(true)
        if lastFrame.isNull ||
           abs(appKitRect.origin.x - lastFrame.origin.x) >= 0.25 ||
           abs(appKitRect.origin.y - lastFrame.origin.y) >= 0.25 ||
           abs(appKitRect.size.width - lastFrame.size.width) >= 0.25 ||
           abs(appKitRect.size.height - lastFrame.size.height) >= 0.25 {
            panel.setFrame(appKitRect, display: false)
            lastFrame = appKitRect
        }
        if abs(renderScale - lastScale) >= 0.01 {
            contentLayer.contentsScale = renderScale
            lastScale = renderScale
        }
        if abs(layerSize.width - lastLayerSize.width) >= 0.25 || abs(layerSize.height - lastLayerSize.height) >= 0.25 {
            contentLayer.frame = CGRect(origin: .zero, size: layerSize)
            lastLayerSize = layerSize
        }
        contentLayer.contents = layerContents
        CATransaction.commit()

        if !panel.isVisible {
            panel.orderFrontRegardless()
        }
    }

    func dispose() {
        hideOverlay()
        surfaces = [nil, nil]
        bufW = 0
        bufH = 0
    }
}
