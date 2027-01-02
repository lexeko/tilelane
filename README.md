# Tilelane

A bottom taskbar and Start menu for Omarchy.

![Tilelane on Omarchy with the previous Start menu open](preview.webp)

- See each monitor's windows, grouped by workspace. Within each group,
  windows stay in opening order.
- Click the active task to minimize it. Click it again to restore it.
  Windows keep their tiled or floating mode.
- Pin apps to the taskbar or Start. Find folders through your Files bookmarks.
- Keep your Omarchy theme, widgets, and keyboard shortcuts.

## Requirements

Requires Omarchy 4.5 or newer. Tilelane runs inside Omarchy's shell.
This version does not support Omarchy 4.0.x.
Tilelane 0.3.0 was the last release tested on Omarchy 4.0.6.
Places uses Files to open folders.
See the [runtime dependencies](docs/architecture.md#processes-and-commands).

## Install

```sh
omarchy plugin add https://github.com/lexeko/tilelane.git
omarchy bar use io.github.lexeko.tilelane
```

For an installation without Git, see [manual installation](docs/recovery.md#manual-installation).

## Use

- Click the logo to open Start. Type to filter the app grid. Use the arrow keys
  to select an app, Enter to launch it, or Ctrl+Space to pin or unpin it. Tab moves
  to Places. You can also click the pin in the top-right corner of an app.
- Click a workspace number in the taskbar to switch workspaces on that monitor.
  Empty workspace slots before or between groups appear in place, and hovering
  the task area reveals the next empty workspace at the end. Click an active
  empty workspace number to open Start there.
- Drag the number before a group of windows onto another group or an empty slot
  to reorder workspaces on that monitor. Drag 2 before 1 and Super+1 now opens
  the former workspace 2. Super+2 opens the former workspace 1. Hold near
  either edge to scroll.
- Start pins and taskbar pins are independent. Drag a taskbar pin or
  right-click it to reorder it.
- Drag status widgets to reorder them or move them into and out of the tray
  drawer. Drag tray app icons out of the drawer to pin them, reorder pinned
  icons, or drag them back into the drawer to unpin them.
- Right-click Start to toggle opening Start with the Super key or switch the
  taskbar between semi-transparent and opaque.
- The taskbar is semi-transparent by default. You can also double-click empty
  taskbar space to toggle it. Tilelane saves your choice.
- Hold Ctrl while clicking an app launcher or a place to open a floating window.
- In Start, Ctrl+Enter also launches the selected app as a floating window.
- Window context menus show the configured Omarchy shortcuts for their actions.

Each monitor numbers its own workspaces 1–10. For example, workspace 11 on the
second monitor appears as 1. Clicking a workspace number switches that monitor,
even when another monitor has keyboard focus.

Places follows your bookmarks in Files. Names, order, and bookmark changes
update automatically.

Tilelane also restores windows minimized through Omarchy's
titlebar or dock. If the dock overlaps the taskbar, a Dock tip lets you move it
to another edge and turn on auto-hide.

## Configure

Manage status widgets through Omarchy. Start and the task area have fixed
positions. The clock stays at the right when enabled.
See [widget configuration](docs/configuration.md) for layout and settings commands.

Pins and preferences are saved in `~/.config/omarchy/shell.json`.
See [settings and reduced motion](docs/recovery.md#recover-pins-or-settings).

## Update

For the GitHub installation above:

```sh
omarchy plugin update io.github.lexeko.tilelane
omarchy restart shell
```

Updates follow the repository's default branch. For a manual installation,
replace the plugin files with a new complete copy.

## Disable or remove

Return to Omarchy's built-in bar:

```sh
omarchy bar reset
```

Then, to remove Tilelane:

```sh
omarchy plugin remove io.github.lexeko.tilelane
```

Pins and preferences remain available for a later install.
See [recovery and cleanup](docs/recovery.md) for settings or minimized windows.

## Documentation

- [Changelog](CHANGELOG.md)
- [Widget and appearance settings](docs/configuration.md)
- [Recovery and troubleshooting](docs/recovery.md)
- [Architecture and dependencies](docs/architecture.md)
- [Contributing](CONTRIBUTING.md)

## License

[MIT](LICENSE). Copyright (c) 2026 Alexey Konoplev.
