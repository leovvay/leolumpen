import AppKit

@MainActor
final class BrightnessIndicator {
    private var window: EffectWindow?
    private var timer: Timer?
    private let symbol = NSImageView()
    private let label = NSTextField(labelWithString: "")
    private let progress = CAShapeLayer()

    func show(title: String, value: Double, symbol image: String) {
        guard let screen = NSScreen.screens.first(where: { $0.frame.contains(NSEvent.mouseLocation) }) ?? NSScreen.main else { return }
        let frame = CGRect(x: screen.frame.midX - 87, y: screen.visibleFrame.minY + 68, width: 174, height: 52)
        let panel = window ?? build(frame)
        window = panel
        panel.setFrame(frame, display: false)
        symbol.image = NSImage(systemSymbolName: image, accessibilityDescription: title)
        label.stringValue = "\(title)  \(Int((value * 100).rounded()))%"
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        let color = image == "moon.fill" ? NSColor(srgbRed: 0.71, green: 0.66, blue: 1, alpha: 1)
                                          : NSColor(srgbRed: 1, green: 0.68, blue: 0.45, alpha: 1)
        symbol.contentTintColor = color
        progress.strokeColor = color.cgColor
        progress.strokeEnd = value.unit
        CATransaction.commit()
        panel.orderFrontRegardless()
        timer?.invalidate()
        let timeout = Timer(timeInterval: 1.15, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated { self?.hide() }
        }
        RunLoop.main.add(timeout, forMode: .common)
        timer = timeout
    }

    func hide() {
        timer?.invalidate()
        timer = nil
        window?.orderOut(nil)
    }

    private func build(_ frame: CGRect) -> EffectWindow {
        let panel = EffectWindow(frame: frame, rank: 2)
        guard let view = panel.contentView else { return panel }
        view.layer?.cornerRadius = 26
        view.layer?.backgroundColor = NSColor(srgbRed: 0.09, green: 0.09, blue: 0.12, alpha: 0.95).cgColor
        symbol.frame = NSRect(x: 18, y: 17, width: 18, height: 18)
        symbol.contentTintColor = .white
        view.addSubview(symbol)
        label.frame = NSRect(x: 52, y: 17, width: 114, height: 18)
        label.font = .monospacedDigitSystemFont(ofSize: 13, weight: .semibold)
        label.textColor = .white
        view.addSubview(label)
        let path = CGMutablePath()
        path.addArc(center: CGPoint(x: 27, y: 26), radius: 16, startAngle: .pi / 2, endAngle: -.pi * 1.5, clockwise: true)
        for layer in [CAShapeLayer(), progress] {
            layer.frame = view.bounds
            layer.path = path
            layer.fillColor = nil
            layer.strokeColor = layer === progress ? NSColor.systemYellow.cgColor : NSColor.white.withAlphaComponent(0.25).cgColor
            layer.lineWidth = 2.5
            layer.lineCap = .round
            view.layer?.addSublayer(layer)
        }
        return panel
    }
}
