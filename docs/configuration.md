# Configure Tilelane

Tilelane uses the widgets and settings configured through Omarchy. Changes
apply without restarting the shell.

## Start options and appearance

Right-click Start to toggle two saved options:

- **Open Start with Super** (off by default): Tapping Super opens or closes
  Start on the focused monitor without conflicting with Omarchy's Super
  keybindings. Turning it off or switching away from Tilelane disables the
  runtime binding without changing your Hyprland config files.
- **Semi-transparent taskbar** (on by default): Switches the taskbar between
  semi-transparent and opaque. You can also double-click unused taskbar space to
  toggle it. Start stays opaque in both modes.

The settings are `bar.tilelaneSuperStart` and `bar.tilelaneTranslucent` in
`shell.json`.

## Layout

Drag the number before a group of windows to reorder workspaces on that
monitor. A line shows where the workspace will land. Drag 3 before 1 and
the old workspaces 1 and 2 become 2 and 3. You can also drop a group onto an
empty workspace slot to move it there. Drop outside the task area to cancel.

Click a workspace number to switch to that workspace. Empty slots before or
between groups appear in place, and hovering the task area reveals the next
empty slot at the end. Click an active empty workspace number to open Start.

The task area follows Start and pinned apps.
Drag a pinned app to reorder it, or drop it outside the pinned apps to cancel.
Configured status widgets appear to their right. The clock comes last when
enabled and stays fixed on the right edge.

Drag a status icon to change its order. You can reorder icons within a group,
move them between the controls and information groups, or drop them into the
tray drawer and drag them back out. Drop outside the status area to cancel.
The clock cannot be moved, and other icons always stay to its left.

Reordering writes directly to Omarchy's standard `bar.layout` sections in
`shell.json`, including `bar.layout.tray` for widgets tucked into the tray
drawer. Switching between Tilelane and Omarchy's standard bar keeps your
widget order and per-widget settings without adding Tilelane-only layout keys.

Omarchy's layout sections map to Tilelane's status area in this order:

1. Widgets from `left`, followed by widgets from `right`.
2. Widgets from `centerBegin`, `center`, and `centerEnd`, in that order.
3. The clock, regardless of its configured section.
4. Widgets from `tray`, inside the application tray drawer.

Order within each group follows your configuration. Tilelane supplies its own
menu and workspace controls, so it skips Omarchy's menu and workspace widgets.
Start contains the indicators instead of placing them in the status area.

You can also reorder from the terminal. For example, move Volume before Bluetooth:

```sh
omarchy bar move omarchy.audio --section right --before omarchy.bluetooth
```

This changes widget order within the status area. The bar stays at the bottom
of each screen.

## Widget settings

Use `omarchy plugin enable` and `omarchy plugin disable` to add or remove
optional widgets. Some configured widgets appear only when needed, such as
Power when a battery is present or Updates when updates are available.
Weather keeps an icon on the bar and loads its native panel only while open;
right-click shows a weather status notification without opening the panel.
Start uses Omarchy's native indicators. Indicators with no visible content
take no space.

Change settings through Omarchy. For example, use a 12-hour clock:

```sh
omarchy bar set omarchy.clock format 'h:mm AP'
```

Third-party widgets retain their own controls and may use different styling.

## Application tray

Application tray icons appear in the tray drawer. Hover the tray arrow to open
the drawer. Click or right-click the arrow to pin icons so they stay visible on
the taskbar, or hide icons you do not want to see. You can also drag a tray app
icon out of the drawer to pin it, drag pinned icons to reorder them, or drag a
pinned icon back onto the arrow or drawer to unpin it. Pin and hide choices are
saved in Omarchy's standard `omarchy.tray` entry (`pinned` and `hidden`) in
`shell.json`.

Tilelane uses installed theme
icons and follows your Omarchy icon theme. When an app supplies only a raw image
or a private file path, Tilelane shows its installed desktop icon instead, or a
generic app icon when none is installed. Tooltips, menus, clicks, and scrolling
still work.

Roam uses its installed icon with a red badge when messages are unread.
Other changes to Roam's tray artwork are not shown.

## Dock overlap

On Omarchy versions with a dock, a Dock tip can appear in the taskbar. It shows
when an always-visible dock shares the bottom edge with Tilelane outside
fullscreen mode (on both tiled and floating workspaces in Omarchy 4.6+, or on
floating workspaces in Omarchy 4.5).

Choose Left, Top, or Right to move the dock to that edge and turn on auto-hide.
A successful choice also dismisses the tip. The dock changes only when you
choose an action. If an action fails, the card shows an error so you can retry.

"Later" closes the card but leaves the Dock button available.
"Don't show again" hides this tip and saves that choice. Other tips can still
appear. To bring a dismissed tip back, see [saved settings](recovery.md#recover-pins-or-settings).

## Saved settings

Pins, identity overrides, tip dismissals, and reduced motion are stored in Omarchy's
`shell.json`. See [settings and reduced motion](recovery.md#recover-pins-or-settings)
for the fields and commands.
