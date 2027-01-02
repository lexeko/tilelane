# Architecture

This document describes the current code. Historical measurements are in
[performance.md](performance.md).

## Omarchy integration

The root manifest declares schema version 1, kind `bar`, and entry point
`Bar.qml`. The root is a QML `Item`. Omarchy loads it into the existing shell.
Tilelane creates one bottom `PanelWindow` for each Quickshell screen.

The root accepts `omarchyPath`, `shell`, `manifest`, `pluginRegistry`,
`barWidgetRegistry`, and `barConfig`. Omarchy supplies restricted interfaces
and detached configuration snapshots to third-party plugins. Tilelane uses
those interfaces for configured widgets and non-authentication menus.

The host selects the full bar through `bar.id` in `shell.json`.
`omarchy bar use io.github.lexeko.tilelane` selects Tilelane. `omarchy bar reset` selects
the built-in bar. Omarchy handles missing or invalid bar entries and load failures.
This fallback does not guarantee recovery from every runtime error.

The contract comes from the installed `shell/README.md`, `shell.qml`, and
`services/PluginRegistry.qml` under `/usr/share/omarchy`.
Those packaged files are read-only references for this project.

Requires Omarchy 4.5 or newer. See the [requirements](../README.md#requirements).
Window-model integration tests exercise the production model.

Tip text uses `PluginTranslations`, which loads the running shell's
`Commons/Translations.qml` dynamically when available. Newer Omarchy versions
retain native language selection and live translation updates. Older hosts
read Tilelane's bundled `i18n/en.json` instead, without a compile-time dependency
on the newer component. Missing keys use an explicit fallback or the key itself.

## Shared models and screen views

`Bar.qml` owns one `WindowModel`, `WorkspaceModel`, `ApplicationCatalog`,
`WindowActions`, `ShortcutCatalog`, and `TilelaneSettings`. Two `PinnedApplications`
models keep Start and taskbar pins separate.

Each screen has a window filter, task model, Start menu, task lane, status
group, and tooltip window. Hosted widgets follow their own loading rules.

Start briefly acquires exclusive keyboard focus when opening, then uses
on-demand focus so other monitors can receive pointer events. Transparent
dismissal surfaces on the other screens close Start on an outside press
without taking keyboard focus. Closing removes those surfaces and clears the
menu's input region immediately, even while its visual fade-out continues.
After acquiring focus, Start also closes immediately when its window loses
focus to another interface or Hyprland reports a newly opened application
window. The latter covers applications that map behind the focused layer.
These handoffs skip the closing animation. Quick toggles remain visible, and
moving focus between Start's controls does not dismiss it. This behavior does
not depend on indicator IDs or commands. A background application opening a
window also dismisses Start.

`WindowFilter.qml` includes all workspaces on the matching monitor and excludes
unmapped, hidden, parented child windows, and unidentified popup stubs unless
minimized. A synthetic `FALLBACK` screen can show the global window list.
The base bar height is 44 logical pixels. Omarchy's spacing and font scale
can change it. Output pixel density affects image resolution, not layout twice.

## Window state and ordering

`WindowModel.qml` tracks `Hyprland.toplevels` and their property signals.
It stores normalized records in one `ListModel`. A generation value rejects
stale close events. Equal records do not advance the model revision.

Tasks are grouped by workspace number, then by window opening order.
On drop, Tilelane asks Hyprland to renumber the workspaces in one operation,
rotating across any empty gap slots along the drag path. It uses a free number
while shifting the intervening slots, vacates an active empty slot rotated past
the last occupied workspace, and reverses completed steps if any move fails.
The task list follows the compositor's IDs.
Minimized tasks keep their workspace group through a saved origin or Omarchy's
origin tag. Moving a window to another workspace moves its task into that group.
Window opening order comes from Hyprland's `stableId` creation counter.
A window without that detail gets a temporary increasing order value.
When the detail arrives, the model can correct that window's position.
Focus, title, and minimize changes do not change the order within a group.

`TaskModel.qml` creates one row per window. It updates existing rows in place.
This preserves button instances and the task list's scroll position.
Pins sit outside the scrolling list. Taskbar pins can be reordered by dragging
within the pin row (with sibling shift feedback and cancel on outside drop) or
from their context menu, saving directly to `tilelanePins`. Task overflow fades cover 24 scaled pixels.
Task buttons fit the measured title plus icon and padding, up to 224 scaled
pixels. When space is tight, a shared width cap shrinks longer buttons while
short titles retain their natural width. Long buttons stop at 105 scaled pixels;
only then does the lane show scrolling controls. Each screen sizes its own lane,
and title, font, pin, window-count, and available-width changes recalculate it.
New tasks scroll into view after layout, clear of the overflow fades. Focus,
title changes, and reordering preserve the scroll position.

A new window without a PID can request one batched toplevel refresh after
50 ms. This uses Quickshell's Hyprland API. It is not a recurring refresh loop.

## Window actions and recovery

`WindowActions.qml` validates an exact window address before acting.
Activation and restore normally use `Hyprland.dispatch()`.
They focus the exact window, attempt to raise it to the top of the floating
stack, then focus it again. The final focus prevents older compositors from
leaving focus on a different window under the pointer. An unavailable or failing
raise does not block focus. The sequence preserves the pointer position.
Close first tries the Wayland handle. Other actions and fallback paths use
one detached `hyprctl eval` command.

Optional Omarchy helpers are discovered once per shell startup. Missing helpers
disable their mode probes, file watchers, retry timers, and native-minimize
route. Restart the shell after upgrading Omarchy to discover newly available
helpers. Native dock migration and overlap tips remain enabled when their
required helper is present.

The tested Hyprland release ignored the Wayland toplevel's minimized setter.
On Omarchy floating workspaces with the native minimize helper available,
Tilelane uses the same tagged dock move and workspace focus with cursor warps
suppressed. The window moves to `special:minimized`, so either the dock or
Tilelane can restore it. On tiled workspaces and for windows the dock cannot
display, Tilelane moves minimized
windows to `special:tilelane-minimized`. Its recovery journal records the
original workspace before that move.
A minimize requested in the current session keeps its origin until the model
observes the hidden workspace. This avoids losing the origin during the move.
After a restart, saved entries for closed or already-restored windows are
discarded once the model is initialized. Records without workspace details
wait for those details before reconciliation.

Omarchy's floating-workspace titlebar also minimizes to `special:minimized`.
Tilelane recognizes those windows as minimized tasks and restores them to the
active regular workspace on their monitor before focusing them, matching
Omarchy's dock. If that monitor is gone, it uses the focused monitor's active
workspace. Tilelane's recovery journal tracks windows it initially moved into
its own hidden workspace, including those later transferred to the dock.
For these tracked windows, the saved origin takes precedence over the active
workspace when restoring through Tilelane.

If that saved workspace changes to floating mode while its window is hidden,
Tilelane checks the workspace mode and moves dock-eligible windows into
`special:minimized` without showing them. It adds Omarchy's origin tag, keeps
its journal entry until the window is restored, and leaves other hidden windows
on Tilelane's recovery path. The mode check follows Omarchy's layout files and
active workspace changes; a slow retry covers missed file notifications.

Restoring a window from `special:tilelane-minimized` returns it to its saved workspace.
Neither restore path changes the workspace layout or forces floating mode.
The detached restore fallback also focuses the saved workspace and exact window.
Pointer-preserving dispatches save
Hyprland's cursor-warp settings, suppress warping for the action, and restore
the settings even when the dispatch fails.

The journal uses `Quickshell.statePath("tilelane-minimized-v1.json")`.
It contains a version, window addresses, and workspace names. It contains no
titles. File writes are atomic. Normal component destruction queues silent
restores only for tracked windows still in either minimized workspace. Each
queued command checks the workspace again before moving the window and leaves
focus unchanged. After a hard shell failure, the next instance reads the journal
and can restore hidden windows.

## Workspace switching

Workspace switching lives directly inside `TaskLane.qml`. Each occupied task
group starts with a clickable workspace handle labeled 1–10 for its monitor's
block; dragging the handle reorders workspaces on that monitor. Unoccupied
slots before or between occupied groups on the same monitor block appear in
place as compact gap buttons. When the monitor has open tasks and space left in
its 10-slot block, hovering or focusing the task area reveals a trailing button
for the next empty slot; when an empty slot past the last occupied workspace is
active, an active-empty badge stays visible in place. Clicking any inactive
workspace handle, gap button, or trailing button switches to that workspace;
clicking an active empty workspace button toggles Start on that monitor.

Workspace activity and monitor assignments come from the shared
`WorkspaceModel` via Hyprland signals. Workspace moves can leave Quickshell's
cached active workspace at an intermediate focus event, so the model coalesces
move events for 25 ms and refreshes workspace and monitor state through
Quickshell's compositor socket without polling or a helper process.

Workspace actions use `Hyprland.dispatch()` with validated Lua commands.
The tested Quickshell workspace helper emitted an older command grammar that
Hyprland rejected. The shared model watches Omarchy's saved connector-to-block
assignments in `$XDG_STATE_HOME/omarchy/monitor-workspaces` (defaulting to
`~/.local/state/omarchy/monitor-workspaces`). Each monitor owns ten global IDs:
1–10, 11–20, and so on. Task lane handles and gap buttons label these as 1–10,
keeping global IDs for model lookup and dispatch. Saved blocks take precedence
over the active workspace, which may be a guest. Until the state file is
available, the monitor's active workspace supplies the block. File changes and
compositor events update this state without polling.

For the monitor's own slots, actions call `o.workspaces.focus(slot, monitor)`
to create or reclaim the workspace on that monitor, including when another
monitor has focus. Guest workspaces use a direct global-ID focus command.
Targets must belong to the requesting monitor's own block or current workspace
list. Live workspace signals confirm the resulting state.

## App identity and launch

`ApplicationCatalog.qml` reads Quickshell's desktop-entry model.
Explicit overrides take precedence. Other matches use terminal child names,
desktop IDs, startup classes, known web-app hosts, and a final heuristic lookup.
Ambiguous matches retain the terminal or browser identity.

The identity helper checks whether a new window's process owns a terminal.
It walks at most 128 descendant processes and reports executable names.
It does not read command arguments. The first probe waits 250 ms.
A late terminal can get one recheck. Confirmed terminal hosts can receive up
to three retries at 350 ms intervals. Probing then stops.

The catalog filters hidden desktop entries before building the Start index.
It reads Omarchy's launcher hide list and freedesktop visibility fields.
Hide-list edits reload the file and update the index. The desktop-entry scan
checks user and system directories in order, preserving user overrides.
Opening Start filters the cached index. It does not rescan desktop files.
Start snapshots its pin order for that opening.

Start refreshes its icon index when opened. It uses Omarchy's shared app
library when the host provides it. Hosts that restrict this API to menu plugins
leave it absent for Tilelane's bar. In that case, `scripts/application-icons`
indexes app/device icons and pixmaps under user and XDG data directories with
bounded traversal time, no symlinked-directory descent, in-helper deduplication,
and capped output before stdout reaches Quickshell. User-directory icons
prefer the indexed file path and watch `$XDG_STATE_HOME/omarchy/current/icons.revision`
so theme and icon-set changes reload live. System icons keep Qt's theme lookup,
falling back to the index when Qt's cache misses a newly installed icon.
After desktop entries change, the catalog also requests three refreshes, one
second apart. This covers icons installed after the desktop entry and scans
that were already running. The retries stop after the third request. Start,
task buttons, and pins share the refreshed icon sources.

Normal launch uses `uwsm-app -- gtk-launch` with a resolved desktop-file ID.
Floating launch uses the same command through Hyprland's per-launch float
option. The helper quotes the ID for both shell and Lua syntax. It does not
copy or rewrite a desktop file's `Exec` field.

A floating launch can check for a new matching window up to 40 times.
There is a 100 ms wait between unsuccessful checks. This is bounded polling
after a user action. It is not idle polling, and the total time also includes
command execution. No permanent window rule is installed.

## Tray and native panels

`TrayIcon.qml` accepts only bounded theme icon names through `TrayIconSource.js`.
It discards application-supplied `IconThemePath`, fallback parameters, file paths,
other URL schemes, and opaque Quickshell pixmap handles. Quickshell can resolve
file-backed named overlays through those handles.

Validated theme names resolve first through `ApplicationCatalog`'s trusted XDG
icon index (`scripts/application-icons`), which prefers user theme overrides and
`Adwaita`/`AdwaitaLegacy`/`hicolor` over unrelated fallback themes such as `breeze`
and reloads when `$XDG_STATE_HOME/omarchy/current/icons.revision` changes. Theme
names absent from the app/device/`hicolor` status index fall back to `image://icon/`.
When a tray item supplies only a pixmap, a file path, or a private icon name missing
from installed themes, `TrayIconSource.js` resolves the app's validated icon name
from installed `.desktop` entries via `ApplicationCatalog` (with narrow static
fallbacks when no desktop entry matches) before falling back to the trusted
`application-x-executable` icon. Roam keeps a bounded out-of-shell D-Bus pixmap
probe (`scripts/roam-tray-badge`) that reports only whether its top-right red
unread dot is present, and Tilelane draws the dot over the installed icon.

Installed icon themes and Qt's configured theme search paths are trusted. This
guard prevents tray applications from selecting arbitrary files for decoding;
it does not sandbox Qt, validate installed theme files, or bound the host's D-Bus
property ingestion. `sourceSize` controls display resolution, not decoder memory
use. Do not forward an external tray source directly to `Image`, including as a
fallback. The tray context menu displays labels and checkmarks, not external
menu icons.

`TrayIcon.qml` tints neutral pixels in symbolic icons (detected from the resolved
icon name) using unpremultiplied chroma in `qml/shaders/tray-symbolic.frag` so
dark cool-neutral theme inks (such as Breeze `#232629` and Adwaita `#2e3436`)
match the bar text color while colored status badges keep their color. Full-color
icons and native Omarchy controls keep their existing rendering. The shader source
and build instructions ship with its compiled file.

`TrayArea.qml` uses Quickshell's StatusNotifier model. Left-click activates
an item or opens its menu when the item is menu-only. Right-click opens its
context menu. Middle-click requests secondary activation. Wheel input goes
to the tray item. Hovering the tray arrow reveals the collapsible drawer
(unpinned app icons plus widgets configured in `bar.layout.tray`). Clicking or
right-clicking the arrow opens `TrayManageMenu.qml` to pin or hide tray app
icons using Omarchy's standard `pinned` and `hidden` fields on `omarchy.tray`.
Users can also drag tray app icons out of the drawer to pin them, drag pinned
icons to reorder them, or drag them back into the drawer to unpin them. Pinned
app icons stay visible beside the drawer.

The tray opens after a 200 ms hover delay and collapses after a 120 ms delay.
Its drawer width is capped at 300 scaled pixels, or 120 in compact mode.
Compact mode starts below 900 scaled logical pixels.

Status controls and application tray entries share a 24-scaled-pixel minimum
slot width. Text-bearing controls use 8 scaled pixels of total horizontal
padding, while native widgets retain any larger intrinsic width they need.
The clock keeps a 76-scaled-pixel minimum. These layout sizes are independent
of icon rendering; the 18-scaled-pixel gaps between status groups remain wider
than the spacing within a group.

The system-update widget has one shared native host in `Bar.qml`.
Each monitor renders its glyph and forwards clicks to that host. Its native
timer, update check, IPC refresh/clear, and launch action run once. This avoids
concurrent checks against the same package database producing different icons
on different monitors. Other native widgets keep their per-monitor hosts.

`StatusWidgetModel.qml` joins configured widgets into the right-hand status
area and the tray drawer. From left to right on the bar, it places the
left/right section controls, the center sections' information widgets
(`centerBegin`, `center`, and `centerEnd`), and the clock in separate groups.
Widgets configured in `bar.layout.tray` load inside `TrayArea.qml`'s drawer.
It preserves configured item order within each group and keeps the clock fixed
at the right edge.
Spacing follows these display groups rather than the source sections.
It includes only entries present in the injected `barWidgetRegistry`. The
standard menu, workspace, and indicator entries are excluded because Tilelane
supplies those surfaces itself. A registry entry alone does not add an icon;
the widget must also be configured in the layout. Settings merge registry
defaults with that entry's inline values.

`StatusDragController.qml` and `RightStatus.qml` handle drag-and-drop
reordering of status widgets. Dragging opens an animated drop spacer and shows
a non-interactive ghost overlay (`StatusDragGhostPanel`), and automatically
opens the tray drawer so widgets can be moved into or out of `bar.layout.tray`.
The clock is excluded from dragging and drop targets so it always stays last on
the right. Committing a drop mutates Omarchy's standard `bar.layout` arrays via
`shell.mutateShellConfig`, preserving inline widget settings and untouched
entries. Dropping outside the status area cancels without modifying settings.

Model rows use stable widget/occurrence keys. Reordering moves existing rows;
settings edits update them in place. Removing a layout entry or disabling its
plugin destroys its slot. Each screen owns its own status widgets and tray
drawer, created and destroyed with its bar surface. Tray entries share
Quickshell's system tray service; native widget panels anchor to their local
control. Named panel shortcuts close an existing panel first, otherwise they
open on the focused screen. Numbered shortcuts count visible panels only on
that screen, in visual order.
Multiple instances are allowed only when the registry metadata permits them.

`StartIndicators.qml` keeps Start's indicators in configured order regardless
of active state. It reads `items` (or the legacy `indicators` list) from the
indicator widget's settings. An empty selection uses the ordered choices in
the registered widget's `items` schema, matching Omarchy's all-indicators
default without duplicating the list in Tilelane. Stable keys retain native
instances across configuration reordering and settings edits.

The row loads Omarchy's native indicator QML files from the sibling
`indicators` directory used by Omarchy's widget, supplying the
native `single` block, settings, bar, and refresh host. Indicator IDs cannot
contain path separators or traversal. Native state, visuals, and actions stay
with those components; Tilelane supplies placement and Start's hints. Start
scales each item against its reported font size. Items with no visible artwork
use no slot, so indicators such as Remote Session appear only when their state
is visible.
The `omarchy.indicators refresh` IPC broadcasts to every screen's row. This
adapter depends on Omarchy's current indicator schema, source layout, and
`BarIndicator` properties; changes to that contract require compatibility review.

`StatusWidgetSlot.qml` chooses a compact presentation for familiar widgets and
uses `NativeWidget.qml` for any other registered component. `StatusControl.qml`
owns hover/press backgrounds, keyboard activation, accessible names, hints,
and the accent underline. Application tray entries use the same control.
Hints follow the shared hover state across the full hit area, including screen
edges. Nonblocking observers on the control and tray ancestors preserve the
native mouse areas' hover events. Generic widgets use their native button's tooltip text,
falling back to the registry display name without a per-plugin label list.
Pointer clicks do not assign keyboard focus. Native components retain their
own mouse and wheel handlers; the generic host does not replace their internal
controls or promise to override styling drawn by the plugin itself.
Status glyphs use `OpticalStatusGlyph.qml` to fit and center their painted
bounds. The shared target comes from Omarchy's `Style.bar.iconSize`; the canvas
comes from `Style.bar.iconCanvas`. At the default font size these are 12 and
16 logical pixels. Tilelane applies its combined spacing/font scale once,
accounting for the font scale already present in Omarchy's tokens. Theme
changes update the target without a restart.

Panel, battery, weather, and single-glyph native buttons use the same painted
size. A glyph's shape and aspect ratio remain intact as its state changes.
Rendering checks cover state variants, weather, actual native custom artwork,
and a row at multiple scales.

`NativeWidget.qml` recognizes a single native `BarIconButton` with one text
glyph and no custom `iconComponent`. It renders that glyph at the shared size
while preserving native input handlers, state, tooltip, color, and action.
This also handles the update indicator without special sizing or polling.
For native custom icons using `BarIconContent`, Tilelane scales its reported
painted bounds to the same target. Omarchy 4.5 already normalizes those bounds;
there is no Dropbox-specific enlargement. Slots and hit areas keep their size.
Compound widgets and text labels retain their native presentation.

Application tray images use the same target size and preserve aspect ratio.
`TrayIcon.qml` samples each loaded image's painted alpha bounds in-process and
scales/centers padded artwork (clamped up to 1.5×) so padded app SVGs and status
icons match the painted size of `OpticalStatusGlyph` and `BarIconContent`.
Theme-source validation and symbolic-color handling are unchanged.

Other native visuals retain their intrinsic size when they fit the full bar
height; only taller widgets scale down proportionally. Their height includes
native button padding, so fitting them into Tilelane's smaller hover rectangle
would also shrink their content.

`HostedBarWidget.qml` loads widget implementations from the injected registry
and supplies `bar`, `moduleName`, and per-instance `settings`. Agents,
Bluetooth, Network, Audio, Displays, Power, and Weather load on demand and
unload 250 ms after closing. Visual widgets such as the clock and Dropbox have
persistent hosts. Their own panels may have further loaders.

Hosted widget trees are observed when nested loaders and visual children change.
Status discovery reads QObject `data` lists outside property bindings and then
binds to the discovered object's status properties. URL-loaded widgets receive
their visual parent as an initial property, letting the host observe nested IPC
handlers before registration without asynchronous widget incubation.

A bar-owned `NativeIpcRegistry` allows one enabled native handler per target,
preferring the focused monitor and falling back to another live instance. It
uses reversible `Binding` overrides to preserve native enabled expressions;
native method signatures and broadcast refresh behavior stay intact. Removing
an output or reloading a widget releases ownership before another instance
registers. The bar unloads hosted widgets before its own destruction, keeping
native panel theme/geometry bindings valid during teardown. This coordination
covers hosted widgets, not the shell's own startup IPC handlers.

If a registry entry has no component, known presentations retain their fallback
entry point. For an unfamiliar widget, the host reads the declared `barWidget`
entry point from `manifest.json` under the registry's public `sourceDir`.
It watches that file and rejects absolute paths and parent traversal. This
handles an observed Omarchy 4.0.4 startup issue without assuming a filename,
scanning plugin directories, polling, or loading an absent registry entry.

Mouse actions retain their original button. Audio right-click calls
`omarchy audio output volume mute-toggle` directly, without opening the mixer.

The full bar implements `summonBarWidget`, `hideBarWidget`,
`isBarWidgetOpen`, and `panelWidgetIdAt`. A host stays registered while its
lazy panel is unloaded. Standard shell shortcuts can therefore open it before
its first mouse click. Routing prefers an open panel, then the focused output.
Numbered shortcuts count visible panels in horizontal order.

Shortcut labels come from `omarchy menu keybindings --print`. The catalog reads
them at startup and refreshes when the watched user bindings change. Labels
match existing command descriptions. Tilelane does not edit `~/.config/hypr/bindings.lua`.
When `tilelaneSuperStart` is enabled, `SuperStartController.qml` registers a
runtime Hyprland release-only binding on `SUPER + Super_L` and `SUPER + Super_R`
that dispatches a `GlobalShortcut` (`tilelane:start.toggle`) into the shell
without spawning a process per keypress. Disabling the option or unloading
Tilelane disables only Tilelane's keybind handles so any user bindings on those
keys stay intact.

`BarMouseArea.qml` extends each control's clickable area to the bottom edge.
It clips horizontal click bounds to the visible task or tray viewport.
Start also reaches the left edge. The clock reaches the right edge.
The host's panel overlay can forward clicks to these same areas.
Status hover feedback follows the extended hit area too, including native
widgets that retain their own mouse handlers. Padding comes from the current
layout, so changing widget order or size keeps edge interaction intact.

## External text

All Text items owned by Tilelane explicitly use `Text.PlainText`. Bookmark
labels, app names, window titles, shortcut hints, clock formats, and status
labels remain literal strings; embedded markup cannot change their formatting
or load inline images. Hosted widgets retain responsibility for their own text.
The checker renders the production bookmark label with markup-like inputs and
checks every owned Text declaration for this policy.

## Files and settings

The taskbar defaults to a semi-transparent background. Right-clicking Start opens
a quick options menu to toggle `tilelaneSuperStart` (off by default) and
`tilelaneTranslucent` (on by default). Double-clicking unused bar space also
toggles `tilelaneTranslucent`. An existing saved choice takes precedence. Start
keeps its opaque menu background.

`TipController.qml` offers a dock move only when an enabled, always-visible
native dock shares the bottom edge outside fullscreen—on both tiled and floating
workspaces in Omarchy 4.6+, or on floating workspaces in Omarchy 4.5.
`DockTipDetector.qml` checks this condition, using the optional workspace-mode
helper when dock visibility is floating-only. The tip waits for a stable
overlap before appearing.
Left, Top, and Right run `omarchy dock position` followed by
`omarchy dock visibility hidden` (Omarchy 4.6+) or `omarchy dock autohide on`
(Omarchy 4.5). Both commands must succeed before the controller saves the tip's
dismissal. Errors keep the tip available for retry.
"Later" closes the card without dismissing the tip.

| Path                                                 | Use                                                |
| ---------------------------------------------------- | -------------------------------------------------- |
| `Quickshell.statePath("tilelane-minimized-v1.json")` | Minimize recovery journal                          |
| Omarchy `shell.json`                                 | Active bar, widgets, Tilelane pins and preferences |
| `$XDG_CONFIG_HOME/tilelane/pins.json`                | Read once for legacy preferences, never written    |

`XDG_CONFIG_HOME` defaults to `~/.config`.
Tilelane uses inline fields on the `bar` entry: `tilelanePins`,
`tilelaneStartPins`, `tilelaneIdentityOverrides`, `tilelaneDismissedTips`,
`tilelaneTranslucent`, `tilelaneSuperStart`, and `reducedMotion`. Dismissed tip IDs are independent,
so a later tip can still appear.
`tilelaneSettingsVersion: 1` records initialization. The injected `barConfig`
snapshot supplies current values. Saves use the scoped
`shell.mutateShellConfig()` callback, which lets the host persist bar changes.
Tilelane does not write `shell.json` directly or start a process to save pins.
Each action changes only its own field and preserves other bar and shell settings.

On first use, Tilelane reads identity overrides and reduced motion from the
old pin file. Existing inline values take precedence. Old pins are not imported.
Once initialized, Tilelane no longer reads the old file. Invalid legacy
preferences block initialization and report an error rather than being discarded.
Invalid inline fields use safe defaults without rewriting the stored data.
Valid fields remain usable. An unsupported settings version blocks writes.

Start includes Home and Trash when Folio is the active file manager (Omarchy
4.6+), or Home, Recent, Starred, Network, and Trash with Nautilus. It adds
bookmarks from `$XDG_CONFIG_HOME/gtk-3.0/bookmarks`, the file used by Files.
Bookmark labels and order follow that file. Duplicate URIs appear once.
Tilelane only reads bookmarks; users manage them in Files.
It falls back to `~/.gtk-bookmarks` when the GTK 3 bookmark file is unavailable.
File watchers reload bookmark and directory files before updating the Places
model. An empty GTK bookmark file means no bookmarks; it does not trigger the
legacy fallback.

`$XDG_CONFIG_HOME/user-dirs.dirs` supplies folder paths for icons such as
Documents and Downloads. It does not add places to the list.

Branding comes from Omarchy's user config directory. The launcher hide list
comes from `$OMARCHY_PATH/default/omarchy/launcher.hides`.
The shortcut catalog watches `~/.config/hypr/bindings.lua`.

## Processes and commands

| Owner                        | Trigger and work                                                                                                                                                |
| ---------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `OmarchyCapabilities.qml`    | One startup shell command checks workspace-layout, native-minimize, dock-visibility, and active file manager availability.                                      |
| `WorkspaceModeMonitor.qml`   | Supported hosts query candidate workspaces on changes and retry every 15 seconds while candidates exist. Inactive monitors have no watchers or retry timer.     |
| `DockTipDetector.qml`        | Startup and relevant config changes run `omarchy plugin list` to check whether the native dock is enabled. Mode queries require a possible bottom-dock overlap. |
| `TipController.qml`          | A chosen dock action runs `omarchy dock position` and then `omarchy dock visibility hidden` (4.6+) or `omarchy dock autohide on` (4.5).                         |
| `TrayIcon.qml`               | Roam pixmap changes can run `scripts/roam-tray-badge`; it reads a size-limited D-Bus pixmap with a timeout.                                                     |
| `WindowActions.qml`          | A window action or unload can run validated `hyprctl eval`; supported floating-workspace minimization moves to the native dock with cursor warps suppressed.    |
| `SuperStartController.qml`   | Startup, setting toggles, Hyprland config reloads while enabled, and unload run `hyprctl eval` to enable or disable Tilelane's runtime Super release handles.   |
| `WindowModel.qml`            | New windows can run `scripts/window-application-identities` with bounded retries.                                                                               |
| `ApplicationCatalog.qml`     | Startup, app-list changes, icon-revision link changes, and opening Start can run `scripts/application-icons` when the host has no app-library refresh API.      |
| `ApplicationCatalog.qml`     | Startup and catalog changes can run `scripts/hidden-desktop-entries`.                                                                                           |
| `ApplicationCatalog.qml`     | App launch uses `uwsm-app`, `gtk-launch`, or `scripts/launch-application`.                                                                                      |
| `scripts/launch-application` | Can query Ctrl state, call `xdg-terminal-exec --print-id`, dispatch a floating launch, and check new clients with `jq`.                                         |
| `ShortcutCatalog.qml`        | Startup and a binding-file change run `omarchy menu keybindings --print`.                                                                                       |
| `ApplicationCatalog.qml`     | Opening a place uses the launch helper to run the configured file manager (`folio` on 4.6+, mapping `trash:///` to Trash/files; `nautilus` on 4.5).             |
| `PanelControl.qml`           | Audio right-click runs Omarchy's output mute command.                                                                                                           |
| `Bar.qml` and hosted widgets | Native widget actions can run their configured commands through `Commons.Util.execDetached`.                                                                    |

Weather refreshes after logind reports wake-up and when a network connection
returns. One shared `WeatherRefreshController` monitors `PrepareForSleep` with
`dbus-monitor --system` while weather widgets are loaded, and stays idle while
Weather is unloaded on demand. It waits for a connected
network device, coalesces events for two seconds, then calls each monitor's
native weather refresh method without opening its panel. Omarchy retains its
normal refresh interval and request retries. No other widget is refreshed by
this controller. A disconnected event monitor retries after 30 seconds.

The five runtime helper scripts are `application-icons`, `hidden-desktop-entries`,
`window-application-identities`, `launch-application`, and `roam-tray-badge`.
They require Bash and standard system utilities; launch handling also uses `jq`,
and the bounded Roam pixmap reader uses `busctl`, `jq`, `timeout`, and `head`.
There is no installer hook, downloaded runtime code, compiled helper, privilege
request, or Tilelane-owned service. Hosted Omarchy widgets keep their upstream
refresh schedules and command behavior, with the weather wake/reconnect trigger
described above. A process-free claim would be false.

A resident helper would need a specific capability, measurements, and a
packaging review. The weather event listener is a read-only system-bus monitor;
it is stopped when weather is removed.

## Diagnostics

The `tilelane` IPC target returns counts, revisions, workspace placement,
control state, configured widget IDs/order, and targeted action results. It omits titles, command lines,
account data, and registry source paths. Address lookup needs a supplied PID
or app ID. Window state and actions need a supplied address.
These commands run in the user's session. They are not an authorization layer.
