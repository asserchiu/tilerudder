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

1. Check the chip or processor in Apple menu → About This Mac, then download the matching ZIP from the [latest Release download page](https://github.com/asserchiu/tilerudder/releases/latest):
   - Apple Silicon (the chip is named Apple M1, M2, and so on): `TileRudder-arm64.zip`.
   - Intel: `TileRudder-x86_64.zip`.
2. To check the file first, keep the ZIP and see [Check the download](#check-the-download-optional) below; otherwise, skip this. If your browser did not extract the ZIP automatically, double-click it to get `TileRudder.app`.
3. Move `TileRudder.app` to a permanent location, such as Applications, then open it. Release builds are not notarized by Apple, so macOS may block them. If that happens, confirm that the file came from this project's Release page, then go to **System Settings → Privacy & Security** and click **Open Anyway** and follow the prompts.
4. The first launch opens the **System** tab of the settings window. Click **Open Accessibility Settings…**, allow TileRudder in macOS Accessibility settings, then return to the app and click **Check Access**. Setup is complete when it shows **Accessibility access is enabled**. If the window does not appear, click the TileRudder icon in the menu bar at the top of the screen (a rectangle divided into four), choose **Settings…**, then switch to the **System** tab.
5. Select a window in another app and press `⌃⌥⌘←` (Control + Option + Command + left arrow). If the window moves to the left half of the screen, everything works. You can also choose **Layout Panel** from the menu bar and pick a position with the mouse.

If a shortcut does nothing, or also triggers another window manager, disable the same shortcut in that tool, then choose **Re-register Shortcuts** from the TileRudder menu. Moving the app may require granting Accessibility access again.

### Check the download (optional)

This step only checks whether the ZIP was damaged while downloading; skipping it does not affect installation. Keep the ZIP, and download the matching `.sha256` file from the same Release page. If both files are in Downloads, open Terminal and run the command for your Mac.

Apple Silicon:

```bash
cd ~/Downloads
shasum -a 256 -c TileRudder-arm64.zip.sha256
```

Intel:

```bash
cd ~/Downloads
shasum -a 256 -c TileRudder-x86_64.zip.sha256
```

What the result means:

- `OK`: the file is intact.
- `No such file or directory`: a file is missing. Check that the ZIP and `.sha256` are both in Downloads; your browser may have moved the ZIP to the Trash after extracting it.
- `FAILED` without that message: the file may be damaged. Download it again.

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

To change a shortcut, click it in **Settings → Shortcuts** and press a new combination; Escape cancels. Combinations must include Control, Option, or Command and cannot duplicate another TileRudder shortcut.

If any shortcuts cannot be registered, the menu shows how many; click it to see which ones. However, not every conflict with another app can be detected.

Key names follow physical US keyboard positions. Main Return and keypad Enter are labeled separately.

Maximize fills the current desktop's usable area without switching to macOS full-screen mode.

## Layout panel and saved sizes

Switch between **Quick layouts**, **3 × 3**, and **4 × 4**. Quick layouts provides nine spatially arranged buttons for halves, corners, and maximize.

In a 3 × 3 or 4 × 4 grid, select an area in one of three ways:

- Click a cell.
- Use **Row** or **Col** to select a whole row or column.
- Drag across cells to select a rectangle. For example, selecting the two right columns of a 3 × 3 grid fills the right two-thirds of the display.

Hovering and dragging preview the selected area on the target display without moving the window. Releasing the mouse applies the selection and closes the panel; releasing outside the grid cancels a cell drag.

Left to right: Quick layouts, 3 × 3, and 4 × 4. Open the image for full resolution.

[![Three layout panel modes side by side](docs/images/panel.png)](docs/images/panel.png)

The panel's **Center presets…** menu centers the window at a saved size. It also previews sizes as you hover over entries or select them with arrow keys.

Escape, closing the panel, or clicking another app closes the panel without applying anything. While open, the panel remembers the original target window; the chosen layout mode is kept until the app quits. After applying a grid placement, you can also use Undo (`⌃⌥⌘/`).

Center defaults to **1280 × 800 logical points**, not physical Retina pixels. In **Settings → Layout**, enter a width and height, choose fixed dimensions (**Points**) or display percentages (**Percent of Display**), then pick how to use them:

- **Set as Default** changes the Center size for the shortcut, menu, and panel.
- **Save Preset** adds it to **Saved sizes**, available from **Center presets…** in the panel.

The initial saved sizes are 1280 × 800, 75%, and 90%.

Reorder saved sizes with ↑ / ↓, or use **Auto Sort** to group fixed dimensions before display percentages, then sort by width and height in ascending order. The panel uses the saved order.

Settings, left to right: Layout (sizes and presets), Shortcuts (key combinations), and System (Accessibility access and login startup). These images use example settings; permission status on your Mac may differ. Open the image for full resolution.

[![Layout, Shortcuts, and System settings pages](docs/images/settings.png)](docs/images/settings.png)

## Login startup and shortcut suspension

Enable **Settings → System → Launch at Login** to start TileRudder when you log in. If macOS requires approval, click **Open Login Items Settings…** to approve it. Disabling this option does not quit the running app.

To stop shortcuts from acting, choose one of these from the menu:

- **Disable**: choose **Disable Shortcuts**. They stay off until you choose **Enable Shortcuts**.
- **Pause**: choose **Pause for…** 30 seconds, 1 minute, or 5 minutes. They resume automatically, or earlier if you choose **Resume Shortcuts Now**. Pause time includes time spent asleep or with the app closed.

Both dim the menu bar icon; a pause also shows a countdown. The menu and layout panel still work with the mouse. Editing or re-registering shortcuts does not end a disable or pause.

## Menu and version information

The menu provides direct layouts, shortcut disabling and pausing, settings, and copyable version information.

Click the version at the bottom of the menu to copy the version, build, full commit, CPU architecture, and macOS version for a bug report. A `dirty` suffix identifies a build with uncommitted changes to the app, resources, or build scripts; `unknown` means the source revision was unavailable. Copying needs no additional permission.

<img src="docs/images/menu.png" alt="TileRudder menu" width="360">

## Behavior and limits

- Layouts respect the menu bar and Dock.
- Displays are ordered left to right, then top to bottom, and wrap at either end. Moving between displays preserves relative position and size.
- Undo covers up to 30 operations and skips closed windows.
- Apps with fixed or minimum window sizes may not exactly match a layout; previews show the selected area.
- Native full-screen windows and moving windows between desktops (Spaces) are not supported.
- There is no auto-update mechanism.

## Development

To build from source, see the [build instructions](docs/development.md#build-the-app). Rebuilding the app may require granting Accessibility access again.

See the [development guide](docs/development.md) for build configuration, CI packaging, tests, and diagnostics, and the [manual verification checklist](docs/verification.md) for testing on a target Mac.
