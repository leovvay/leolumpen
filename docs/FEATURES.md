# Feature map

LeoLumpen is an independent Mac utility. Its functional reference was Vivid 2.19 for Mac, with the [public 2.19.2 trial](https://www.getvivid.app/) used to check onboarding, menu commands, preferences and split-screen behavior. The artwork, controls and implementation in this repository belong to LeoLumpen.

| Reference behavior | LeoLumpen |
| --- | --- |
| Menu bar controls | Click for Quick Controls or right-click for a compact command list. |
| Optional Dock icon | Enable the Dock icon in Settings. The Dock menu toggles Boost or Eclipse and opens the window. |
| First-run guide | The first launch opens Lighting directly. Getting Started lets you preview each scene before applying it. |
| System-wide brightness boost | A retained Metal surface requests EDR. A separate display session waits for stable headroom and verifies actual transfer values. |
| Fallback HDR | Displays offers an alternate PQ trigger. |
| Color conflict and unsupported display handling | A display with unavailable headroom or conflicting calibration remains unboosted. Review the message, retry or exclude the display. |
| Setup and restoration | Display changes, sleep, wake and session notifications control the lifetime of the effects. |
| Display scope | Choose all, internal or external displays and exclude individual screens. |
| Brightness sync | Hardware brightness changes can be sent to selected displays that expose a supported control. |
| Brightness keys | The keys change the current range. Shift and Option give quarter-size steps. |
| Brightness indicator | A transient dial shows the current mode and percentage. Settings controls its visibility. |
| Eclipse | Apply a separate adjustable dimming layer. |
| Ring Light | Add an independent light border with Size and Warmth controls. |
| Split-screen comparison | Choose Split Screen under Boost area. One half is attenuated to approximate standard output. |
| Active-window brightness | A mask follows the front window, with optional Accessibility support for movement and resizing. |
| Startup | Choose Off, Launch only or Launch and enable Boost. |
| Global keyboard bindings | Record or clear bindings for Boost, Eclipse, brightness changes, Ring Light and Active Window. |
| Power rules | Stop Boost on battery, below a threshold or in Low Power Mode. Optionally resume when power returns. |
| Countdown | Stop Boost after the chosen number of minutes. |
| macOS Shortcuts | [Eight App Intents](SHORTCUTS.md) provide switch, area, intensity and stop actions. |
| Help and version | In-app help, recovery steps, display diagnostics and an About page. |

Additional references include [Vivid support](https://www.getvivid.app/support), [release history](https://lumen-digital.com/apps/vivid/release_notes.html) and the [App Store listing](https://apps.apple.com/us/app/vivid-screen-brightness-boost/id6443470555?mt=12).

This map covers user-facing behavior. Timing, transfer curves, active-window and split-screen rendering, fallback behavior and automation integration can differ. The app has no Vivid licensing, account, update or telemetry integration. Releases are distributed here on GitHub.
