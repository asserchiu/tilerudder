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

Upload this directory as the CI artifact. CI does not launch the app, register login items, or change user preferences. GitHub Actions runs the same script on pushes to `main`, pull requests targeting `main`, version-tag pushes, and manual workflow runs.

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

The workflow uses `macos-15` for native arm64 tests and `macos-15-intel` for native x86_64 tests, with Actions pinned to full commit hashes. Runner images can update their default Xcode; actual Swift and SDK versions are recorded in `toolchain.txt`. These CI runs do not replace GUI acceptance on the minimum supported macOS versions.

## Versions and GitHub Releases

`Resources/Info.plist` remains the version source of truth. The first release is **v0.1.0**, build **1**; adding the release workflow alone does not bump the app version. Version tags must be exactly `vX.Y.Z` and match `CFBundleShortVersionString`. Prerelease tags such as `v0.2.0-rc.1` are not supported by this workflow yet.

Choose the next version explicitly:

| Change | Command | Example from 0.1.0 |
| --- | --- | --- |
| Bug fix or maintenance release | `bash scripts/release-version.sh bump patch` | 0.1.1 |
| New user-facing functionality | `bash scripts/release-version.sh bump minor` | 0.2.0 |
| Stable 1.0 milestone; subsequent incompatible changes | `bash scripts/release-version.sh bump major` | 1.0.0 |

Each bump also increments `CFBundleVersion` by one. During 0.x development, use a minor bump for incompatible changes; reserve 1.0 for the stable milestone. Routine commits and CI reruns do not change either number. Once a version is published, use a new version for replacement binaries instead of moving its tag or overwriting its assets.

For the first release, after committing the workflow and passing CI/manual acceptance:

```bash
bash scripts/release-version.sh check v0.1.0
git push origin main
git tag --annotate v0.1.0 --message 'TileRudder v0.1.0'
git push origin v0.1.0
```

For later releases, run the appropriate bump command, review and commit `Resources/Info.plist` with a `Changelog: other` trailer, then use its new version in the tag commands. The bump helper edits only the plist; it never commits, tags, or pushes. Resolve any non-fast-forward branch push before pushing the tag; never force-push as part of the release workflow.

The [CI and Release workflow](../.github/workflows/release.yml) validates the tag before building, runs both architecture jobs, and checks that the embedded revision is the clean checked-out commit. Each job uploads its ZIP/checksum and separate diagnostic logs. Only a successful **tag push** run can publish a GitHub Release; pull requests, branch pushes, and manual runs produce CI artifacts only.

The publishing job downloads those exact packages, rechecks both SHA-256 checksums, and creates a Release with generated notes and four assets:

- `TileRudder-arm64.zip` and `TileRudder-arm64.zip.sha256`
- `TileRudder-x86_64.zip` and `TileRudder-x86_64.zip.sha256`

It uses GitHub's built-in `GITHUB_TOKEN`; only the publishing job has `contents: write`. No personal access token is required. The workflow does not install a Developer ID certificate or notarize the app: published ZIPs are ad-hoc-signed test builds, and release notes state this explicitly. Signing/notarization can be added separately when credentials are available.

An existing Release causes publishing to fail rather than overwrite its files. If an upload failed and left an incomplete draft, inspect and remove that draft in GitHub before rerunning the failed job; keep the original tag unchanged. Local CI requires Python 3 for release-control tests; the `gh` CLI is needed only for publishing and is supplied by the GitHub-hosted Linux runner.

## Introduction-page screenshots

Run `bash scripts/screenshots.sh` in a logged-in macOS GUI session to generate seven originals, three presentation composites, and one grid-selection/preview illustration in `.build/screenshots/output/`. AppKit handles capture and composition without third-party imaging tools. The separate helper does not launch the normal app or register its shortcuts. See [screenshot tooling](../Tools/Screenshots/README.md) for output names, fixture states, and suggested page layout.

## Tests and diagnostics

```bash
bash scripts/test.sh
TEST_ARCH=x86_64 bash scripts/test.sh
bash scripts/build-fixture.sh
```

CI also runs seven release-control tests in temporary directories with a mocked GitHub CLI; they never publish or change the source version.

The logic checks cover geometry, grid selections and shared boundaries, display selection and transfer, presets, shortcuts, and settings round trips in memory. The runner compares declared tests with their PASS output.

The AppKit checks require a macOS GUI session. They call hover handlers directly and route local mouse and Space events through a hidden window to verify hit testing, drag previews, cancellation, and mouse and keyboard selection of rows, columns, and cells. They use no global input or Accessibility permission.

The fixture uses the host architecture. Its build prints its launch command; the blank test window logs only its own geometry and display bounds to a local JSON file.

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

## References

- [GitHub-hosted runners](https://docs.github.com/en/actions/reference/runners/github-hosted-runners) — runner labels and CPU architecture used by the build matrix.
- [GitHub CLI: release create](https://cli.github.com/manual/gh_release_create) — existing-tag verification, generated notes, and release asset upload behavior.
