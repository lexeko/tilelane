# Changelog

## Unreleased

- Replace the separate workspace switcher with inline workspace controls in the
  taskbar. Click a group's workspace number or an in-place empty slot to switch
  workspaces, hover the task area to open the next empty workspace, and click
  an active empty slot to open Start.
- Drag a workspace number onto another group or an empty slot to reorder
  workspaces on that monitor. Windows stay together.
- Drag taskbar pinned apps to reorder them directly on the bar.
- Drag status widgets to reorder them or move them into and out of the tray
  drawer, and drag tray app icons to pin, reorder, or unpin them. Click or
  right-click the tray arrow to pin or hide tray icons.
- Browse apps in a three-column Start grid. Type to filter apps and clear
  the search with ×. Places stays visible on the right with Folio line icons.
- Find Omarchy menu, status indicators, and System at the bottom of Start.
- A short line marks minimized windows. A dot marks windows that need attention.
- Start shows only the logo in your theme’s accent color.
- Show a steady highlight while a pinned app opens.
- Resolve tray app icons through installed desktop entries and icon themes,
  improve symbolic tinting, and fit padded tray icons to the bar icon size.
- Filter unidentified XWayland popup stubs from the taskbar.

## 0.5.3

- Support Omarchy 4.6 alongside Omarchy 4.5.
- Open Start folders with Folio on Omarchy 4.6 while keeping Nautilus on
  Omarchy 4.5.
- Update app icons automatically when switching themes or icon sets in
  Omarchy 4.6, and keep icon scans fast and lightweight.
- Show the Dock tip on both tiled and floating workspaces in Omarchy 4.6 using
  the new dock visibility setting.
- Fix Network, Chrome, and Superwhisper icons, and add labels for Omarchy 4.6's
  Passwordless Sudo and Passwordless Login indicators.
- Show Tilelane's version and a Report issue link in the Start right-click menu.

## 0.5.2

- Load widgets configured in Omarchy 4.5's `centerBegin` and `centerEnd`
  sections, including Weather, Elsewhen, and System Update in the stock layout,
  and read widget settings from those sections.

## 0.5.1

- Show the current weather condition icon in Omarchy's weather popup when
  forecast data arrives without an Open-Meteo icon, avoiding a leading em dash
  next to the temperature.

## 0.5.0

- Add a Start right-click menu with options to open Start by tapping Super
  (off by default) and toggle the semi-transparent taskbar background (on by
  default).
- Load Omarchy's weather panel on demand when clicked or summoned, and unload
  it after closing, while keeping a weather icon visible on the bar.
- Show Omarchy 4.5 input-method labels in the keyboard layout widget and update
  the clock every second when its format includes seconds.
- Follow symlinked desktop directories and `.desktop`-suffixed hide-list
  entries, prefer higher-resolution app icons, and pass `--` to `gtk-launch`.
- Normalize window addresses in window actions, stop pending identity probes
  when windows close, cap Roam tray badge reads, and keep the workspace fan
  from reopening while collapsing.

## 0.4.0

- Require Omarchy 4.5 or newer. Tilelane 0.3.0 was the last release tested on 4.0.6.
- Show workspace numbers 1–10 on each monitor and switch within that monitor's
  own workspaces. Include workspaces temporarily hosted after a monitor disconnect.
- Keep tray and status icons evenly sized, including Dropbox, Tailscale,
  battery, and weather. Follow Omarchy's theme icon sizing.
- Show the same update availability on every monitor.
- Refresh weather after waking from sleep or reconnecting to the network.
- Refresh newly installed app icons in Start and the taskbar without restarting
  the shell.
- Keep already-restored windows on their current workspace when Tilelane reloads
  or is disabled.
- Respect hidden apps across user and system directories, and apply launcher
  hide-list changes without restarting the shell.
- Focus restored windows when the normal restore needs a fallback.
- Remove closed windows from the taskbar even if their native close signal is missed.

## 0.3.0

- Support Omarchy 4.5 RC while keeping compatibility with 4.0.6. Use native
  translations for tips when available, with English as the fallback.
- Restore windows minimized through Omarchy's titlebar or dock. On floating
  workspaces, let the dock and Tilelane restore the same minimized windows.
- Keep hidden windows available in the dock when their workspace switches
  from tiled to floating mode.
- Fix task activation and restore choosing the wrong window on older Omarchy.
  Keep the pointer in place when minimizing to the newer dock.
- Group tasks by workspace number, then by window opening order.
- Make the taskbar semi-transparent by default. Double-click empty space to
  toggle opacity. Keep saved choices and the opaque Start menu.
- Add a Dock tip when Omarchy's dock overlaps the taskbar. Choose another edge
  to move the dock and enable auto-hide. Remember resolved or dismissed tips.
- Use Omarchy's native Start indicators and hide those with no visible content.
  Keep icon sizes consistent across the tested Omarchy versions.
- Improve weather, Dropbox, and other status icon sizes.
- Show Roam's installed tray icon and a red badge for unread messages.

## 0.2.2

- Restrict application tray images to installed icon themes, ignoring
  application-provided paths and opaque image handles before image loading.
- Use a generic icon for private-file and pixmap-only artwork while preserving
  tray menus, clicks, scrolling, and tooltips.
- Add regression coverage for tray image sources and retain symbolic colors,
  colored badges, and icon sizes.

## 0.2.1

- Tighten tray and status control spacing while preserving icon sizes and
  clear gaps between groups.
- Share fixed-font rendering across panel, battery, and standard native status
  icons, keeping related symbols at a stable scale as their state changes.
- Fit weather glyphs within a consistent maximum extent and bring the update
  indicator into the shared status renderer.
- Verify compatibility with Omarchy 4.0.5 and Qt 6.12.

## 0.2.0

- Size task buttons to their titles, keeping short titles compact. When space
  runs out, longer buttons shrink to 105 scaled pixels before scrolling begins.
- Scroll newly opened windows' task buttons fully into view.
- Keep Start's indicator icons visible under opaque hover highlights.
- Balance the Start button's left and right padding.
- Shorten the workspace hint to "Move to monitor".
- Add task-sizing diagnostics that omit window titles.
- Remove Python from the test suite. The test drivers use Node.js built-in modules.
- Simplify the README and move detailed setup guidance into linked guides.

## 0.1.1

- Display bookmark names and other Tilelane labels as plain text, preventing
  embedded markup from changing their appearance or loading inline images.

## 0.1.0

First release.

- A bottom taskbar on each monitor, inside Omarchy's existing shell process.
- One task per window, kept in opening order across focus and minimize changes.
- Minimize and restore that preserve tiled or floating mode and pointer position.
- Separate taskbar and Start pins, app search, and Files bookmarks in Places.
- Desktop-entry icons, with terminal-app and web-app matching.
- Normal and floating launches for apps and folders.
- Window context menus with Omarchy's shortcut hints.
- Per-monitor workspace switching, tray icons, and configured Omarchy widgets.
- Native panel shortcuts, with panels opening on the relevant monitor.
- Dynamic widget loading, stable panel state during reordering, and cleanup on reload.
- Start dismissal on outside clicks, including clicks on another monitor.
- Omarchy themes, menu rounding, and shared hover and open-panel styling.
- Screen-edge click areas, delayed hover drawers, and fading task overflow.
- Keyboard navigation, accessible names, and reduced motion.
- Pins and preferences stored in Omarchy's shell settings.
