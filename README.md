# TileRudder

[台灣正體中文](README.zh-TW.md)

A native macOS menu bar window manager built with Swift, AppKit, and the public Accessibility API. No third-party dependencies, accounts, telemetry, or network access.

Arrange windows with keyboard shortcuts or a visual layout panel. TileRudder supports halves, corners, maximize, custom centered sizes, moving between displays, and undo.

## Supported targets

| Download/build architecture | Minimum macOS |
| --- | --- |
| Apple Silicon (`arm64`) | macOS 13 Ventura |
| Intel (`x86_64`) | macOS 14 Sonoma |

Each build contains one architecture. Intel builds run natively on Intel Macs; Rosetta is not required there. Mojave is not supported.

Intel compilation, packaging, and logic tests under Rosetta have been checked on an Apple Silicon development machine. The previous macOS 15-targeted build has a preliminary positive user report on Intel Sequoia; observation is ongoing, not a completed acceptance test. **GUI testing of the macOS 14-targeted build on Intel Sonoma is still required**; see the [manual verification checklist](docs/verification.md). A successful cross-build is not a substitute for testing on the target OS.

## Build and run

Use a Mac with Xcode or Command Line Tools installed. Scripts invoke `swiftc` directly in Swift 5 language mode with an explicit SDK. This avoids a SwiftPM manifest-library mismatch encountered on the development machine.

```bash
# Build for the current machine.
bash scripts/build-app.sh
open 'dist/TileRudder.app'

# Build a separate Intel Sonoma-or-later bundle from either architecture.
TARGET_ARCH=x86_64 DIST_DIR=dist/intel bash scripts/build-app.sh
```

Place the app in a stable location before granting permissions or enabling Launch at Login. Quit other window managers or disable conflicting shortcuts. In **Settings → System**, open Accessibility Settings, allow TileRudder, and choose **Check Access**. Use **Re-register Shortcuts** if a combination was previously occupied.

Local builds use ad-hoc signing by default. Rebuilding or moving the app can require granting Accessibility access again. `SIGN_IDENTITY` can select an existing signing identity; scripts do not change permissions, install certificates, or notarize the app. These ZIPs are development/test artifacts, not notarized public releases.

## CI and packaging

Run on a macOS runner:

```bash
bash scripts/ci.sh

# Intel runner, or Apple Silicon with Rosetta already installed:
TARGET_ARCH=x86_64 TEST_ARCH=x86_64 bash scripts/ci.sh
```

The CI entry point checks shell syntax, runs logic tests, builds the app, verifies its bundle identity, signature, CPU architecture, and minimum OS in both the plist and Mach-O executable, then creates a ZIP and SHA-256 checksum. Swift compiler and linker warnings fail the build. A failed build does not replace the previous app bundle.

Outputs are isolated by architecture in `.build/ci/<architecture>/artifacts/`:

- `TileRudder.app`
- `TileRudder-arm64.zip` or `TileRudder-x86_64.zip`, plus `.sha256`
- `toolchain.txt`, `tests.log`, and `build.log`

Upload this directory as the CI artifact. CI does not launch the app, register login items, or change user preferences. No hosted CI provider is configured yet.

| Variable | Default and purpose |
| --- | --- |
| `TARGET_ARCH` | Host architecture; accepts `arm64` or `x86_64`. Controls the app build. |
| `TEST_ARCH` | Host architecture; accepts `arm64` or `x86_64`. Controls the logic test executable. |
| `CONFIGURATION` | `Release` (`-O`) or `Debug` (`-Onone -g`). Tests always use `-Onone` to retain assertions. |
| `BUILD_DIR` | `.build` locally; `.build/ci/<architecture>` in CI. |
| `DIST_DIR` | `dist` locally; `$BUILD_DIR/artifacts` in CI. |
| `SIGN_IDENTITY` | `-` for ad-hoc signing; optionally an existing keychain identity. |
| `DEVELOPER_DIR` | System-selected developer directory; set it to pin Xcode in CI. |

Paths with spaces are supported. Relative paths resolve from the repository root, and scripts can be invoked from another working directory. Cross-building does not automatically run target-architecture tests: use `TEST_ARCH` explicitly. Running Intel tests on Apple Silicon requires an already installed Rosetta; scripts never install it and fail if the executable cannot run. The fixture always uses the host architecture.

