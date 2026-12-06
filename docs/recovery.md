# Recovery and diagnostics

## Select or reset the bar

Check that the shell responds and Tilelane is installed:

```sh
omarchy-shell shell ping
omarchy plugin list --json
```

Select Tilelane:

```sh
omarchy bar use io.github.lexeko.tilelane
```

Return to the built-in bar:

```sh
omarchy bar reset
```

If the shell is unhealthy, reset the bar and restart the shell:

```sh
omarchy bar reset
omarchy restart shell
```

Do not use `omarchy refresh shell` for this. That command replaces shell
configuration. `omarchy bar defaults` also resets more than the bar selection.

Omarchy can fall back to its built-in bar when a selected plugin is missing,
invalid, or fails to load. A runtime error may still need a restart.

## Manual installation

Place a complete copy in `~/.config/omarchy/plugins/io.github.lexeko.tilelane`.
Include `manifest.json`, `Bar.qml`, `qml/`, `i18n/`, and `scripts/`.
Keep the scripts' executable permissions. Do not use a symlink.
Back up an existing installation before replacing it.

Validate the copy, discover it, and select Tilelane:

```sh
omarchy plugin validate ~/.config/omarchy/plugins/io.github.lexeko.tilelane
omarchy-shell shell rescanPlugins
omarchy bar use io.github.lexeko.tilelane
```

To update a manual installation, replace the plugin files with a new complete
copy and restart the shell. Keep your settings in `shell.json`.

## Reload changed plugin files

A development install must contain the QML files and runtime scripts.
Validate the installed folder, then ask Omarchy to discover changes:

```sh
omarchy plugin validate ~/.config/omarchy/plugins/io.github.lexeko.tilelane
omarchy-shell shell rescanPlugins
```

If the old component is still visible, use `omarchy restart shell`.
Do not edit `/usr/share/omarchy` or start Tilelane in another Quickshell process.

## Check the running bar

From the repository root:

```sh
./scripts/smoke
```

This is a read-only check. It requires Tilelane to be selected already.
It checks the shell, active plugin ID, layer count, and bottom reservation.
Its default expected height is 44 logical pixels. Set
`TILELANE_EXPECTED_HEIGHT` if Omarchy's font or spacing settings change that height.

## Recover minimized windows

Select Tilelane and click the minimized task to restore it. The restore path
depends on how the window was minimized.

On tiled workspaces, Tilelane keeps minimized
windows in `special:tilelane-minimized`. It saves their original workspace in
`tilelane-minimized-v1.json` in Quickshell's state directory.

On supported Omarchy floating workspaces, Tilelane shares `special:minimized`
with the native dock. Either can restore those windows. Tilelane also recognizes
windows minimized through Omarchy's titlebar. These windows return to the active
workspace on their monitor. If that monitor is gone, they return to the focused
monitor's active workspace. A window that Tilelane moved from its private
workspace into the dock keeps its saved origin. Clicking its task restores it
there instead.

Switching a workspace from tiled to floating moves eligible hidden windows
into the native dock. Other windows keep Tilelane's saved-workspace recovery.

A normal bar reset queues restores for tracked windows before Tilelane unloads.
After a hard shell failure, select Tilelane again and click the minimized task.
The new instance reads the journal to recover windows in Tilelane's private
workspace.

A missing or invalid journal leaves Tilelane without a restore location for
windows in its private workspace. Keep the journal when recovering from a
crash. Do not edit it while Tilelane is active.

## Recover pins or settings

Tilelane stores its settings on the `bar` entry in
`~/.config/omarchy/shell.json`. `XDG_CONFIG_HOME`, when set, replaces `~/.config`.
Back up this file before editing it. Keep its other fields and layout entries.

| Field on `bar`              | Value                                                 |
| --------------------------- | ----------------------------------------------------- |
| `tilelaneSettingsVersion`   | `1`                                                   |
| `tilelanePins`              | Ordered array of taskbar desktop-entry IDs            |
| `tilelaneStartPins`         | Ordered array of Start desktop-entry IDs              |
| `tilelaneIdentityOverrides` | Object mapping window identities to desktop-entry IDs |
| `tilelaneDismissedTips`     | Array of resolved or dismissed tip IDs                |
| `tilelaneTranslucent`       | `true` or `false` for the bar background              |
| `tilelaneSuperStart`        | `true` or `false` to open Start with the Super key    |
| `reducedMotion`             | `true` or `false`                                     |

