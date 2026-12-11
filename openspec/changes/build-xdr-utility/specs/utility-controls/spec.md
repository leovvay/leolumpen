# Utility controls

## Purpose

Offer fast, consistent control of the Mac display utility from the keyboard, native menus and automations.

## ADDED Requirements

### Requirement: Desktop interactions
The app SHALL offer a menu bar item with current state, enable and disable actions, brightness adjustments, lighting modes, preferences, support, about and quit. The optional Dock icon SHALL expose common actions. A first-run guide SHALL explain activation and be available again.

#### Scenario: First launch
- **WHEN** a new user opens the app
- **THEN** the lighting window shows the selected display and mode controls, with a guide that previews the effects before applying them

#### Scenario: Adjust from either surface
- **WHEN** the user drags vertically over the landscape or moves the intensity slider in the menu bar popover or the main window
- **THEN** both surfaces show the current level and the display follows the selected mode

#### Scenario: Reduced motion
- **WHEN** a user switches modes with Reduce Motion enabled
- **THEN** the scene changes immediately and the same controls remain available

#### Scenario: Immediate feedback
- **WHEN** output changes from a menu or key
- **THEN** menus reflect the new state and the transient brightness indicator respects its visibility setting

### Requirement: Keyboard and system automation
The app SHALL support brightness keys, fine adjustments with Shift and Option, configurable global shortcuts and native Shortcuts actions. It SHALL offer synchronized brightness on controllable displays.

#### Scenario: Cross the normal range
- **WHEN** brightness increases at the normal maximum with boost enabled
- **THEN** the extra range is adjustable and reducing it returns control to the normal range

#### Scenario: Shortcut or menu action
- **WHEN** the same mode is selected through different controls
- **THEN** they apply the same display state and policy checks

### Requirement: Persistent preferences and power policies
The app SHALL persist settings including three startup choices, display scope, sync, indicator, Dock icon, fallback, shortcuts, low power, battery threshold and elapsed time. It SHALL stop boost according to enabled policies and report login registration issues.

#### Scenario: Stop automatically
- **WHEN** the enabled time limit expires, or an enabled power rule becomes applicable
- **THEN** boost is turned off and its changes are restored

#### Scenario: Launch without enabling
- **WHEN** launch at login without activation is selected
- **THEN** opening the app at login leaves displays at their existing brightness
