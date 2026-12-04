# Manual verification

Use a blank window and physical keyboard input. Do not automate global shortcuts or log out of a session containing unsaved work.

## Intel macOS Sonoma and Sequoia acceptance

Build with `TARGET_ARCH=x86_64`, transfer `TileRudder-x86_64.zip` and its checksum to an Intel Mac running macOS 14 or 15, and verify:

```bash
shasum -a 256 -c TileRudder-x86_64.zip.sha256
```

Extract the app to a stable location. For an independently repeated build verification, run `TARGET_ARCH=x86_64 bash scripts/verify-app.sh /path/to/TileRudder.app` from a checkout with developer tools installed.

Record macOS version, CPU, build version, and the ZIP checksum alongside the result. The default ad-hoc build is not notarized; public distribution signing is a separate step.

- [ ] App opens on the target Intel macOS version, with the TileRudder menu bar icon and Settings window.
- [ ] Grant Accessibility permission; Check Access reflects its actual state.
- [ ] Each half, corner, maximize, and Center action works with one physical shortcut.
- [ ] Center uses the selected point/percentage size and stays within the usable display area.
- [ ] Undo restores the previous window position and size.
- [ ] Panel buttons and presets preview without moving the window; clicking applies the preview.
- [ ] Preset add/remove/reorder/auto-sort persists after quitting and relaunching.
- [ ] A custom shortcut, including Return or keypad Enter, survives relaunch and is labeled correctly.
- [ ] Previous/next display works with different display sizes and positions, when multiple displays are available.
- [ ] Disable and pause release shortcuts; menu/panel actions remain usable. Countdown expiration and early resume work.
- [ ] Re-registering or recording shortcuts does not accidentally cancel suspension.
- [ ] Settings tabs fit without clipped controls; the saved-size list scrolls after five entries.
- [ ] Launch at Login reflects System Settings. Enable, approve if needed, and verify at the next safe login. Restore the tester's preferred state afterward.

## Current validation boundary

Automated tests and package verification can run on Apple Silicon. Executing an x86_64 test binary there uses Rosetta and exercises Intel code, but does not verify Intel hardware, macOS 14/15 UI behavior, Accessibility consent, or login startup. Mark each Intel macOS version’s GUI acceptance complete only after running the checklist on that OS and hardware.

On 2026-12-04, the user reported that the previous macOS 15-targeted build was working reasonably well on Intel Sequoia, with further observation planned. This is preliminary feedback, not a completed checklist. The new macOS 14-targeted build still needs GUI verification on Intel Sonoma.
