# Appearance and visual references

Use this guide when changing Tilelane's appearance. The project preview and
earlier measurements describe the versions shown.

## Current layout

Dimensions below are base logical pixels unless noted. Tilelane applies
Omarchy's spacing and font scale. Output scale changes physical rendering.

| Part              | Current design                                                                            |
| ----------------- | ----------------------------------------------------------------------------------------- |
| Bar               | Bottom edge, base height 44                                                               |
| Start             | 20-pixel logo in a 40 by 36 button, click area reaches left and bottom edges              |
| Pinned apps       | Fixed row outside the task viewport                                                       |
| Workspace numbers | 26-pixel inline handles, in-place empty gap slots, and hover/active-empty trailing button |
| Running tasks     | Visible height 36, 4-pixel gaps, one button per window                                    |
| Section gaps      | 12 pixels between Start, task lane, and right group                                       |
| Task overflow     | Control height matches the task button, glyph width plus 16 pixels of horizontal padding  |
| Overflow glyphs   | Shared Omarchy chevrons; bar glyphs are larger than the compact Start-menu version        |
| Task fade         | Up to 24 pixels at each overflowing viewport edge                                         |
| Tray slots        | 24 by 32, with a bottom-edge click extension                                              |
| Clock             | Visible height 36, minimum width 76, underline matches the text width                     |
| Start card        | At most 568 by 522, constrained to the screen                                             |
| App grid          | Up to 3 columns and 4 visible rows. Default tiles are 117 by 98 with 36-pixel icons       |
| Places            | 34-pixel rows with a 12-pixel gap before bookmarks                                        |

Start shows the logo in the theme accent color. Search stays above the
app grid and matches its width. Narrow screens show fewer columns. Short
screens can use 28-pixel icons. App names wrap to two lines.
Places has its own heading and scrolls separately. Places rows use Folio's
24-unit line icons so their stroke weight and corners match Files and the
desktop corner radius.
The footer centers the status indicators between Omarchy menu and System. Hover
over Omarchy menu or System to see its configured shortcut.

Tray and status icons share Omarchy's painted icon size (12 logical pixels by
default), inside its icon canvas (16 by default). Theme sizing and Tilelane's
UI scale apply across glyphs, native custom artwork, and application tray images.

The tray waits 200 ms before opening on hover. The shared body font sizes task
labels, workspace numbers, and clock text.

The taskbar is semi-transparent by default. Double-clicking unused space
toggles its opacity. Start stays opaque. Each task group starts with a
26-pixel clickable drag handle showing the workspace number for that monitor.
Empty slots before or between groups appear in place as 26-pixel buttons, and
hovering the task area reveals the next empty workspace at the end (or keeps an
active-empty badge visible when that slot is active). Dragging dims the group
and marks the drop position in the theme accent color.

## Omarchy styling

Colors and fonts come from `qs.Commons` roles. Start uses
`Commons.Style.cornerRadius` for its outer card. Native menu containers follow
Omarchy's panel styling. Start rows follow the desktop corner radius up to 4 pixels.

A faint underline separates search from the app grid and brightens in the theme
accent color on focus. Spacing separates the grid, Places and the footer.
Open tray controls and the clock use an underline. Task buttons also use a
long underline for the active window or an open menu. A short line marks a
minimized window. A dot marks an urgent window. The selected app uses the theme’s
selected text and background colors. A vertical mark shows the keyboard
selection in context menus.

The clickable area can be larger than the visible frame. Extending clicks to
the screen edge does not stretch the icon, text, or underline.

## Project preview

[The project preview](../preview.webp) shows the earlier taskbar and Start menu
on the desktop. It is a compressed WebP at 2000 × 1125 pixels.

## Earlier visual checks

The earlier scale review used a temporary output at scale 1, 1.25, 1.5, and 2.
With default UI sizing, crops measured 44, 55, 66, and 88 physical rows.
The bar remained 44 logical pixels high.

For the Tokyo Night colors used in that review, the recorded contrast ratios
were 8.10:1 for bar text, 6.79:1 for the accent, and 6.46:1 for urgent color.
These values describe those colors only. They do not certify other themes
or the entire interface's accessibility.

No complete pixel-difference or SSIM result is available for Start and tray
scenes in light and dark themes. Later manual checks covered the changed
controls, but do not establish a whole-interface visual baseline.

## Check a visual change

Capture the changed control in normal, hover, pressed, open, and keyboard-focus
states when those states apply. Check a long task title, overflow, and a narrow
screen if the change affects layout. Check the bottom-edge hit area separately
from the visible frame.

Use the same theme, font, screen scale, and scene when comparing images.
Record the source revision and capture conditions. Use `tests/output/` for
local captures.

Window title bars are provided by Omarchy.
