import AppIntents
import Foundation

enum LightingSwitch: String, AppEnum {
    case on, off, toggle
    static var typeDisplayRepresentation: TypeDisplayRepresentation = "Switch"
    static var caseDisplayRepresentations: [Self: DisplayRepresentation] = [
        .on: "On", .off: "Off", .toggle: "Toggle"
    ]

    func enabled(current: Bool) -> Bool {
        switch self {
        case .on: return true
        case .off: return false
        case .toggle: return !current
        }
    }
}

enum LightingArea: String, AppEnum {
    case full, split, focus
    static var typeDisplayRepresentation: TypeDisplayRepresentation = "Boost Area"
    static var caseDisplayRepresentations: [Self: DisplayRepresentation] = [
        .full: "Entire Screen", .split: "Split Screen", .focus: "Active Window"
    ]

    var area: Area {
        switch self {
        case .full: return .full
        case .split: return .split
        case .focus: return .focus
        }
    }
}

private struct LightingIntentError: LocalizedError {
    let message: String
    var errorDescription: String? { message }
}

struct SetBoostIntent: AppIntent {
    static var title: LocalizedStringResource = "Set Boost"
    static var description = IntentDescription("Turn LeoLumpen brightness boost on, off, or toggle it. Uses your display selection and power policies.")
    static var openAppWhenRun = false

    @Parameter(title: "Switch", default: .on)
    var operation: LightingSwitch

    static var parameterSummary: some ParameterSummary {
        Summary("Set Boost \(\.$operation)")
    }

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<String> {
        let controller = LightingController.shared
        let enabled = operation.enabled(current: controller.mode == .boost)
        if enabled {
            controller.setMode(.boost)
            guard controller.mode == .boost else {
                throw LightingIntentError(message: controller.notice ?? "Boost could not be enabled.")
            }
        } else if controller.mode == .boost {
            controller.setMode(.off)
        }
        return .result(value: controller.status)
    }
}

struct SetEclipseIntent: AppIntent {
    static var title: LocalizedStringResource = "Set Eclipse"
    static var description = IntentDescription("Turn LeoLumpen low-brightness dimming on, off, or toggle it.")
    static var openAppWhenRun = false

    @Parameter(title: "Switch", default: .on)
    var operation: LightingSwitch

    static var parameterSummary: some ParameterSummary {
        Summary("Set Eclipse \(\.$operation)")
    }

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<String> {
        let controller = LightingController.shared
        if operation.enabled(current: controller.mode == .eclipse) {
            controller.setMode(.eclipse)
        } else if controller.mode == .eclipse {
            controller.setMode(.off)
        }
        return .result(value: controller.status)
    }
}

struct SetRingLightIntent: AppIntent {
    static var title: LocalizedStringResource = "Set Ring Light"
    static var description = IntentDescription("Turn LeoLumpen Ring Light on, off, or toggle it without changing Boost or Eclipse.")
    static var openAppWhenRun = false

    @Parameter(title: "Switch", default: .on)
    var operation: LightingSwitch

    static var parameterSummary: some ParameterSummary {
        Summary("Set Ring Light \(\.$operation)")
    }

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<String> {
        let controller = LightingController.shared
        controller.setRing(operation.enabled(current: controller.ring))
        return .result(value: controller.ring ? "Ring Light is on" : "Ring Light is off")
    }
}

struct ChooseBoostAreaIntent: AppIntent {
    static var title: LocalizedStringResource = "Choose Boost Area"
    static var description = IntentDescription("Choose Entire Screen, Split Screen, or Active Window and enable LeoLumpen Boost. Existing display selection and power policies apply.")
    static var openAppWhenRun = false

    @Parameter(title: "Area", default: .full)
    var area: LightingArea

    static var parameterSummary: some ParameterSummary {
        Summary("Boost \(\.$area)")
    }

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<String> {
        let controller = LightingController.shared
        controller.selectArea(area.area)
        guard controller.mode == .boost else {
            throw LightingIntentError(message: controller.notice ?? "Boost could not be enabled.")
        }
        return .result(value: controller.status)
    }
}

struct SetLightingLevelIntent: AppIntent {
    static var title: LocalizedStringResource = "Set Lighting Level"
    static var description = IntentDescription("Set the active Boost gain or Eclipse dimming amount from 0 to 100 percent. Enable Boost or Eclipse first; this is not an absolute display-nits target.")
    static var openAppWhenRun = false

    @Parameter(title: "Percent", default: 50, inclusiveRange: (0, 100))
    var percent: Double

    static var parameterSummary: some ParameterSummary {
        Summary("Set lighting level to \(\.$percent) percent")
    }

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<String> {
        guard percent.isFinite, (0...100).contains(percent) else {
            throw LightingIntentError(message: "Choose a lighting level between 0 and 100 percent.")
        }
        let controller = LightingController.shared
        guard controller.mode != .off else {
            throw LightingIntentError(message: "Enable Boost or Eclipse before setting its level.")
        }
        controller.setLevel(percent / 100)
        return .result(value: controller.status)
    }
}

struct IncreaseBrightnessIntent: AppIntent {
    static var title: LocalizedStringResource = "Increase Brightness"
    static var description = IntentDescription("Increase brightness by one normal or fine step, using the same behavior as LeoLumpen's brightness keys.")
    static var openAppWhenRun = false

    @Parameter(title: "Fine Adjustment", default: false)
    var fine: Bool

    static var parameterSummary: some ParameterSummary {
        Summary("Increase brightness") { \.$fine }
    }

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<String> {
        let controller = LightingController.shared
        controller.step(1, fine: fine)
        return .result(value: controller.notice ?? controller.status)
    }
}

struct DecreaseBrightnessIntent: AppIntent {
    static var title: LocalizedStringResource = "Decrease Brightness"
    static var description = IntentDescription("Decrease brightness by one normal or fine step, using the same behavior as LeoLumpen's brightness keys.")
    static var openAppWhenRun = false

    @Parameter(title: "Fine Adjustment", default: false)
    var fine: Bool

    static var parameterSummary: some ParameterSummary {
        Summary("Decrease brightness") { \.$fine }
    }

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<String> {
        let controller = LightingController.shared
        controller.step(-1, fine: fine)
        return .result(value: controller.notice ?? controller.status)
    }
}

struct StopAllLightingIntent: AppIntent {
    static var title: LocalizedStringResource = "Stop All Lighting"
    static var description = IntentDescription("Turn off LeoLumpen Boost, Eclipse, and Ring Light and restore the app's display changes.")
    static var openAppWhenRun = false

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<String> {
        let controller = LightingController.shared
        controller.stopAll()
        return .result(value: controller.status)
    }
}
