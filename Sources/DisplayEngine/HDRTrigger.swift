import AppKit
import Metal
import QuartzCore

/// A retained, tiny EDR surface. Render only on creation/reposition, never in a frame loop.
@MainActor
final class HDRTrigger {
    private final class PassiveWindow: NSWindow {
        override var canBecomeKey: Bool { false }
        override var canBecomeMain: Bool { false }
    }

    private let window: NSWindow
    private let metalLayer: CAMetalLayer
    private let queue: MTLCommandQueue
    private let fallback: Bool

    init?(screen: NSScreen, fallback: Bool) {
        guard let device = MTLCreateSystemDefaultDevice(), let queue = device.makeCommandQueue(),
              let colorSpace = CGColorSpace(name: fallback ? CGColorSpace.displayP3_PQ : CGColorSpace.extendedLinearSRGB)
        else { return nil }
        self.queue = queue
        self.fallback = fallback
        let layer = CAMetalLayer()
        layer.device = device
        layer.pixelFormat = fallback ? .bgr10a2Unorm : .rgba16Float
        layer.colorspace = colorSpace
        layer.wantsExtendedDynamicRangeContent = true
        layer.framebufferOnly = true
        layer.isOpaque = false
        layer.drawableSize = CGSize(width: 1, height: 1)
        layer.allowsNextDrawableTimeout = true
        if !fallback { layer.compositingFilter = "softLightBlendMode" }
        layer.opacity = fallback ? 0.1 : 1
        self.metalLayer = layer

        let window = PassiveWindow(contentRect: .zero, styleMask: .borderless, backing: .buffered, defer: true)
        window.isReleasedWhenClosed = false
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = false
        window.ignoresMouseEvents = true
        window.hidesOnDeactivate = false
        window.level = .screenSaver
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        let view = NSView(frame: NSRect(x: 0, y: 0, width: 2, height: 2))
        view.wantsLayer = true
        view.layer = layer
        window.contentView = view
        self.window = window
        position(on: screen)
    }

    func position(on screen: NSScreen) {
        window.setFrame(NSRect(x: screen.frame.minX, y: screen.frame.minY, width: 2, height: 2), display: false)
        metalLayer.frame = NSRect(x: 0, y: 0, width: 2, height: 2)
        metalLayer.drawableSize = CGSize(width: 1, height: 1)
    }

    func show(onFailure: @escaping (String) -> Void) -> Bool {
        window.orderFrontRegardless()
        guard let drawable = metalLayer.nextDrawable(), let buffer = queue.makeCommandBuffer() else { return false }
        let descriptor = MTLRenderPassDescriptor()
        descriptor.colorAttachments[0].texture = drawable.texture
        descriptor.colorAttachments[0].loadAction = .clear
        descriptor.colorAttachments[0].storeAction = .store
        // PQ code value 1 requests its peak luminance; linear mode matches the observed 1.6 trigger.
        let white = fallback ? 1.0 : 1.6
        descriptor.colorAttachments[0].clearColor = MTLClearColor(red: white, green: white, blue: white, alpha: 1)
        guard let encoder = buffer.makeRenderCommandEncoder(descriptor: descriptor) else { return false }
        encoder.endEncoding()
        buffer.addCompletedHandler { command in
            guard command.status == .error else { return }
            let message = command.error?.localizedDescription ?? "Metal could not present the HDR trigger."
            Task { @MainActor in onFailure(message) }
        }
        buffer.present(drawable)
        buffer.commit()
        return true
    }

    func close() {
        window.orderOut(nil)
        window.close()
    }
}
