# TileRudder

[台灣正體中文](README.zh-TW.md)

A native macOS menu bar window manager. Arrange windows with keyboard shortcuts or a visual layout panel: halves, corners, maximize, custom centered sizes, moving between displays, and undo.

No accounts, telemetry, or network access. The app interface is in English.

Select cells, preview the requested window area, then release to apply. This illustration combines the real panel with an example display, rather than capturing a live desktop.

![Grid selection and corresponding display-area preview](docs/images/grid-preview.png)

## Requirements

| Mac | Minimum macOS |
| --- | --- |
| Apple Silicon (`arm64`) | macOS 13 |
| Intel (`x86_64`) | macOS 14 |

## Download and get started

Download the ZIP for your Mac and its matching `.sha256` file from the [latest Release download page](https://github.com/asserchiu/tilerudder/releases/latest):

- Apple Silicon: `TileRudder-arm64.zip`.
- Intel: `TileRudder-x86_64.zip`.

Check the chip or processor in Apple menu → About This Mac if you are unsure. The SHA-256 file lets you verify download integrity; see the [verification instructions](docs/development.md#versions-and-github-releases). Extract the ZIP to get `TileRudder.app`.

Release builds are ad-hoc signed and not notarized by Apple; macOS may warn or block opening them. Verify that your download comes from this project's Release page.

1. Move the app to a permanent location, such as Applications, then open it.
2. From the menu bar, open **Settings → System → Open Accessibility Settings…** and allow TileRudder in macOS Accessibility settings. Return to the app and choose **Check Access**.
3. Disable conflicting shortcuts in other window managers. If a shortcut was previously occupied, choose **Re-register Shortcuts** from the menu bar.
4. Select a window in another app, then use a shortcut or choose **Layout Panel** from the menu bar.

To build from source instead, see the [development guide](docs/development.md#build-the-app). Rebuilding or moving the app may require granting Accessibility access again.

## Default shortcuts

⌃ = Control, ⌥ = Option, ⌘ = Command.


| Action | Shortcut |
| --- | --- |
| Left / right / top / bottom half | `⌃⌥⌘` + arrow |
| Top left / top right / bottom left / bottom right | `⌃⌥⌘` + `U` / `I` / `J` / `K` |
| Maximize | `⌃⌥⌘M` |
| Center and resize | `⌃⌥⌘C` |
| Previous / next display | `⌃⌥` + left / right arrow |
| Undo | `⌃⌥⌘/` |
| Toggle layout panel | `⌃⌥⌘Space` |

Record shortcuts in **Settings → Shortcuts**. Escape cancels recording. Duplicate combinations within the app are rejected; registration conflicts with other apps appear in the menu. Key names follow physical US keyboard positions. Main Return and keypad Enter are labeled separately.

Maximize fills the current desktop's usable area without entering a separate macOS full-screen Space.

## Layout panel and saved sizes

Switch between **Quick layouts**, **3 × 3**, and **4 × 4**. Quick layouts provides nine spatially arranged buttons for halves, corners, and maximize. In a grid, click a cell, use **Row** or **Col** to select a whole row or column, or drag across cells to select a rectangle. Hovering and dragging preview the requested area on the target display without moving the window. Releasing the mouse applies the selection and closes the panel; releasing outside the grid cancels a cell drag.

Left to right: Quick layouts, 3 × 3, and 4 × 4. Open the image for full resolution.

[![Three layout panel modes side by side](docs/images/panel.png)](docs/images/panel.png)

**Center presets…** also previews sizes as you hover over entries or select them with arrow keys. Escape, closing the panel, or clicking another app cancels it. The panel remembers the original target window and retains its layout mode until the app quits. Grid placements support Undo, just like quick layouts.

Center defaults to **1280 × 800 logical points**, not physical Retina pixels. In **Settings → Layout**, choose fixed dimensions or display percentages. **Set as Default** changes the Center shortcut's size; **Save Preset** adds a size to the panel. Fresh settings include 75% and 90% presets.

Reorder saved sizes with ↑ / ↓, or use **Auto Sort** to group Points before Percent of Display, then sort by width and height in ascending order. The panel uses the saved order.

Settings, left to right: Layout (sizes and presets), Shortcuts (key combinations), and System (Accessibility access and login startup). These images use example settings; permission status on your Mac may differ. Open the image for full resolution.

[![Layout, Shortcuts, and System settings pages](docs/images/settings.png)](docs/images/settings.png)

## Login startup and shortcut suspension

Enable **Settings → System → Launch at Login** to start TileRudder when you log in. If macOS requires approval, follow the link to Login Items Settings. Disabling this option does not quit the running app.

The menu offers **Disable Shortcuts**, pauses of 30 seconds / 1 minute / 5 minutes, and **Resume Shortcuts Now**. Disabled shortcuts dim the icon; temporary pauses show a countdown. Menu and panel clicks remain available. Editing or re-registering shortcuts does not cancel suspension. Pause time includes time spent asleep or with the app closed.

The menu provides direct layouts, shortcut suspension, settings, and copyable version information.

Click the version at the bottom of the menu to copy the version, build, full commit, CPU architecture, and macOS version for a bug report. A `dirty` suffix identifies a build with uncommitted app/build inputs; `unknown` means the source revision was unavailable. Copying needs no additional permission.

<img src="docs/images/menu.png" alt="TileRudder menu" width="360">

## Behavior and limits

- Layouts respect the menu bar and Dock.
- Displays are ordered left to right, then top to bottom, and wrap at either end. Moving between displays preserves relative position and size.
- Undo retains up to 30 operations and skips closed windows.
- Apps with fixed or minimum window sizes may not exactly match a layout; previews show the requested area.
- Native full-screen windows and moving windows between Spaces are not supported.
- There is no auto-update mechanism.

## Development

See the [development guide](docs/development.md) for build configuration, CI packaging, tests, and diagnostics, and the [manual verification checklist](docs/verification.md) for testing on a target Mac.