`Resources/Info.plist` is the single source for the app identity, version, and OS support policy. `LSMinimumSystemVersion` sets the default minimum; `LSMinimumSystemVersionByArchitecture` sets Intel to 14.0. Build scripts use that policy for both the compiler target and generated bundle metadata. `scripts/common.sh` owns the shared compiler flags and toolchain lookup.

The Intel Sonoma deployment target avoids requesting older Swift compatibility libraries missing from this machine's Intel toolchain. No compatibility libraries are stripped and no linker warnings are ignored. This does not add support for Intel macOS 13.

Pin the runner/Xcode version in the eventual CI configuration. The scripts fix the build procedure and language mode, but do not download or pin a compiler themselves; actual Swift and SDK versions are recorded in `toolchain.txt`.

## Default shortcuts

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

The panel provides nine spatially arranged buttons. Hover to preview; click to apply. Center presets also preview as you hover over their menu entries or select them with arrow keys. Escape, closing the panel, or clicking another app cancels it. The panel remembers the original target window.

Center defaults to **1280 × 800 logical points**, not physical Retina pixels. **Settings → Layout** supports fixed dimensions or display percentages. **Set as Default** changes the Center shortcut; **Save Preset** adds a size to the panel. Fresh settings include 75% and 90% presets.

Saved sizes use a five-row scrolling table. Move entries with ↑ / ↓, or use **Auto Sort** to group Points before Percent of Display, then sort numerically by width and height. The saved order is used by the panel. Settings window height adapts to each tab.

## System settings and shortcut suspension

**Settings → System** combines Accessibility access and **Launch at Login**. Login startup uses `SMAppService.mainApp`, reads the actual system state, and links to Login Items Settings when approval is needed. It is not automatically enabled. Disabling it does not quit the running app.

The menu offers **Disable Shortcuts**, pauses of 30 seconds / 1 minute / 5 minutes, and **Resume Shortcuts Now**. Disabled shortcuts dim the icon; temporary pauses show a countdown above it. Pauses use a saved deadline, including time spent asleep or with the app closed. Menu and panel clicks remain available. Editing shortcuts or re-registering them does not cancel suspension.

Preferences stay in `com.asserchiu.tilerudder` UserDefaults, with the same domain on both architectures.

## Behavior and limits

- Layouts respect the menu bar and Dock through each display's usable frame.
- Displays are ordered left to right, then top to bottom, and wrap at either end.
- Moving between displays preserves relative position and size.
- Undo retains up to 30 operations and skips closed windows.
- Window updates are asynchronous: the app checks both position and size and retries for about one second. A new operation cancels previous retries.
- Apps with fixed/minimum sizes may not exactly match a layout; previews show the requested area.
- Native full-screen windows and moving windows between Spaces are not supported.
- There is no auto-update mechanism.

## Tests and diagnostics

```bash
bash scripts/test.sh
TEST_ARCH=x86_64 bash scripts/test.sh
bash scripts/build-fixture.sh
```

The 14 logic checks cover geometry, display selection and transfer, presets, shortcut defaults and key labels, and shortcut pause state. They need neither GUI automation nor Accessibility permission. The fixture build prints its launch command; the blank test window logs only its own geometry and display bounds to a local JSON file.

Use the [manual checklist](docs/verification.md) for GUI behavior, permissions, login startup, and Intel Sonoma/Sequoia acceptance. It uses physical keyboard input rather than scripted global keystrokes.

```bash
open 'dist/TileRudder.app' --args --diagnostics
```

Diagnostic logs include actions, process IDs, and window geometry, not window titles or content.

## Source layout

- `InterfaceStyle.swift`: shared spacing, typography, and settings/panel dimensions; list and window heights derive from these values.
- `Preferences.swift`, `Panel.swift`, `MenuIcons.swift`: UI behavior and component-specific drawing.
- `Layout.swift`, `WindowManager.swift`: geometry and Accessibility operations.
- `Settings.swift`, `HotKeys.swift`, `main.swift`: persistence, global shortcuts, and app lifecycle.
- `Resources/Info.plist`: app metadata and deployment policy.
- `scripts/`: shared build configuration, build/test/verification/fixture entry points, and CI packaging.

The default workflow was inspired by SizeUp, with UIJK corner shortcuts inspired by Rectangle. The original third-party SizeUp download is not part of this repository's source or build.
