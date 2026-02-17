# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

BetterCmdTab is a macOS application that replaces the default Cmd+Tab window switcher. It intercepts keyboard events at the HID level (before WindowServer) using `CGEvent.tapCreate()` and presents a custom switcher UI. Runs as a background app (no dock icon, `LSUIElement`).

**Requirements:** macOS 13.0+, Swift 5.0+, Accessibility and Input Monitoring permissions.

## Build Commands

```bash
make          # Build the .app bundle (swiftc + codesign + bundle)
make run      # Build and launch
make install  # Copy to /Applications/
make clean    # Remove build/
```

No Xcode build required — the Makefile compiles directly with `swiftc` using Cocoa and ApplicationServices frameworks.

## Architecture

All source files are in `BetterCmdTab/BetterCmdTab/`. No storyboards/XIBs — all UI is programmatic.

**Event flow:** `KeyboardEventHandler` (HID event tap) → `KeyboardEventHandlerDelegate` protocol → `AppDelegate` → `SwitcherPanel`/`WindowManager`

- **`main.swift`** — Entry point, creates NSApplication and AppDelegate
- **`AppDelegate.swift`** — Central controller: status bar menu, permission polling, event tap lifecycle. Implements `KeyboardEventHandlerDelegate` to bridge keyboard events to UI actions
- **`KeyboardEventHandler.swift`** — Intercepts Cmd+Tab at `cghidEventTap` level, consumes events (returns nil) to prevent default behavior. State machine with `isSwitcherActive` flag
- **`WindowManager.swift`** — Hybrid approach: CGWindowList (public API) for z-order discovery + Accessibility API (`AXUIElement`) for metadata/control. Uses private `_AXUIElementGetWindow()` for ID mapping
- **`SwitcherPanel.swift`** — Non-activating NSPanel rendered on all spaces. Custom `SwitcherView` with manual drawing (icons, titles, selection highlight). Hardcoded metrics: 500pt width, 36pt rows, 24x24 icons
- **`WindowInfo.swift`** — Data model for window entries
- **`PermissionHelper.swift`** — Checks/requests Accessibility and Input Monitoring permissions
- **`LaunchAgentHelper.swift`** — Manages `~/Library/LaunchAgents/com.yuji.BetterCmdTab.plist` for login launch

**Threading:** Event tap callbacks dispatch to main queue via `DispatchQueue.main.async` for UI updates.

## Key Implementation Notes

- Event tap uses `headInsertEventTap` placement to intercept before other consumers
- Window list filters: on-screen, normal layer (0), non-zero dimensions, excludes self
- Default selection is index 1 (second window) when switcher opens
- App sandbox is disabled (entitlements) — required for HID event tapping and accessibility
- Bundle ID: `com.yuji.BetterCmdTab`
