import QtQuick
import QtTest
import "../../qml/components"

TestCase {
    id: testCase

    name: "TrayIconRendering"
    when: windowShown
    visible: true
    width: 64
    height: 64

    Rectangle {
        id: background

        anchors.fill: parent
        color: "black"
    }

    TrayIcon {
        id: icon

        source: "image://icon/badge-symbolic"
        iconSize: 64
        foreground: "#c0c0c0"
    }

    function sample(picture, x, y) {
        return picture.pixel(Math.floor(picture.width * x), Math.floor(picture.height * y));
    }

    function test_symbolicColors_data() {
        return [
            {
                "tag": "dark theme",
                "foreground": "#c0c0c0",
                "background": "black"
            },
            {
                "tag": "light theme",
                "foreground": "#202020",
                "background": "white"
            }
        ];
    }

    function test_symbolicColors(data) {
        icon.source = "image://icon/badge-symbolic";
        icon.foreground = data.foreground;
        background.color = data.background;
        tryVerify(function () {
            const picture = grabImage(testCase);
            return sample(picture, 0.25, 0.25) == icon.foreground;
        });
        const picture = grabImage(testCase);
        compare(sample(picture, 0.75, 0.25), Qt.rgba(242 / 255, 60 / 255, 52 / 255, 1));
        compare(sample(picture, 0.25, 0.75), Qt.rgba(32 / 255, 128 / 255, 224 / 255, 1));
        // A translucent badge keeps its hue and blends with the background.
        const translucent = sample(picture, 0.75, 0.75);
        verify(translucent.g > translucent.b && translucent.b > translucent.r);
        const expectedGreen = 0.5 * (192 / 255 + background.color.g);
        verify(Math.abs(translucent.g - expectedGreen) < 0.02);
    }

    function test_darkNeutralSymbolicInksAreTinted_data() {
        return [
            {
                "tag": "dark theme",
                "foreground": "#a9b1d6",
                "background": "#1a1b26"
            },
            {
                "tag": "light theme",
                "foreground": "#202020",
                "background": "white"
            }
        ];
    }

    function test_darkNeutralSymbolicInksAreTinted(data) {
        icon.source = "image://icon/dark-neutral-symbolic";
        icon.foreground = data.foreground;
        background.color = data.background;
        tryVerify(function () {
            const picture = grabImage(testCase);
            return sample(picture, 0.25, 0.25) == icon.foreground;
        });
        const picture = grabImage(testCase);
        // Breeze #232629, Adwaita #2e3436, and Breeze #31363b all tint to foreground.
        compare(sample(picture, 0.25, 0.25), icon.foreground);
        compare(sample(picture, 0.75, 0.25), icon.foreground);
        compare(sample(picture, 0.25, 0.75), icon.foreground);
        // Saturated status badge stays red.
        compare(sample(picture, 0.75, 0.75), Qt.rgba(242 / 255, 60 / 255, 52 / 255, 1));
    }

    function test_fullColorIconIsUntouched() {
        icon.source = "image://icon/badge";
        tryVerify(function () {
            return sample(grabImage(testCase), 0.25, 0.25) == Qt.rgba(1, 1, 1, 1);
        });
        compare(sample(grabImage(testCase), 0.75, 0.25), Qt.rgba(242 / 255, 60 / 255, 52 / 255, 1));
    }

    function test_translucentForegroundIsPremultiplied() {
        icon.source = "image://icon/badge-symbolic";
        background.color = "black";
        icon.foreground = Qt.rgba(1, 1, 1, 0.5);
        tryVerify(function () {
            const neutral = sample(grabImage(testCase), 0.25, 0.25);
            return Math.abs(neutral.r - 0.5) < 0.03 && Math.abs(neutral.g - 0.5) < 0.03 && Math.abs(neutral.b - 0.5) < 0.03;
        });
    }

    function test_paddedIconScalesToOpticalTarget() {
        icon.source = "image://icon/padded-icon";
        background.color = "black";
        icon.foreground = "white";
        // padded-icon.svg draws a 40x48 box inside 64x64 (75% height), so
        // optical bounds should scale it to ~1.33x and fill top/bottom edges.
        tryVerify(function () {
            return icon.opticalScale > 1.25 && icon.opticalScale < 1.42;
        });
        tryVerify(function () {
            const picture = grabImage(testCase);
            const topCenter = sample(picture, 0.5, 0.05);
            const bottomCenter = sample(picture, 0.5, 0.95);
            return topCenter.b > 0.8 && bottomCenter.b > 0.8;
        });
    }
}
