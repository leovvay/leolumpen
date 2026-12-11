# Display output

## Purpose

Control visible light on selected Mac displays while preserving their existing calibration and desktop interaction.

## ADDED Requirements

### Requirement: Extended brightness and display selection
The app SHALL offer extended brightness on eligible displays, selectable across all, built-in or external screens. It SHALL show when output is pending or unavailable and support retry, an alternate HDR trigger and excluding a display.

#### Scenario: Enable boost
- **WHEN** a selected display reports stable extra headroom and has a usable color table
- **THEN** the brightness control can raise its output beyond normal white within available headroom

#### Scenario: Unavailable display
- **WHEN** the display is incompatible, has a conflicting table or fails to provide HDR
- **THEN** the user can see the reason and the app leaves that display unboosted

### Requirement: Restore and resume
The app SHALL restore its own changes on disable, quit, lock or sleep, avoid overwriting newer external adjustments and resume requested operation after wake, unlock or display changes.

#### Scenario: Sleep and reconnect
- **WHEN** a selected display becomes available again after sleep
- **THEN** the app rechecks eligibility and the color baseline before resuming the requested brightness

### Requirement: Lighting modes
The app SHALL provide low-light Eclipse dimming, independent adjustable Ring Light, full-screen boost, split comparison and active-window emphasis. Passive effects SHALL leave underlying controls usable.

#### Scenario: Compare output
- **WHEN** the user selects split comparison with boost active
- **THEN** one half is attenuated to approximate ordinary brightness and the other retains the boost

#### Scenario: Focus changes
- **WHEN** active-window mode is enabled and the front window moves or changes
- **THEN** the highlighted region follows it or the app reports missing permission

#### Scenario: Dim and illuminate
- **WHEN** the user lowers Eclipse below normal minimum and turns Ring Light on
- **THEN** desktop content dims and the user can vary the bright border separately

### Requirement: Low overhead
The app SHALL avoid a continuous render loop or desktop capture and stop per-display work when inactive.

#### Scenario: Steady state
- **WHEN** the app is running without a lighting effect or input
- **THEN** it waits for events without polling the display or drawing recurring frames
