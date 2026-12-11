# LeoLumpen

<!-- impeccable:product-schema 1 -->

## Platform

macOS

## Stack

Native Swift, SwiftUI, AppKit and Metal. XcodeGen describes the local project.

## Users

Mac owners working in bright or dark environments, moving between displays or adjusting light during a call.

## Product Purpose

Give people direct control over display brightness through the menu bar, keyboard and a full window. Make the current effect clear and easy to reverse.

## Operating Context

Users often make a single adjustment without leaving the application in front of them. The full window is for fine control, configuration and help. The compact panel should handle everyday changes.

## Capabilities and Constraints

Use extended brightness when the display supports it. Explain blocked adjustments in place. Preserve other applications' color changes. Minimize work when the user is idle. Keep ordinary brightness, extra headroom and dimming distinguishable.

## Accessibility

Expose a keyboard-accessible slider beside the draggable landscape. Label modes independently of color. Respect Reduce Motion. Use window geometry to track the active application with a fallback when Accessibility access is unavailable.
