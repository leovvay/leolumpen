import AppKit
import IOKit.ps

/// A read-only snapshot of Mac power state, refreshed by system events.
@MainActor
final class PowerMonitor {
    var onChange: (() -> Void)?
    private(set) var percent: Int?
    private(set) var onBattery = false
    private(set) var lowPower = false
    private(set) var monitoringPowerSources = false

    private var source: CFRunLoopSource?
    private var powerObserver: NSObjectProtocol?
    private var wakeObserver: NSObjectProtocol?
    private var started = false

    init() { refresh() }

    func start() {
        guard !started else { return }
        started = true
        source = IOPSNotificationCreateRunLoopSource({ context in
            guard let context else { return }
            MainActor.assumeIsolated {
                Unmanaged<PowerMonitor>.fromOpaque(context).takeUnretainedValue().refresh()
            }
        }, Unmanaged.passUnretained(self).toOpaque())?.takeRetainedValue()
        if let source {
            CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
            monitoringPowerSources = true
        }
        powerObserver = NotificationCenter.default.addObserver(
            forName: .NSProcessInfoPowerStateDidChange, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, self.started else { return }
                self.refresh()
            }
        }
        wakeObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, self.started else { return }
                self.refresh()
            }
        }
        refresh(notifyEvenIfUnchanged: true)
    }

    func stop() {
        started = false
        if let source { CFRunLoopSourceInvalidate(source) }
        source = nil
        monitoringPowerSources = false
        if let powerObserver { NotificationCenter.default.removeObserver(powerObserver) }
        if let wakeObserver { NSWorkspace.shared.notificationCenter.removeObserver(wakeObserver) }
        powerObserver = nil
        wakeObserver = nil
    }

    deinit {
        if let source { CFRunLoopSourceInvalidate(source) }
        if let powerObserver { NotificationCenter.default.removeObserver(powerObserver) }
        if let wakeObserver { NSWorkspace.shared.notificationCenter.removeObserver(wakeObserver) }
    }

    private func refresh(notifyEvenIfUnchanged: Bool = false) {
        var newPercent: Int?
        // Preserve the last known source if IOKit temporarily cannot supply a snapshot.
        var newOnBattery = onBattery
        if let snapshot = IOPSCopyPowerSourcesInfo()?.takeRetainedValue() {
            if let provider = IOPSGetProvidingPowerSourceType(snapshot)?.takeUnretainedValue() {
                newOnBattery = (provider as String) == kIOPSBatteryPowerValue
            }
            if let list = IOPSCopyPowerSourcesList(snapshot)?.takeRetainedValue() as? [CFTypeRef] {
                var current = 0.0
                var maximum = 0.0
                for item in list {
                    guard let info = IOPSGetPowerSourceDescription(snapshot, item)?.takeUnretainedValue()
                        as? [String: Any],
                          info[kIOPSTypeKey] as? String == kIOPSInternalBatteryType,
                          info[kIOPSIsPresentKey] as? Bool != false,
                          let capacity = info[kIOPSCurrentCapacityKey] as? NSNumber,
                          let full = info[kIOPSMaxCapacityKey] as? NSNumber,
                          capacity.doubleValue >= 0, full.doubleValue > 0 else { continue }
                    current += capacity.doubleValue
                    maximum += full.doubleValue
                }
                if maximum > 0 {
                    newPercent = Int(min(100, max(0, (current / maximum * 100).rounded())))
                }
            }
        }
        let newLowPower = ProcessInfo.processInfo.isLowPowerModeEnabled
        let changed = percent != newPercent || onBattery != newOnBattery || lowPower != newLowPower
        percent = newPercent
        onBattery = newOnBattery
        lowPower = newLowPower
        if changed || notifyEvenIfUnchanged { onChange?() }
    }
}
