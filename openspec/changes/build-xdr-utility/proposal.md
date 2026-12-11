# Proposal

## Why

Mac users want the display controls of Vivid 2.19 with minimal background cost. A standalone native implementation makes the cost, actual display state and recovery behavior measurable on the target Mac.

## What Changes

- Map the installed Setapp build and published behavior to a new independently branded app.
- Extend brightness on compatible displays and provide dimming, split comparison, active-window and ring lighting modes.
- Add native menu, Dock, onboarding, help, settings, keyboard control, Shortcuts and power automations.
- Package a release build, check the running Mac app and record performance and remaining parity limits.

## Capabilities

### New Capabilities

- `display-output` covers hardware, extended range, overlays, restoration and lifecycle.
- `utility-controls` covers desktop UI, shortcuts, persistence, login and power policies.

### Modified Capabilities

None.

## Impact

New macOS application and local build configuration. The app uses Apple system frameworks and optional dynamically resolved hardware controls. The original app and its credentials, commercial backend, telemetry and resources remain separate.
