import Foundation
import AppKit
import QuartzCore

/// Native macOS click-through, topmost, non-activating transparent overlay window.
/// Replaces Win32 `UpdateLayeredWindow` (`WS_EX_LAYERED | WS_EX_TRANSPARENT | WS_EX_NOACTIVATE`)
/// and `SetWindowDisplayAffinity(WDA_EXCLUDEFROMCAPTURE)` (`NSWindow.sharingType = .none`).
final class DesktopOverlayWindow {
    private final class ClickThroughPanel: NSPanel {
        override var canBecomeKey: Bool { false }
        override var canBecomeMain: Bool { false }
    }

    private let panel: ClickThroughPanel
    private let hostLayer = CALayer()
    private var buffer: PixelBuffer?
    private var pixelWidth: Int = 0
    private var pixelHeight: Int = 0
    private var privateMode: Bool = true
    private(set) var isVisible: Bool = false
    private(set) var excluded: Bool = true
    private var lastFrame: CGRect = .null
    private var lastLogicalSize: CGSize = .zero
    private var lastScale: CGFloat = 0
    private var lastOpacity: UInt8 = 255

    init(title: String = "KaelCat") {
        let p = ClickThroughPanel(
            contentRect: NSRect(x: -20000, y: -20000, width: 1, height: 1),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        p.title = title
        p.isOpaque = false
        p.backgroundColor = .clear
        p.hasShadow = false
        p.ignoresMouseEvents = true
        p.hidesOnDeactivate = false
        p.level = .statusBar
        p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        p.isReleasedWhenClosed = false
        p.sharingType = .none

        let contentView = NSView(frame: NSRect(x: 0, y: 0, width: 1, height: 1))
        contentView.wantsLayer = true
        hostLayer.contentsGravity = .resize
        hostLayer.actions = [
            "contents": NSNull(),
            "bounds": NSNull(),
            "position": NSNull(),
            "opacity": NSNull()
        ]
        contentView.layer = hostLayer
        p.contentView = contentView
        self.panel = p
    }

    deinit {
        dispose()
    }

    func setCapture(_ exclude: Bool) {
        privateMode = exclude
        panel.sharingType = exclude ? .none : .readOnly
        excluded = exclude
    }

    func allocate(pixelWidth w: Int, pixelHeight h: Int) -> PixelBuffer {
        let clampedW = max(1, w)
        let clampedH = max(1, h)
        if let existing = buffer, pixelWidth == clampedW, pixelHeight == clampedH {
            return existing
        }
        let next = PixelBuffer(width: clampedW, height: clampedH)
        buffer = next
        pixelWidth = clampedW
        pixelHeight = clampedH
        return next
    }

    func present(
        buffer: PixelBuffer,
        topLeftOrigin: CGPoint,
        logicalSize: CGSize,
        opacity: UInt8 = 255
    ) {
        let layerContents: Any
        if let surf = buffer.ioSurface {
            layerContents = surf
        } else if let cg = buffer.makeCGImage() {
            layerContents = cg
        } else {
            return
        }
        let appKitRect = CursorToys.topLeftRectToAppKit(
            CGRect(origin: topLeftOrigin, size: logicalSize)
        )
        let scale = logicalSize.width > 0 ? CGFloat(buffer.width) / logicalSize.width : 1.0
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
        if abs(logicalSize.width - lastLogicalSize.width) >= 0.25 ||
           abs(logicalSize.height - lastLogicalSize.height) >= 0.25 {
            hostLayer.frame = CGRect(origin: .zero, size: logicalSize)
            lastLogicalSize = logicalSize
        }
        if abs(scale - lastScale) >= 0.01 {
            hostLayer.contentsScale = scale
            lastScale = scale
        }
        hostLayer.contents = layerContents
        if opacity != lastOpacity {
            panel.alphaValue = CGFloat(opacity) / 255.0
            lastOpacity = opacity
        }
        CATransaction.commit()

        if !isVisible {
            panel.sharingType = privateMode ? .none : .readOnly
            panel.orderFrontRegardless()
            isVisible = true
        }
    }

    func raiseToTop() {
        if isVisible {
            panel.orderFrontRegardless()
        }
    }

    func hide() {
        if isVisible {
            panel.orderOut(nil)
            isVisible = false
            lastFrame = .null
        }
    }

    func dispose() {
        hide()
        buffer = nil
        pixelWidth = 0
        pixelHeight = 0
        panel.close()
    }
}
