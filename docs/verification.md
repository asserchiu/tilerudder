# Manual verification

Run this checklist on the target Mac and macOS version. Supported architectures and minimum versions are listed in the [README](../README.md#requirements). Automated tests and cross-building do not verify GUI behavior, Accessibility consent, or login startup on another OS or machine.

Use a blank window and physical keyboard input. Save your work before any login test.

## Prepare a package

On a Mac with developer tools installed, run one of these commands from the repository root:

```bash
# Apple Silicon package.
TARGET_ARCH=arm64 bash scripts/ci.sh

# Intel package.
TARGET_ARCH=x86_64 bash scripts/ci.sh
```

These commands run logic tests for the build machine's architecture. To run Intel logic tests as well, set `TEST_ARCH=x86_64`; executing them on Apple Silicon requires Rosetta. See the [development guide](development.md#ci-and-packaging) for build options.

Transfer the matching ZIP and `.sha256` file from `.build/ci/<architecture>/artifacts/` to the target Mac. In the directory containing both files, run the matching checksum command:

```bash
# Apple Silicon package.
shasum -a 256 -c TileRudder-arm64.zip.sha256

# Intel package.
shasum -a 256 -c TileRudder-x86_64.zip.sha256
```

Extract the app to a permanent location, then follow the README's first-run permission steps. Record macOS version, CPU architecture, app version, and ZIP checksum with the results. Mark unavailable hardware-dependent checks as not tested.

## Checklist

- [ ] The version item at the bottom of the menu copies version/build, full commit, architecture, and macOS version; a confirmation appears without requesting new permissions.
- [ ] App opens with the TileRudder menu bar icon and Settings window.
- [ ] Grant Accessibility permission; Check Access reflects its actual state.
- [ ] Each half, corner, maximize, and Center action works with one physical shortcut.
- [ ] Center uses the selected point/percentage size and stays within the usable display area.
- [ ] Undo restores the previous window position and size.
- [ ] Panel buttons and presets preview without moving the window; clicking applies the preview.
- [ ] Quick layouts, 3 × 3, and 4 × 4 fit without clipping in light/dark appearance; changing modes clears the preview and preserves the original target.
- [ ] Grid cell, Row, and Col hover previews match the target display’s usable area; mouse release applies once and closes the panel.
- [ ] Drag in all four directions, including backtracking and leaving/re-entering the grid: the preview follows the rectangular selection without moving the target until release.
- [ ] Release a cell drag outside the grid, press Escape during a drag, or close the panel: no placement occurs and the preview disappears. Reopening starts with no selection.
- [ ] Grid placements undo correctly, including on a secondary display and with windows that limit their minimum size.
- [ ] Grid controls expose row/column labels to VoiceOver and activate through keyboard navigation when macOS keyboard navigation is enabled.
- [ ] With no target or Accessibility access, placement controls are disabled.
- [ ] Preset add/remove/reorder/auto-sort persists after quitting and relaunching.
- [ ] A custom shortcut, including Return or keypad Enter, survives relaunch and is labeled correctly.
- [ ] Previous/next display works with different display sizes and positions, when multiple displays are available.
- [ ] Disable and pause release shortcuts; menu/panel actions remain usable. Countdown expiration and early resume work.
- [ ] Re-registering or recording shortcuts does not accidentally cancel suspension.
- [ ] Settings tabs fit without clipped controls; the saved-size list scrolls after five entries.
- [ ] Launch at Login reflects System Settings. Enable, approve if needed, and verify at the next safe login. Restore the tester's preferred state afterward.
