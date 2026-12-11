import CoreGraphics

/// A full per-display calibration snapshot. Never uses the global ColorSync reset.
struct GammaTable {
    var red: [Float]
    var green: [Float]
    var blue: [Float]

    static func read(displayID: CGDirectDisplayID) -> GammaTable? {
        guard CGDisplayIsOnline(displayID) != 0 else { return nil }
        let capacity = CGDisplayGammaTableCapacity(displayID)
        guard capacity >= 2, capacity <= 65_536 else { return nil }
        var red = [Float](repeating: 0, count: Int(capacity))
        var green = red
        var blue = red
        var count: UInt32 = 0
        guard CGGetDisplayTransferByTable(displayID, capacity, &red, &green, &blue, &count) == .success,
              count >= 2, count <= capacity else { return nil }
        red.removeLast(red.count - Int(count))
        green.removeLast(green.count - Int(count))
        blue.removeLast(blue.count - Int(count))
        let table = GammaTable(red: red, green: green, blue: blue)
        return table.channels.allSatisfy { $0.allSatisfy(\.isFinite) } ? table : nil
    }

    /// Preserve calibrated curves, but decline already dimmed/boosted or malformed tables.
    var isNeutral: Bool {
        channels.allSatisfy { channel in
            guard let first = channel.first, let last = channel.last,
                  abs(first) <= 0.02, abs(last - 1) <= 0.02 else { return false }
            return channel.allSatisfy { $0 >= -0.001 && $0 <= 1.02 }
                && zip(channel, channel.dropFirst()).allSatisfy { $1 >= $0 - 0.002 }
        }
    }

    func matches(_ other: GammaTable, gain: Float = 1, clamped: Bool = false) -> Bool {
        guard red.count == other.red.count else { return false }
        func near(_ value: Float, _ base: Float) -> Bool {
            let expected = base * gain
            return abs(value - (clamped ? min(1, max(0, expected)) : expected)) <= 0.002
        }
        for i in red.indices {
            guard near(red[i], other.red[i]), near(green[i], other.green[i]),
                  near(blue[i], other.blue[i]) else { return false }
        }
        return true
    }

    mutating func scale(from baseline: GammaTable, gain: Double) {
        let factor = Float(gain)
        for index in red.indices {
            red[index] = baseline.red[index] * factor
            green[index] = baseline.green[index] * factor
            blue[index] = baseline.blue[index] * factor
        }
    }

    /// The display server interpolates a 256-entry input. On XDR panels it can
    /// clamp extended values when given the full native-capacity table directly.
    func forExtendedOutput() -> GammaTable {
        guard red.count > 256 else { return self }
        func resample(_ values: [Float]) -> [Float] {
            (0..<256).map { index in
                let position = Float(index * (values.count - 1)) / 255
                let lo = Int(position)
                let hi = min(values.count - 1, lo + 1)
                return values[lo] + (values[hi] - values[lo]) * (position - Float(lo))
            }
        }
        return GammaTable(red: resample(red), green: resample(green), blue: resample(blue))
    }

    @discardableResult
    func write(displayID: CGDirectDisplayID) -> Bool {
        guard CGDisplayIsOnline(displayID) != 0 else { return false }
        return CGSetDisplayTransferByTable(displayID, UInt32(red.count), red, green, blue) == .success
    }

    private var channels: [[Float]] { [red, green, blue] }
}
