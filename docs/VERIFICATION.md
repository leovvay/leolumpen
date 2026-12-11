# Release checks

LeoLumpen 1.0.0 was built with Xcode 27.2 and XcodeGen 2.46.0. Manual checks used macOS 27.2.1, an Apple M5 Max, one internal Liquid Retina XDR panel and AC power. The deployment target is macOS 13.5.

## Performance

The macOS `top` utility took five process samples at three-second intervals per state, with no control windows open. The same process was used for both measurements. Boost was sampled after its activation period.

| State | Sampled CPU | Memory reported by top | RSS at end |
| --- | --- | --- | --- |
| Idle after launch | 0.0%, 0.7%, 0.7%, 0.0%, 0.0% | 14 MB | 72,800 KiB |
| Boost, entire screen | 0.0% in all five samples | 21 MB settling to 18 MB | 77,952 KiB |

These brief samples exclude the panel’s power consumption, WindowServer, continuous user interaction and movement in Active Window mode. RSS includes resident shared pages. The measurements do not establish battery life or a comparative speedup.

## Display output

| Check | Observation |
| --- | --- |
| Standard | The 1,024-entry readback had RGB endpoints of 1.00 and a red midpoint of 0.500489. |
| Boost | Reported EDR headroom moved from about 1.20 to 6.01. At 45% the three transfer endpoints read 1.45 and the red midpoint read 0.725709. |
| Landscape control | Dragging the scene raised measured gain from 1.45 to 1.77688 and returned it to 1.45. In Standard mode, an adjustment moved the ordinary hardware value from 0.532964 to 0.382097 and back. |
| Input curve | A full-capacity write clipped extended values on this Mac. A 256-entry input preserved the intended gain when read back at native capacity. |
| Fallback | The alternate PQ trigger also reached 1.45 on the same display. |
| Keyboard | Simulated brightness keys moved the transfer endpoint from 1.45 to 1.5125 and back. With Shift and Option held, the change reached 1.465625 and returned to 1.45. |
| Split Screen | The left half of the pass-through mask had zero opacity. The right half measured about 0.310 at 1.45 gain. |
| Active Window | Switching to foreground emphasis cleared the window region. Both outer edges measured about 0.310 opacity. |
| Eclipse and Ring Light | The bright border covered four edges. Its interior remained clear with the ring alone and measured about 0.412 opacity with 44% dimming. |
| Unsupported selection | Selecting only external displays on this setup left the transfer endpoints at 1.00. |
| Timer | A one-minute rule stopped Boost and restored the endpoints to 1.00. |
| Disable and quit | Both restored the baseline endpoints and midpoint. The hardware brightness returned to its original value after the manual checks. |

Transfer gain and headroom are software measurements. Physical luminance requires a photometer. Composited masks cannot guarantee exact color equivalence to independent per-window gain.

## Interface and packaging

- Inspected both light and dark appearances, all three lighting modes, the guide, settings, display choices and the shortcut recorder in the running app.
- Opened Quick Controls from the menu bar and the main window, expanded Ring Light, switched off effects and checked the right-click menu.
- Exercised the two default global shortcuts and recorded, invoked and cleared a temporary Ring Light shortcut.
- Verified eight actions in the packaged App Intents metadata and the arm64 and x86_64 signatures. The local signature is ad hoc. The app is not notarized.

## Remaining checks

External display sync, physical hot-plug, sleep and lock recovery, launch at login, actual battery transitions and saved Shortcuts execution were not exercised on this setup. Active Window was observed with fallback tracking. Automatic window movement can vary with an application's Accessibility implementation. Compatibility on Intel hardware and older macOS versions remains unverified.
