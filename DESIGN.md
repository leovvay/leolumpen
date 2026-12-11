---
name: LeoLumpen
description: An alpine lake in three kinds of light, with native Mac controls.
colors:
  warm-dark: "#FFAD74"
  warm-light: "#B24416"
  eclipse-dark: "#B6A9FF"
  eclipse-light: "#6651C4"
  surface-dark: "#202126"
  surface-light: "#FBFAF9"
  rail-dark: "#191A1F"
  rail-light: "#F0EFEE"
  selection-dark: "#45464E"
  white: "#FFFFFF"
typography:
  heading:
    fontFamily: "SF Pro, system-ui"
    fontSize: "23px"
    fontWeight: 700
    letterSpacing: "-0.5px"
  brand:
    fontFamily: "SF Pro Rounded, system-ui"
    fontSize: "17px"
    fontWeight: 700
    letterSpacing: "-0.3px"
  control:
    fontFamily: "SF Pro, system-ui"
    fontSize: "14px"
    fontWeight: 500
  navigation:
    fontFamily: "SF Pro, system-ui"
    fontSize: "13px"
    fontWeight: 500
  compact:
    fontFamily: "SF Pro, system-ui"
    fontSize: "12px"
    fontWeight: 500
  keycap:
    fontFamily: "SF Pro Rounded, system-ui"
    fontSize: "11px"
    fontWeight: 500
rounded:
  keycap: "5px"
  control: "8px"
  mode-track: "11px"
  scene-compact: "12px"
  scene: "16px"
spacing:
  small: "7px"
  control: "12px"
  quick-inset: "16px"
  content-inset: "28px"
components:
  quiet-button:
    rounded: "{rounded.control}"
  mode-option:
    rounded: "{rounded.control}"
    height: "37px"
    typography: "{typography.control}"
  mode-option-compact:
    rounded: "{rounded.control}"
    height: "31px"
    typography: "{typography.compact}"
  scene:
    rounded: "{rounded.scene}"
    height: "194px"
  scene-compact:
    rounded: "{rounded.scene-compact}"
    height: "122px"
  keycap:
    rounded: "{rounded.keycap}"
    height: "20px"
    padding: "0px 6px"
    typography: "{typography.keycap}"
---

# LeoLumpen Design System

## Overview

**Creative North Star — A lake in three kinds of light**

An alpine lake gives brightness a visible character. Layered mountains, a changing sky and reflected sunlight distinguish Standard, Boost and Eclipse. Quiet native controls keep the landscape prominent while making the current mode, intensity and way back to standard brightness easy to find.

**Key Characteristics**

- A single landscape shared by the main window and Quick Controls.
- Apricot for ordinary and extended light, violet for Eclipse.
- Adaptive neutral surfaces, compact typography and restrained depth.

## Colors

### Primary

Warm apricot in dark appearance and burnt orange in light appearance identify Standard and Boost controls. Eclipse switches the accent to pale violet or deeper violet according to appearance. Selection backgrounds use the current accent at 14.5% opacity.

### Neutral

The content surface and sidebar each have explicit light and dark colors. Primary and secondary text remain semantic macOS colors. Selected mode segments use white in light appearance and selection-dark in dark appearance.

### Landscape

Standard uses a rose and apricot sunset. Boost brings a blue sky, pale sunlight and cooler mountains. Eclipse uses deep indigo, violet haze, stars and a crescent moon. These are coordinated illustration palettes rather than additional interface accents. The icon shares the apricot sky, ivory sun, indigo ridges and dark lake.

**The Same Valley Rule.** Change the light and celestial position while preserving the landscape geometry across modes.

**The Quiet Chrome Rule.** Keep the surrounding controls neutral and reserve the mode accent for selection and intensity.

## Typography

SF Pro supplies headings, navigation and controls. SF Pro Rounded gives the app name, percentage readouts and keyboard hints a softer character. These native system faces are intentional.

