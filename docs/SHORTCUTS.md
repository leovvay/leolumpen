# Native Shortcuts actions

Find these actions under LeoLumpen in the macOS Shortcuts action library once the system has indexed the application.

| Action | Parameter | Behavior |
|---|---|---|
| Set Boost | On, Off or Toggle | Enables or disables Boost. Enabling replaces Eclipse. |
| Set Eclipse | On, Off or Toggle | Enables or disables dimming. Enabling replaces Boost. |
| Set Ring Light | On, Off or Toggle | Controls the border independently. |
| Choose Boost Area | Entire Screen, Split Screen or Active Window | Saves the chosen area and requests Boost. Power rules still apply. |
| Set Lighting Level | 0–100 percent, default 50 | Sets the intensity of the active mode. A larger value means extra light for Boost or more dimming for Eclipse. |
| Increase Brightness | Fine Adjustment, default off | Steps up in the current range. |
| Decrease Brightness | Fine Adjustment, default off | Steps down in the current range. |
| Stop All Lighting | None | Stops Boost, Eclipse and Ring Light and restores owned changes. |

The three switch actions default to On. Off leaves other modes alone. A normal step is 1/16 of a range and a fine step is 1/64.

Each action returns a status string. An immediate policy block can raise an error. HDR activation is asynchronous, so “Waiting for HDR…” indicates a pending request. If the level is outside its accepted range or no mode is active, Set Lighting Level reports an error.

For a simple workflow, turn Boost on and set Lighting Level to 45. Run Stop All Lighting to restore the previous output. Active Window uses the same fallback as the menu and requests no additional permissions.

Xcode produced descriptors for all eight actions in the signed release. Running a saved shortcut through the Shortcuts app remains unverified.
