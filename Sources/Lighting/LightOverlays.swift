import AppKit

/// Never takes focus or intercepts clicks. AppKit keeps these windows across Spaces.
@MainActor
final class EffectWindow: NSWindow {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    init(frame: CGRect, rank: Int = 0) {
        super.init(contentRect: frame, styleMask: .borderless, backing: .buffered, defer: true)
        level = .init(rawValue: NSWindow.Level.screenSaver.rawValue - 3 + rank)
        isReleasedWhenClosed = false
        hasShadow = false
        isOpaque = false
        backgroundColor = .clear
        ignoresMouseEvents = true
        hidesOnDeactivate = false
        animationBehavior = .none
        collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]
        contentView?.wantsLayer = true
        contentView?.layer?.backgroundColor = NSColor.clear.cgColor
    }
}

@MainActor
final class LightOverlays {
    @MainActor private final class Surface {
        let window: EffectWindow
        let shade = CAShapeLayer()
        let border = CAShapeLayer()

        init(frame: CGRect) {
            window = EffectWindow(frame: frame)
            for layer in [shade, border] {
                layer.fillRule = .evenOdd
                window.contentView?.layer?.addSublayer(layer)
            }
        }

        func draw(on screen: NSScreen, opacity: Double, clearFrame: CGRect?, ring: Bool, settings: Settings) {
            if screen.frame != window.frame { window.setFrame(screen.frame, display: false) }
            let bounds = CGRect(origin: .zero, size: screen.frame.size)
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            defer { CATransaction.commit() }
            shade.frame = bounds
            shade.isHidden = opacity <= 0
            if !shade.isHidden {
                let path = CGMutablePath()
                path.addRect(bounds)
                if let clearFrame {
                    let local = clearFrame.offsetBy(dx: -screen.frame.minX, dy: -screen.frame.minY)
                    let clipped = bounds.intersection(local)
                    if !clipped.isEmpty { path.addRect(clipped) }
                }
                shade.path = path
                shade.fillColor = NSColor.black.withAlphaComponent(opacity).cgColor
            }
            border.isHidden = !ring
            if ring {
                border.frame = bounds
                let thickness = (0.008 + settings.ringSize * 0.18) * min(bounds.width, bounds.height)
                let path = CGMutablePath()
                path.addRect(bounds)
                path.addRoundedRect(in: bounds.insetBy(dx: thickness, dy: thickness),
                                    cornerWidth: 18, cornerHeight: 18)
                border.path = path
                let tone = settings.ringTone
                border.fillColor = NSColor(srgbRed: 1, green: 1 - 0.28 * tone,
                                           blue: 1 - 0.60 * tone, alpha: 1).cgColor
            }
            if !window.isVisible { window.orderFrontRegardless() }
        }
    }

    private var surfaces: [CGDirectDisplayID: Surface] = [:]

    func update(screens: [NSScreen], gains: [CGDirectDisplayID: Double],
                eclipse: Bool, ring: Bool, focus: CGRect?, settings: Settings) {
        var visible = Set<CGDirectDisplayID>()
        for screen in screens {
            let id = screen.displayID
            let gain = gains[id] ?? 1
            var opacity = eclipse ? 0.94 * settings.dimming : 0
            var clearFrame: CGRect?
            if gain > 1 {
                switch settings.area {
                case .full: break
                case .split:
                    var left = screen.frame
                    left.size.width /= 2
                    clearFrame = left
                case .focus: clearFrame = focus
                }
                // Alpha is an approximation to the inverse system-wide gain at the compositor.
                if clearFrame != nil { opacity = 1 - 1 / gain }
            }
            guard opacity > 0 || ring else { continue }
            visible.insert(id)
            let surface = surfaces[id] ?? Surface(frame: screen.frame)
            surfaces[id] = surface
            surface.draw(on: screen, opacity: opacity, clearFrame: clearFrame, ring: ring, settings: settings)
        }
        for id in surfaces.keys where !visible.contains(id) {
            surfaces.removeValue(forKey: id)?.window.close()
        }
    }

    func close() {
        for surface in surfaces.values { surface.window.close() }
        surfaces.removeAll()
    }
}