The frontmatter records the reusable type roles. Selected navigation and mode labels become semibold. Main intensity readouts use 15-point semibold rounded type and compact readouts use 13 points. Changing values use monospaced digits. Secondary guidance uses 12-point text or native callout styling. The About title uses 28-point bold rounded type.

Portable pixel values represent macOS logical points. Native font metrics determine line height.

## Layout

The main window opens at 796 × 594 points. A 194-point sidebar sits beside the content pane. Content uses 28-point horizontal insets, with a heading and display selector above the scrollable controls.

The landscape leads the lighting panel, followed by the mode selector, intensity, Boost area and Ring Light. Main scenes are 194 points tall. Quick Controls reuse the panel with a 326-point inner width, 16-point horizontal insets and a 122-point scene. Main control rows are 51 points tall and compact rows are 43 points tall.

The sidebar separates primary settings from help and app information. Turn All Off appears while lighting is active. Native grouped forms handle settings and display configuration. There are no web breakpoints.

## Elevation & Depth

Layered terrain creates depth inside the illustration. Interface depth is restrained. The selected mode has a soft shadow with a two-point radius and one-point vertical offset at 12% black. The slider thumb has a 2.5-point shadow radius and one-point offset at 22% black. Native windows and popovers retain platform chrome.

## Shapes

Continuous rounded corners soften scenes, mode tracks and quiet buttons. Keyboard hints use small rounded rectangles with faint tonal fills and borders. Scene status labels use dark translucent capsules. The intensity track is a seven-point capsule with an 18-point circular white thumb.

The original app icon uses an oversized sun, broad asymmetric ridges and short lake reflections inside a rounded tile. Small icon sizes simplify and strengthen the reflections.

## Components

### Landscape

The same procedural terrain appears in the main window, popover and guide. Mode changes alter the palette and sun or moon. Intensity moves the celestial body and reflection. Vertical dragging over the scene adjusts intensity and reveals a contextual hint. The separate slider remains the accessible control.

Landscape mode transitions use 0.4-second ease-out timing. The guide preview uses 0.38 seconds. Direct dragging is immediate. Reduce Motion removes these transitions and nothing schedules continuous redraws at rest.

### Mode selector

Standard, Boost and Eclipse share an inset segmented track. Each option has a symbol and label, with a raised selected segment. Selection transitions take 0.2 seconds and become immediate with Reduce Motion. Standard restores the normal brightness range.

### Intensity slider

A labeled percentage sits above the accent-filled track. The thumb grows to 1.13 times its size on hover or drag. Arrow keys adjust the focused control, with Shift and Option for finer steps. An accessibility representation exposes a native slider. Unavailable controls show a text state and reduced opacity.

### Quiet buttons and navigation

QuietButton adds a primary-color fill at 6.5% opacity on hover and 13% while pressed. Disabled content uses 62% opacity. Sidebar destinations combine SF Symbols and labels, with an accent-tinted selected background. Pane transitions use a 0.13-second fade and respect Reduce Motion.

### Ring Light and settings

Ring Light combines a disclosure action and a native switch. Expansion reveals Size and Warmth sliders. Boost area uses a native menu picker. Settings, displays, shortcuts and automations retain native form controls. Notices stay near the relevant controls with Retry or Dismiss actions.

### Keyboard hints and feedback

Small keycaps show F1, F2 and modifier combinations beside concise instructions. The transient brightness indicator uses a dark 174 × 52 capsule, a circular progress mark and monospaced percentage text. It hides after 1.15 seconds.

## Do's and Don'ts

### Do

- Do pair mode colors with readable labels, symbols and selection state.
- Do reuse the same lighting controls in the window and popover.
- Do use native semantic text colors and system controls where available.
- Do honor Reduce Motion and keep the landscape idle between interactions.

### Don't

- Don’t animate the landscape continuously.
- Don’t replace the terrain with stock photography or unrelated artwork.
- Don’t spread landscape colors across every settings surface.
- Don’t hide the standard-brightness action behind secondary navigation.
