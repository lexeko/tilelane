pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Io

QtObject {
    id: root

    property bool checked: false
    property bool workspaceLayout: false
    property bool nativeMinimize: false
    property bool dockVisibility: false
    property string fileManager: ""

    // Fixed command names only. Discover once per bar instance, not per window
    // or on a timer; a shell restart discovers capabilities after an upgrade.
    property Process probe: Process {
        command: ["sh", "-c", "command -v omarchy-hyprland-workspace-layout-current >/dev/null 2>&1 && printf 'layout\\n'; command -v omarchy-hyprland-window-minimize >/dev/null 2>&1 && printf 'minimize\\n'; if command -v omarchy-dock >/dev/null 2>&1; then case \"$(omarchy-dock --help 2>&1)\" in *visibility*) printf 'dock-visibility\\n' ;; esac; fi; default_fm=''; if command -v xdg-mime >/dev/null 2>&1; then default_fm=$(xdg-mime query default inode/directory 2>/dev/null || true); fi; if [ \"$default_fm\" = 'folio.desktop' ] && command -v folio >/dev/null 2>&1; then printf 'file-manager:folio\\n'; elif [ \"$default_fm\" = 'org.gnome.Nautilus.desktop' ] && command -v nautilus >/dev/null 2>&1; then printf 'file-manager:nautilus\\n'; elif command -v folio >/dev/null 2>&1; then printf 'file-manager:folio\\n'; elif command -v nautilus >/dev/null 2>&1; then printf 'file-manager:nautilus\\n'; fi; :"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                const found = text.trim().split("\n");
                root.workspaceLayout = found.indexOf("layout") !== -1;
                root.nativeMinimize = found.indexOf("minimize") !== -1;
                root.dockVisibility = found.indexOf("dock-visibility") !== -1;
                root.fileManager = found.indexOf("file-manager:folio") !== -1 ? "folio" : found.indexOf("file-manager:nautilus") !== -1 ? "nautilus" : "";
                root.checked = true;
            }
        }
    }
}