To clear pins or restore dismissed tips, set the corresponding array to `[]`.
Resetting `tilelaneDismissedTips` makes a tip available when its condition
occurs again. It does not undo changes to the dock.
If `tilelaneTranslucent` is missing, the bar uses the semi-transparent default.
If `tilelaneSuperStart` is missing, Super-key activation stays off.
A missing app remains a removable taskbar pin. Invalid fields use safe defaults
and log an error.
Tilelane leaves the invalid data on disk until you correct it or change that
setting. Other valid settings remain usable. An unsupported settings version
blocks saves.

On first use, Tilelane imports preferences from the old
`~/.config/tilelane/pins.json`. Existing inline settings take precedence.
Old taskbar and Start pins are not imported. The old files remain untouched.
After `tilelaneSettingsVersion` is set, they are no longer read.
If an invalid old preference prevents initialization, fix the old file and
restart the shell. Back it up before making changes.

Use the IPC command to change `bar.reducedMotion`:

```sh
omarchy-shell tilelane reducedMotionSet true
omarchy-shell tilelane reducedMotionState
omarchy-shell tilelane reducedMotionSet false
```

## Check places in Start

Start gets its bookmarks from Files. They are separate from Tilelane's app pins.
Changes in Files should appear automatically.

If a bookmark is missing or stale, check
`$XDG_CONFIG_HOME/gtk-3.0/bookmarks`. The default path is
`~/.config/gtk-3.0/bookmarks`. Tilelane reads `~/.gtk-bookmarks` only when that
file is unavailable. An empty GTK 3 bookmark file means no bookmarks.

Home and Trash (plus Recent, Starred, and Network when Nautilus is active) are
built-in entries. Removing bookmarks does not remove those entries.

## Check native panels and shortcuts

Read a panel's state without opening it:

```sh
omarchy-shell tilelane hostPanelState omarchy.audio ''
```

For lazy panels, `available: false` can be normal before opening or after
closing. `hasEntry` reports whether the registry supplies the widget.
`configured`, `visible`, and `opened` are available for the standard panel controls.
The clock uses the same diagnostic fields as the other hosted widgets.

Test the same route used by Omarchy's Audio shortcut:

```sh
omarchy-shell shell toggle omarchy.audio
omarchy-shell shell hide omarchy.audio
```

These two commands change panel visibility. An unavailable or disabled widget
cannot open. After enabling or reinstalling one, rescan plugins or restart the shell.
Do not copy Omarchy's panel implementation into Tilelane.

## Read-only diagnostics

```sh
omarchy-shell tilelane windowCount
omarchy-shell tilelane revision
omarchy-shell tilelane workspaceState
omarchy-shell tilelane applicationIndexCount
omarchy-shell tilelane pinCount
omarchy-shell tilelane startPinCount
omarchy-shell tilelane statusState ''
omarchy-shell tilelane startState ''
```

An empty screen argument selects the first registered matching view.
Use an exact monitor name from `hyprctl monitors -j` when checking a specific screen.

`windowState` takes a window address. `windowAddressForPid` and
`windowAddressForAppId` return an address for a supplied identifier.
Diagnostics omit titles, command lines, account data, and registry paths.

## Remove Tilelane

```sh
omarchy bar reset
omarchy plugin remove io.github.lexeko.tilelane
```

Removal deletes the installed plugin. Tilelane's fields remain on `bar` in
`shell.json`, ready for a later install. To clear them, back up `shell.json` and
remove `tilelaneSettingsVersion`, `tilelanePins`, `tilelaneStartPins`,
`tilelaneIdentityOverrides`, `tilelaneDismissedTips`, `tilelaneTranslucent`, and
`tilelaneSuperStart`.
Keep shared fields such as `layout` and `reducedMotion`.
Old files under `~/.config/tilelane/` also remain. Archive them before reinstalling
if you do not want their preferences imported again.
Restore minimized windows before removing recovery data.
