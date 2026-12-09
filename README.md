# TabsToTouchBar

A lightweight, native macOS menu-bar utility that brings your active browser window's tabs to the Touch Bar — either as a flat **All Tabs** strip or **grouped by website**.

## Features

- **Collapsible Control Strip Integration**: Starts collapsed as a compact `‹` button on the right side of the Touch Bar when a browser is frontmost, expands full-width when tapped, and remembers your open/collapsed state across browser switches. Automatically hides in non-browser apps.
- **Two Views (`All Tabs` & `Websites`)**:
  - **All Tabs** *(default)*: Shows every tab in the active browser window in browser order.
  - **Websites** *(tap `←`)*: Groups tabs by host (stripping `www.`, treating `file://` as `Local Files`, ignoring New Tab / Start Page tabs) and sorts them alphabetically with an `All Tabs` pill pinned first on the left.
  - Tapping a 1-tab website jumps straight to that tab; tapping a 2+ tab website opens its tab list.
- **Live Finger Scrubbing**: Slide your finger across the Touch Bar to scrub through tabs with a 40ms settle delay, edge auto-scrolling, and a wider active tab pill.
- **1-Second Hold-to-Close (`×`)**: Hold `×` for 1 second (with an animated red fill) to close a tab without accidental taps. `×` appears on all tabs when wide enough, or on the active tab when tabs are narrow.
- **Low Resource Usage**: Zero polling when collapsed or outside a browser, adaptive `0.6s → 2.5s` polling when expanded, pre-compiled `OSAScript` (`OSAKit`) queries, and memory + disk-cached favicons with instant monogram fallbacks.

## Supported Browsers

- Google Chrome & Chrome Canary
- Safari & Safari Technology Preview
- Brave
- Microsoft Edge
- Arc
- Vivaldi
- Chromium

## Requirements

- macOS 13.0+ (Ventura or later) on a Mac with a Touch Bar
- Xcode Command Line Tools (Swift 5.8+)

## Build & Install

```bash
# Build and install to /Applications/TabsToTouchBar.app
make install

# Launch the app
open /Applications/TabsToTouchBar.app
```

Or build locally without installing:

```bash
make build
open build/TabsToTouchBar.app
```

To run the core unit tests:

```bash
make test
```

To uninstall:

```bash
make uninstall
```

## Permissions

On first use with a browser, macOS will prompt for **Automation** permission so TabsToTouchBar can read, switch, and close tabs in that browser. You can manage this anytime in **System Settings → Privacy & Security → Automation**.
