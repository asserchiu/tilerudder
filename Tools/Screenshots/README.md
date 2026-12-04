# Introduction-page screenshots

From the repository root, run:

```bash
bash scripts/screenshots.sh
```

Requires macOS with a logged-in graphical session and Xcode Command Line Tools. No third-party imaging dependency is needed: AppKit captures and composes all images. The native menu appears briefly and closes automatically; avoid interacting with it during capture. No Screen Recording or Accessibility permission is requested, no global input is injected, and no other app's windows are captured or moved.

The separate helper is built with `SCREENSHOTS`; capture hooks are excluded from normal app builds. It does not start the normal app delegate, register shortcuts, change login items, or replace the installed app. A unique bundle identifier isolates its preferences. System settings show a fixture with Accessibility enabled and login startup off, not the capture machine's actual permissions. Light appearance and 2× PNG output are fixed; system fonts, accent color, and native chrome can still vary with macOS and user appearance settings.

Default output: `.build/screenshots/output/`. An optional directory argument overrides it; existing generated filenames in that directory are replaced. Use a dedicated output directory.

| Output | Contents |
| --- | --- |
| `raw/menu.png` | Native menu, including the actual source version/revision |
| `raw/panel-quick.png`, `raw/panel-3x3.png`, `raw/panel-4x4.png` | Three layout panel modes |
| `raw/settings-layout.png`, `raw/settings-shortcuts.png`, `raw/settings-system.png` | Three settings pages |
| `menu.png` | Menu with presentation padding and caption |
| `panel.png` | Three panel modes, horizontally arranged |
| `settings.png` | Three settings pages, horizontally arranged |
| `grid-preview.png` | Selected cells and corresponding preview on an illustrative display |

The scenario uses the real grid selection styling and preview view, composited on an example display. It is an illustration, not a screenshot of a live window operation. The selected rectangle is the left half and upper three quarters of the display. Individual UI captures include window frames but not compositor shadows or desktop translucency.

Recommended introduction-page order:

1. `grid-preview.png`: lead with the selection/preview concept.
2. `panel.png`: explain quick layouts, 3 × 3, and 4 × 4.
3. `settings.png`: show customization, with a link to full resolution.
4. `menu.png`: supporting reference beside text rather than stretched full-width.

For narrow layouts, use the individual originals in stacked cards instead of shrinking the three-column strips. Keep native proportions and let users open full-resolution images. Generate final publication images from a clean committed checkout; the menu intentionally retains `-dirty` for uncommitted source changes.
