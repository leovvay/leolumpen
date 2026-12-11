<p align="center">
  <img src="docs/images/icon.png" alt="" width="104">
</p>

<h1 align="center">LeoLumpen</h1>

<p align="center">
  Brightness, extra dimming and video-call lighting for Mac.<br>
  Drag the sun over the mountains to change the light on your screen.
</p>

<p align="center">
  <a href="https://github.com/leovvay/leolumpen/releases/latest/download/LeoLumpen.zip"><strong>Download for macOS</strong></a>
  · <a href="https://github.com/leovvay/leolumpen/releases/latest">Release notes</a>
  · <a href="#build-from-source">Build from source</a>
</p>

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/images/standard.png">
    <img src="docs/images/light.png" alt="LeoLumpen showing the standard brightness controls with an alpine sunset over a lake" width="796">
  </picture>
</p>

## Three ways to light your screen

**Standard** adjusts the display’s ordinary brightness where hardware control is available. **Boost** uses extra HDR headroom on compatible displays. **Eclipse** dims the desktop below the ordinary minimum. Switch back to Standard to remove the effect or choose **Turn All Off** to switch off Ring Light as well.

<p align="center">
  <img src="docs/images/boost.png" alt="Boost with 45 percent extra brightness" width="48%">
  <img src="docs/images/eclipse.png" alt="Eclipse with 44 percent dimming" width="48%">
</p>

## From the menu bar

<img align="right" src="docs/images/quick-night.png" alt="Compact menu bar controls in Eclipse mode" width="275">

Click the sun or moon to adjust the light. Right-click for a command menu. If the icon is hidden, reopen the app and choose **Quick Controls**.

- Drag the landscape vertically, move the slider or use the brightness keys.
- Use Boost on the entire screen, compare two halves or emphasize the active window.
- Tune the size and warmth of Ring Light independently.
- Choose displays, sync hardware brightness and configure power or time limits.
- Preview a scene in **Getting Started** before applying it.

<br clear="right">

| Shortcut | Action |
| --- | --- |
| ⌃ ⌥ ⌘ V | Toggle Boost |
| ⌃ ⌥ ⌘ D | Toggle Eclipse |
| Brightness keys | Step through the current range |
| ⇧ ⌥ and a brightness key | Adjust in smaller steps |

Customize bindings in **Shortcuts** or use one of the [eight macOS Shortcuts actions](docs/SHORTCUTS.md).

## Installation

The universal app targets macOS 13.5 or later on Apple silicon and Intel. Download the ZIP, extract it and place **LeoLumpen.app** in Applications. The release is **ad hoc signed and has not been notarized by Apple**. macOS may block a downloaded copy. You can build it locally from the source below.

Boost needs a compatible HDR display, available headroom and an unmodified display transfer table. The gain shown in the app is a software measurement. Actual light output depends on the panel, macOS settings, temperature and power conditions. The built-in display of an Apple silicon MacBook Pro was used for [release verification](docs/VERIFICATION.md).

## Build from source

Install full Xcode and [XcodeGen](https://github.com/yonaskolb/XcodeGen), then run these commands from the repository root.

```sh
./build.sh
open build/Build/Products/Release/LeoLumpen.app
```

The script generates the Xcode project from `project.yml`, builds a universal release, verifies the local signature and outputs `build/LeoLumpen.zip`. The app uses Apple frameworks with no third-party runtime packages.

## How it works

The app requests headroom with a tiny Metal surface and verifies transfer-table changes for each display. It restores its own adjustments when disabled or quit. A different app’s later color changes take precedence. Ordinary brightness uses optional private DisplayServices symbols that may change between OS releases.

The landscape is drawn in SwiftUI from reusable paths. It redraws on interaction and during short transitions, with no continuous animation loop. The app uses window geometry for active-window emphasis. Accessibility access improves tracking. No display pixels are captured. Settings stay on the Mac and the app has no analytics or account service.

[Feature map](docs/FEATURES.md) · [Design](DESIGN.md) · [Verification](docs/VERIFICATION.md)
