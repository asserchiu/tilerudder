# Development

TileRudder uses Swift, AppKit, and the public Accessibility API without third-party dependencies. See the [README](../README.md) for system requirements and first-run setup.

Run the following commands from the repository root on macOS with Xcode or Command Line Tools installed. Scripts invoke `swiftc` directly in Swift 5 language mode with an explicit SDK.

## Build the app

```bash
# Current machine's architecture, Release configuration.
bash scripts/build-app.sh

# Separate Intel bundle.
TARGET_ARCH=x86_64 DIST_DIR=dist/intel bash scripts/build-app.sh

# Debug configuration.
CONFIGURATION=Debug bash scripts/build-app.sh
```

Each bundle contains one architecture. Local output defaults to `dist/TileRudder.app`. Builds use ad-hoc signing unless `SIGN_IDENTITY` selects an existing keychain identity. Packaging does not notarize the app; generated ZIPs are development/test artifacts.

## CI and packaging

Run on a macOS runner:

```bash
bash scripts/ci.sh

# Intel runner, or Apple Silicon with Rosetta already installed:
TARGET_ARCH=x86_64 TEST_ARCH=x86_64 bash scripts/ci.sh
```

The CI entry point checks shell syntax, runs logic and off-screen grid interaction tests, builds the app, verifies its bundle identity, signature, CPU architecture, and minimum OS in both the plist and Mach-O executable, then creates a ZIP and SHA-256 checksum. Swift compiler and linker warnings fail the build. A failed build does not replace the previous app bundle.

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

Paths with spaces are supported. Relative paths resolve from the repository root, and scripts can be invoked from another working directory. Cross-building does not automatically run target-architecture tests: use `TEST_ARCH` explicitly. Running Intel tests on Apple Silicon requires an already installed Rosetta; scripts never install it and fail if the executable cannot run.

`Resources/Info.plist` is the single source for the app identity, version, and OS support policy. `LSMinimumSystemVersion` sets the default minimum; `LSMinimumSystemVersionByArchitecture` sets Intel to 14.0. Build scripts use that policy for both the compiler target and generated bundle metadata. `scripts/common.sh` owns the shared compiler flags and toolchain lookup.

Builds stamp `TileRudderSourceRevision` into the output plist before signing. It contains the full Git commit, with `-dirty` when tracked or untracked files under `Sources/`, `Resources/`, or `scripts/` differ from HEAD. Ignored outputs, documentation, and local handoff files do not affect it. Source exports without their own Git checkout use `unknown`. The app reads this metadata from its own bundle; it does not invoke Git at runtime.

Pin the runner/Xcode version in the eventual CI configuration. The scripts fix the build procedure and language mode, but do not download or pin a compiler themselves; actual Swift and SDK versions are recorded in `toolchain.txt`.

## Tests and diagnostics

```bash
bash scripts/test.sh
TEST_ARCH=x86_64 bash scripts/test.sh
bash scripts/build-fixture.sh
```

The 18 logic checks cover geometry, grid selections and shared boundaries, display selection and transfer, presets, shortcut defaults and key labels, and shortcut pause state. Another 13 AppKit checks exercise the grid picker off-screen, including hover and drag preview, release, cancellation, and row/column activation. They deliver events directly to test views without global input or Accessibility permission; the AppKit checks require a macOS GUI session. The fixture uses the host architecture. Its build prints its launch command; the blank test window logs only its own geometry and display bounds to a local JSON file.

Use the [manual checklist](verification.md) for GUI behavior, permissions, and login startup on each target architecture and OS. It uses physical keyboard input rather than scripted global keystrokes.

Quit any running instance before launching a diagnostic session:

```bash
open 'dist/TileRudder.app' --args --diagnostics
```

Diagnostic logs include actions, process IDs, and window geometry, not window titles or content.

## Source layout

Swift source files are under `Sources/TileRudder/`.

- `InterfaceStyle.swift`: shared spacing, typography, and settings/panel dimensions; list and window heights derive from these values.
- `Preferences.swift`, `Panel.swift`, `MenuIcons.swift`: UI behavior and component-specific drawing.
- `GridPicker.swift`: grid selection controls, drag tracking, and preview callbacks.
- `HoverButton.swift`: shared pointer tracking for layout and grid buttons.
- `Layout.swift`, `WindowManager.swift`: geometry and Accessibility operations.
- `Settings.swift`, `HotKeys.swift`, `main.swift`: persistence, global shortcuts, and app lifecycle.
- `Resources/Info.plist`: app metadata and deployment policy.
- `scripts/`: shared build configuration, build/test/verification/fixture entry points, and CI packaging.
