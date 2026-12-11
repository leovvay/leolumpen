# Design

## Context

The functional reference is Vivid 2.19 for Mac. Architecture choices follow the feature inventory and published support notes. The native macOS build exercises real per-display behavior.

## Goals / Non-Goals

Keep output reversible, inactive CPU cost negligible and control latency independent of network access. The app has an independent identity and local settings. It does not import subscriptions, call vendor analytics, or duplicate the vendor's commerce services.

## Decisions

- Build one macOS 13.5+ Swift app with AppKit menus, lightweight overlays and lazy windows. Share a SwiftUI lighting panel between the sidebar window and the status item popover. Render the landscape from reusable paths when state changes, with short transitions disabled under Reduce Motion.
- Keep per-display sessions. A tiny persistent extended-range surface requests headroom. Sample during activation, bound retries, scale a captured neutral transfer table, and compare before restoring. Full desktop capture would introduce persistent GPU work and sensitive screen data.
- Use passive windows for Eclipse, the comparison mask and the light border. Track the focused window only in focus mode. Keep a single control model for menu, keyboard and App Intents.
- Subscribe to workspace and power notifications. Coalesce topology transitions and schedule one-shot expiration. Run no permanent animation loop. Compare idle and enabled snapshots on this machine. A measured color table is evidence of software output, while physical luminance requires instrumentation.

## Risks / Trade-offs

- Changing headroom or color tools can invalidate a gain. Recheck readiness and avoid clobbering changes owned by others.
- DisplayServices is a private system interface. Load available symbols at runtime and keep native hardware controls usable when absent.
- App permissions and login registration depend on installation and signing. Surface failures in context. Keep all access optional until used.
- Active-window masking and half-screen attenuation approximate a local gain with compositing. Document limits explicitly.

## Migration Plan

Build a locally signed app in the project, run it directly, then quit to restore output. No existing settings or files need migration. Login registration is opt-in.
