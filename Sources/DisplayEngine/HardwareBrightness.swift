import CoreGraphics
import Darwin

/// Optional private-system adapter. Callers own policy and restoring hardware values.
enum HardwareBrightness {
    private typealias Getter = @convention(c) (UInt32, UnsafeMutablePointer<Float>) -> Int32
    private typealias Setter = @convention(c) (UInt32, UInt32, Float) -> Int32

    // Keep the handle alive for the process: function pointers must not outlive it.
    private static let handle = dlopen(
        "/System/Library/PrivateFrameworks/DisplayServices.framework/DisplayServices",
        RTLD_LAZY | RTLD_LOCAL
    )
    private static let getter: Getter? = {
        guard let handle, let symbol = dlsym(handle, "DisplayServicesGetBrightness") else { return nil }
        return unsafeBitCast(symbol, to: Getter.self)
    }()
    private static let setter: Setter? = {
        guard let handle, let symbol = dlsym(handle, "DisplayServicesSetBrightnessWithType") else { return nil }
        return unsafeBitCast(symbol, to: Setter.self)
    }()

    static func read(_ id: CGDirectDisplayID) -> Double? {
        guard CGDisplayIsOnline(id) != 0, let getter else { return nil }
        var value: Float = 0
        guard getter(id, &value) == 0, value.isFinite, (0...1).contains(value) else { return nil }
        return Double(value)
    }

    @discardableResult
    static func write(_ value: Double, to id: CGDirectDisplayID) -> Bool {
        guard value.isFinite, CGDisplayIsOnline(id) != 0, let setter else { return false }
        return setter(id, 1, Float(min(1, max(0, value)))) == 0
    }
}
