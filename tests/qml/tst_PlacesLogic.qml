import QtQuick
import QtTest
import "../../qml/PlacesLogic.js" as PlacesLogic
import "../../qml/components"

TestCase {
    name: "PlacesLogic"

    PlaceIcon {
        id: placeIcon

        width: 18
        height: 18
    }

    function test_bookmarksPreserveFilesOrderLabelsAndDeduplicate() {
        const bookmarks = "file:///home/example/Documents Documents\nfile:///tmp/Notes%20Here\nfile:///tmp/Notes%20Here Duplicate\nsmb://server/share Team files\n";
        const userDirs = "XDG_DOCUMENTS_DIR=\"$HOME/Documents\"\n";
        const places = PlacesLogic.parseBookmarks(bookmarks, userDirs, "/home/example");
        compare(places.length, 3);
        compare(places[0].name, "Documents");
        compare(places[0].iconName, "folder-documents-symbolic");
        compare(places[1].name, "Notes Here");
        compare(places[2].name, "Team files");
    }

    function test_twoGroupsAreSeparatedOnlyWhenFilesHasPins() {
        const primary = [
            {
                "name": "Home"
            }
        ];
        compare(PlacesLogic.combined(primary, []).length, 1);
        const combined = PlacesLogic.combined(primary, [
            {
                "name": "Documents"
            }
        ]);
        compare(combined.length, 3);
        verify(combined[1].divider);
        compare(combined[2].name, "Documents");
    }

    function test_malformedBookmarksAreIgnored() {
        const places = PlacesLogic.parseBookmarks("not-a-uri\n# comment\n\n", "", "/home/example");
        compare(places.length, 0);
    }

    function test_primaryPlacesAdaptToActiveFileManager() {
        const nautilus = PlacesLogic.primaryPlaces("/home/example", "nautilus");
        compare(nautilus.map(item => item.name), ["Home", "Recent", "Starred", "Network", "Trash"]);
        compare(nautilus[0].uri, "/home/example");
        compare(nautilus[4].uri, "trash:///");

        const fallback = PlacesLogic.primaryPlaces("/home/example", "");
        compare(fallback.map(item => item.name), ["Home", "Recent", "Starred", "Network", "Trash"]);

        const folio = PlacesLogic.primaryPlaces("/home/example", "folio");
        compare(folio.map(item => item.name), ["Home", "Trash"]);
        compare(folio[0].uri, "/home/example");
        compare(folio[1].uri, "trash:///");
    }

    function test_folioGlyphMappingCoversPlacesAndFallsBackToFolder() {
        compare(PlacesLogic.folioGlyphName("user-home-symbolic"), "home");
        compare(PlacesLogic.folioGlyphName("user-trash-symbolic"), "trash");
        compare(PlacesLogic.folioGlyphName("document-open-recent-symbolic"), "recent");
        compare(PlacesLogic.folioGlyphName("starred-symbolic"), "starred");
        compare(PlacesLogic.folioGlyphName("network-workgroup-symbolic"), "tailnet");
        compare(PlacesLogic.folioGlyphName("folder-documents-symbolic"), "documents");
        compare(PlacesLogic.folioGlyphName("folder-download-symbolic"), "downloads");
        compare(PlacesLogic.folioGlyphName("folder-music-symbolic"), "music");
        compare(PlacesLogic.folioGlyphName("folder-pictures-symbolic"), "pictures");
        compare(PlacesLogic.folioGlyphName("folder-videos-symbolic"), "videos");
        compare(PlacesLogic.folioGlyphName("folder-symbolic"), "folder");
        compare(PlacesLogic.folioGlyphName("folder-publicshare-symbolic"), "folder");
        compare(PlacesLogic.folioGlyphName(""), "folder");
    }

    function test_placeIconBuildsSharpAndRoundedPaths() {
        const glyphs = ["home", "trash", "documents", "downloads", "pictures", "music", "videos", "folder", "recent", "starred", "tailnet"];
        for (let i = 0; i < glyphs.length; i++) {
            placeIcon.glyphName = glyphs[i];
            placeIcon.rounded = false;
            verify(placeIcon.svgPath.length > 0, glyphs[i]);
            placeIcon.rounded = true;
            verify(placeIcon.svgPath.length > 0, glyphs[i]);
        }
        placeIcon.glyphName = "folder";
        placeIcon.rounded = false;
        const sharpFolder = placeIcon.svgPath;
        placeIcon.rounded = true;
        verify(placeIcon.svgPath !== sharpFolder);
    }
}
