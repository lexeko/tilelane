import QtQuick
import QtTest
import "../../qml/components"
import "../../qml/TrayIconSource.js" as TrayIconSource

TestCase {
    id: testCase

    name: "TrayIconSourceBoundary"
    when: windowShown
    visible: true
    width: 64
    height: 64

    TrayIcon {
        id: icon

        source: ""
        iconSize: 32
        foreground: "white"
    }

    function test_roamUnreadBadge() {
        const badge = findChild(icon, "roamUnreadBadge");
        const probe = findChild(icon, "roamBadgeProbe");
        verify(badge);
        verify(probe);

        icon.trayItemId = "Roam_status_icon_1";
        icon.source = "image://qspixmap/current-roam-pixmap";
        compare(icon.badgeReady, true);
        compare(icon.roamPixmap, true);
        tryCompare(probe, "running", true);
        compare(badge.visible, false);

        probe.stdout.text = "1\n";
        probe.stdout.streamFinished();
        compare(badge.visible, true);

        probe.running = false;
        icon.source = "image://qspixmap/next-roam-pixmap";
        tryCompare(probe, "running", true);
        probe.stdout.text = "0\n";
        probe.stdout.streamFinished();
        compare(badge.visible, false);

        icon.source = "image://qsimage/older-roam-pixmap";
        compare(icon.roamPixmap, true);

        icon.source = "image://icon/roam";
        tryCompare(badge, "visible", false);
        tryCompare(icon, "roamUnread", false);
    }

    function test_sources_data() {
        const generic = "image://icon/application-x-executable";
        const roam = "image://icon/roam?fallback=application-x-executable";
        const badge = "image://icon/badge?fallback=application-x-executable";
        const symbolic = "image://icon/badge-symbolic?fallback=application-x-executable";
        return [
            {
                tag: "theme name",
                input: "image://icon/badge",
                expected: badge
            },
            {
                tag: "symbolic",
                input: "image://icon/badge-symbolic",
                expected: symbolic
            },
            {
                tag: "theme path removed",
                input: "image://icon/badge?path=/tmp/benign",
                expected: badge
            },
            {
                tag: "symbolic path removed",
                input: "image://icon/badge-symbolic?path=/tmp/benign",
                expected: symbolic
            },
            {
                tag: "fallback replaced",
                input: "image://icon/badge?fallback=/tmp/benign.svg",
                expected: badge
            },
            {
                tag: "query combination removed",
                input: "image://icon/badge?fallback=other?path=/tmp/benign",
                expected: badge
            },
            {
                tag: "query escaped separators",
                input: "image://icon/badge?path=%2Ftmp%2Fbenign",
                expected: badge
            },
            {
                tag: "namespaced name",
                input: "image://icon/org.example.App_1",
                expected: "image://icon/org.example.App_1?fallback=application-x-executable"
            },
            {
                tag: "empty",
                input: "",
                expected: generic
            },
            {
                tag: "empty name",
                input: "image://icon/?path=/tmp/benign",
                expected: generic
            },
            {
                tag: "absolute name",
                input: "image://icon//tmp/benign.svg",
                expected: generic
            },
            {
                tag: "relative path",
                input: "image://icon/../benign.svg",
                expected: generic
            },
            {
                tag: "nested path",
                input: "image://icon/subdir/benign.svg",
                expected: generic
            },
            {
                tag: "escaped slash",
                input: "image://icon/%2Ftmp%2Fbenign.svg",
                expected: generic
            },
            {
                tag: "double escaping",
                input: "image://icon/%252Ftmp%252Fbenign.svg",
                expected: generic
            },
            {
                tag: "escaped dot",
                input: "image://icon/%2E%2E/benign.svg",
                expected: generic
            },
            {
                tag: "backslash",
                input: "image://icon/subdir\\benign.svg",
                expected: generic
            },
            {
                tag: "fragment",
                input: "image://icon/badge#other",
                expected: generic
            },
            {
                tag: "colon",
                input: "image://icon/file:benign.svg",
                expected: generic
            },
            {
                tag: "space",
                input: "image://icon/badge other",
                expected: generic
            },
            {
                tag: "newline",
                input: "image://icon/badge\n",
                expected: generic
            },
            {
                tag: "nul",
                input: "image://icon/badge\u0000",
                expected: generic
            },
            {
                tag: "opaque provider",
                input: "image://qsimage/1/2",
                expected: generic
            },
            {
                tag: "current opaque pixmap provider",
                input: "image://qspixmap/1/2",
                expected: generic
            },
            {
                tag: "Roam pixmap uses installed icon",
                input: "image://qsimage/1/2",
                itemId: "Roam_status_icon_1",
                expected: roam
            },
            {
                tag: "Roam named icon remains named",
                input: "image://icon/badge",
                itemId: "Roam_status_icon_2",
                expected: badge
            },
            {
                tag: "Roam identity cannot forward a path",
                input: "image://icon/../benign.svg",
                itemId: "Roam_status_icon_1",
                expected: roam
            },
            {
                tag: "Chrome pixmap uses google-chrome icon",
                input: "image://qsimage/1/2",
                itemId: "chrome_status_icon_1",
                itemLabel: "Google Chrome",
                expected: "image://icon/google-chrome?fallback=application-x-executable"
            },
            {
                tag: "Chromium pixmap uses chromium icon",
                input: "image://qsimage/1/2",
                itemId: "chrome_status_icon_1",
                itemLabel: "Chromium",
                expected: "image://icon/chromium?fallback=application-x-executable"
            },
            {
                tag: "Brave pixmap uses brave-desktop icon",
                input: "image://qsimage/1/2",
                itemId: "chrome_status_icon_1",
                itemLabel: "Brave",
                expected: "image://icon/brave-desktop?fallback=application-x-executable"
            },
            {
                tag: "Chrome identity cannot forward a path",
                input: "image://icon/../benign.svg",
                itemId: "chrome_status_icon_1",
                itemLabel: "Google Chrome",
                expected: "image://icon/google-chrome?fallback=application-x-executable"
            },
            {
                tag: "Superwhisper path uses superwhisper icon",
                input: "/run/user/1000/superwhisper-tray-1353-0/IconReady-ready-dark-1.svg",
                itemId: "superwhisper",
                itemLabel: "Superwhisper",
                expected: "image://icon/superwhisper?fallback=application-x-executable"
            },
            {
                tag: "similar Superwhisper identity remains generic",
                input: "/run/user/1000/superwhisper-tray-1353-0/IconReady-ready-dark-1.svg",
                itemId: "superwhisper-extra",
                expected: generic
            },
            {
                tag: "similar identity remains generic",
                input: "image://qsimage/1/2",
                itemId: "Roam_status_icon_1_extra",
                expected: generic
            },
            {
                tag: "other pixmap remains generic",
                input: "image://qsimage/1/2",
                itemId: "Other_status_icon_1",
                expected: generic
            },
            {
                tag: "unknown provider",
                input: "image://other/badge",
                expected: generic
            },
            {
                tag: "file URL",
                input: String(Qt.resolvedUrl("../render/fixtures/badge.svg")),
                expected: generic
            },
            {
                tag: "relative file",
                input: "../render/fixtures/badge.svg",
                expected: generic
            },
            {
                tag: "HTTPS URL",
                input: "https://example.invalid/benign.svg",
                expected: generic
            },
            {
                tag: "data URL",
                input: "data:image/svg+xml,<svg/>",
                expected: generic
            },
            {
                tag: "long name",
                input: "image://icon/" + "a".repeat(129),
                expected: generic
            },
            {
                tag: "long query",
                input: "image://icon/badge?path=" + "a".repeat(4096),
                expected: generic
            }
        ];
    }

    function test_sources(data) {
        // Reset first so every case exercises a new request, including safe ->
        // rejected transitions. Both providers record requests at the decoder.
        const image = findChild(icon, "trayImage");
        image.cache = false;
        icon.trayItemId = data.itemId || "";
        icon.trayItemLabel = data.itemLabel || "";
        icon.source = "image://icon/reset";
        tryCompare(image, "status", Image.Ready);
        const previousCount = iconRequests.count;
        icon.source = data.input;
        tryVerify(function () {
            return iconRequests.count > previousCount;
        });
        tryCompare(image, "status", Image.Ready);
        compare(String(image.source), data.expected);
        compare(iconRequests.last, data.expected.slice("image://".length));
        compare(icon.symbolic, data.expected.indexOf("badge-symbolic?") !== -1);
        compare(icon.width, 32);
        compare(icon.height, 32);
    }

    function test_nonStringsFailClosed() {
        for (const source of [null, undefined, 42,
            {},
            []])
            compare(TrayIconSource.resolveIcon(source).source, "image://icon/application-x-executable");
    }

    function test_catalogAndDesktopEntryResolution() {
        const entries = [
            {
                id: "brave-browser",
                name: "Brave",
                startupClass: "brave-browser",
                icon: "brave-desktop"
            },
            {
                id: "dropbox",
                name: "Dropbox",
                startupClass: "dropbox",
                icon: "dropbox"
            },
            {
                id: "md.obsidian.Obsidian",
                name: "Obsidian",
                startupClass: "obsidian",
                icon: "obsidian"
            },
            {
                id: "org.telegram.desktop",
                name: "Telegram Desktop",
                startupClass: "org.telegram.desktop",
                icon: "org.telegram.desktop"
            },
            {
                id: "evil-path-app",
                name: "Evil Path App",
                startupClass: "evil-path-app",
                icon: "/tmp/should-never-load.svg"
            }
        ];
        const indexed = {
            "brave-desktop": "file:///user/icons/hicolor/scalable/apps/brave-desktop.svg?theme=1",
            "org.telegram.desktop-mute-symbolic": "file:///usr/share/icons/hicolor/symbolic/apps/org.telegram.desktop-mute-symbolic.svg",
            "dropbox": "file:///user/icons/hicolor/scalable/apps/dropbox.svg?theme=1",
            "obsidian": "file:///usr/share/icons/hicolor/512x512/apps/obsidian.png",
            "application-x-executable": "file:///user/icons/hicolor/scalable/apps/application-x-executable.svg?theme=1"
        };
        const themedOnly = {
            "network-vpn-symbolic": true
        };
        const resolver = {
            entries: entries,
            trustedUrl: function (name) {
                return indexed[name] || "";
            },
            hasThemeIcon: function (name) {
                return Boolean(indexed[name] || themedOnly[name]);
            }
        };

        // Brave pixmap matches installed brave-browser.desktop -> brave-desktop.
        const brave = TrayIconSource.resolveIcon("image://qspixmap/1/2", "chrome_status_icon_1", "Brave", "", resolver);
        compare(brave.source, indexed["brave-desktop"]);
        compare(brave.iconName, "brave-desktop");
        compare(brave.symbolic, false);

        // Telegram symbolic icon prefers trusted hicolor index over qtengine/breeze and stays symbolic.
        const telegram = TrayIconSource.resolveIcon("image://icon/org.telegram.desktop-mute-symbolic", "TelegramDesktop", "Telegram Desktop (23)", "TelegramDesktop", resolver);
        compare(telegram.source, indexed["org.telegram.desktop-mute-symbolic"]);
        compare(telegram.iconName, "org.telegram.desktop-mute-symbolic");
        compare(telegram.symbolic, true);

        // Private IconThemePath icon missing from system themes falls back to installed desktop entry.
        const dropbox = TrayIconSource.resolveIcon("image://icon/dropboxstatus-idle?path=/opt/dropbox/images", "dropbox-client-1912", "", "dropbox", resolver);
        compare(dropbox.source, indexed["dropbox"]);
        compare(dropbox.iconName, "dropbox");
        compare(dropbox.symbolic, false);

        // Unlisted pixmap-only app resolves automatically via reverse-DNS desktop entry.
        const obsidian = TrayIconSource.resolveIcon("image://qspixmap/9/1", "obsidian_1", "Obsidian", "", resolver);
        compare(obsidian.source, indexed["obsidian"]);
        compare(obsidian.iconName, "obsidian");
        compare(obsidian.symbolic, false);

        // Status-only icon not in app index keeps sanitized image://icon/ lookup.
        const vpn = TrayIconSource.resolveIcon("image://icon/network-vpn-symbolic?path=/tmp/bad", "vpn", "VPN", "", resolver);
        compare(vpn.source, "image://icon/network-vpn-symbolic?fallback=application-x-executable");
        compare(vpn.symbolic, true);

        // Truly unknown app prefers indexed fallback over Adwaita's broken clipPath SVG.
        const unknown = TrayIconSource.resolveIcon("image://qspixmap/3/4", "unknown-tray", "Unknown", "", resolver);
        compare(unknown.source, indexed["application-x-executable"]);
        compare(unknown.iconName, "application-x-executable");
        compare(unknown.symbolic, false);

        // Desktop entry with an absolute path in Icon= is rejected cleanly.
        const evil = TrayIconSource.resolveIcon("image://qspixmap/5/6", "evil-path-app", "Evil Path App", "", resolver);
        compare(evil.source, indexed["application-x-executable"]);
        compare(evil.iconName, "application-x-executable");
    }

    QtObject {
        id: mockCatalog

        property int revision: 0
        property int indexRevision: 0
        property int iconThemeRevision: 0
        property var entries: [
            {
                id: "brave-browser",
                name: "Brave",
                startupClass: "brave-browser",
                icon: "brave-desktop"
            }
        ]
        property var iconIndex: ({
                "brave-desktop": "/tmp/brave-desktop.svg"
            })

        function trustedIconUrl(name) {
            if (!iconIndex[name])
                return "";
            return "image://icon/" + name + "?rev=" + iconThemeRevision;
        }

        function hasThemeIcon(name) {
            return Boolean(iconIndex[name]);
        }
    }

    function test_trayIconUpdatesWithCatalogRevisions() {
        icon.applicationCatalog = mockCatalog;
        icon.trayItemId = "chrome_status_icon_1";
        icon.trayItemLabel = "Brave";
        icon.source = "image://qspixmap/1/2";
        compare(icon.resolvedIconName, "brave-desktop");
        compare(icon.safeSource, "image://icon/brave-desktop?rev=0");
        compare(icon.symbolic, false);

        mockCatalog.iconThemeRevision = 1;
        compare(icon.safeSource, "image://icon/brave-desktop?rev=1");

        icon.trayItemId = "TelegramDesktop";
        icon.trayItemLabel = "Telegram Desktop (5)";
        mockCatalog.iconIndex = {
            "org.telegram.desktop-mute-symbolic": "/usr/share/icons/hicolor/symbolic/apps/org.telegram.desktop-mute-symbolic.svg"
        };
        icon.source = "image://icon/org.telegram.desktop-mute-symbolic";
        compare(icon.resolvedIconName, "org.telegram.desktop-mute-symbolic");
        compare(icon.symbolic, true);

        icon.applicationCatalog = null;
    }

    function test_opticalBoundsCalculation() {
        function makeRgba(size, x0, y0, x1, y1, alpha) {
            const buf = new Array(size * size * 4).fill(0);
            for (let y = y0; y <= y1; y++) {
                for (let x = x0; x <= x1; x++) {
                    const offset = (y * size + x) * 4;
                    buf[offset] = 255;
                    buf[offset + 1] = 255;
                    buf[offset + 2] = 255;
                    buf[offset + 3] = alpha;
                }
            }
            return buf;
        }

        // Full-bleed icon keeps 1.0 scale and centered origin.
        const full = TrayIconSource.opticalBoundsFromRgba(makeRgba(32, 0, 0, 31, 31, 255), 32, 32);
        compare(full.scale, 1);
        compare(full.centerX, 0.5);
        compare(full.centerY, 0.5);

        // Padded 24x26 icon inside 32x32 scales by 32/26 and computes exact center.
        const padded = TrayIconSource.opticalBoundsFromRgba(makeRgba(32, 4, 2, 27, 27, 255), 32, 32);
        verify(Math.abs(padded.scale - 32 / 26) < 0.001);
        verify(Math.abs(padded.centerX - 0.5) < 0.001);
        verify(Math.abs(padded.centerY - (2 + 27 + 1) / 64) < 0.001);

        // Very small artwork clamps to 1.5x so tiny badges never blow up.
        const tiny = TrayIconSource.opticalBoundsFromRgba(makeRgba(32, 14, 14, 17, 17, 255), 32, 32);
        compare(tiny.scale, 1.5);

        // Translucent artwork falls back to the lower alpha threshold.
        const faint = TrayIconSource.opticalBoundsFromRgba(makeRgba(32, 4, 4, 27, 27, 48), 32, 32);
        verify(Math.abs(faint.scale - 32 / 24) < 0.001);

        // Empty or invalid buffers return safe defaults.
        const empty = TrayIconSource.opticalBoundsFromRgba(new Array(32 * 32 * 4).fill(0), 32, 32);
        compare(empty.scale, 1);
        compare(TrayIconSource.opticalBoundsFromRgba(null, 32, 32).scale, 1);
    }
}
