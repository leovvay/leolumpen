import ServiceManagement

@MainActor
enum LoginService {
    /// True only when macOS currently authorizes launch at login.
    static var enabled: Bool { SMAppService.mainApp.status == .enabled }

    static var needsApproval: Bool { SMAppService.mainApp.status == .requiresApproval }

    /// Registration failures propagate to the caller; pending user approval is
    /// separately exposed through needsApproval rather than reported as success.
    static func setEnabled(_ enabled: Bool) throws {
        let service = SMAppService.mainApp
        if enabled {
            guard service.status != .enabled, service.status != .requiresApproval else { return }
            try service.register()
        } else {
            guard service.status != .notRegistered, service.status != .notFound else { return }
            try service.unregister()
        }
    }

    static func openSettings() { SMAppService.openSystemSettingsLoginItems() }
}
