import "../../qml/BarGeometry.js" as BarGeometry
import QtQuick
import QtTest

TestCase {
    function test_statusIconSizeUsesThemeTokenWithoutDoubleScaling() {
        compare(BarGeometry.statusIconSize(12, 1, 1, true), 12);
        compare(BarGeometry.statusIconSize(18, 1.5, 1.5, true), 18);
        compare(BarGeometry.statusIconSize(18, 2.25, 1.5, true), 27);
        compare(BarGeometry.statusIconSize(12, 1.5, 2, false), 18);
        compare(BarGeometry.statusIconSize(10, 1, 1, true), 10);
    }

    function test_defaultBarHeight() {
        compare(BarGeometry.barScale(1, true, 1), 1);
        compare(BarGeometry.barHeight(1), 44);
    }

    function test_fontScalingMatchesReferenceContract() {
        compare(BarGeometry.barScale(1, true, 1.5), 1.5);
        compare(BarGeometry.barHeight(1.5), 66);
        compare(BarGeometry.barScale(1, false, 2), 1);
    }

    function test_supportedScaleMatrix_data() {
        return [
            {
                "tag": "1x",
                "scale": 1,
                "height": 44
            },
            {
                "tag": "1.25x",
                "scale": 1.25,
                "height": 55
            },
            {
                "tag": "1.5x",
                "scale": 1.5,
                "height": 66
            },
            {
                "tag": "2x",
                "scale": 2,
                "height": 88
            }
        ];
    }

    function test_supportedScaleMatrix(data) {
        compare(BarGeometry.barHeight(data.scale), data.height);
        verify(32 * data.scale >= 32);
        verify(36 * data.scale <= data.height);
    }

    function test_spacingAndFontScaleCompose() {
        compare(BarGeometry.barScale(1.25, true, 1.2), 1.5);
        compare(BarGeometry.barHeight(1.5), 66);
    }

    function test_invalidValuesUseSafeDefaults() {
        compare(BarGeometry.barScale(0, true, -1), 1);
        compare(BarGeometry.barHeight(NaN), 44);
    }

    function test_statusAreaCompactsAtNarrowLogicalWidths() {
        verify(BarGeometry.statusCompact(899, 1));
        verify(!BarGeometry.statusCompact(900, 1));
        verify(BarGeometry.statusCompact(1600, 2));
        verify(!BarGeometry.statusCompact(1920, 2));
        verify(!BarGeometry.statusCompact(0, 1));
    }

    function test_reducedMotionPreservesStateWithZeroDuration() {
        compare(BarGeometry.motionDuration(600, false), 600);
        compare(BarGeometry.motionDuration(600, true), 0);
        compare(BarGeometry.motionDuration(-1, false), 0);
    }

    function test_taskOverflowUsesHalfPixelTolerance() {
        verify(!BarGeometry.taskOverflowing(500, 500));
        verify(!BarGeometry.taskOverflowing(500.5, 500));
        verify(BarGeometry.taskOverflowing(500.6, 500));
        verify(!BarGeometry.taskOverflowing(-1, 0));
    }

    function test_taskScrollClampsAtBothEdges() {
        compare(BarGeometry.taskMaximumScroll(900, 500), 400);
        compare(BarGeometry.taskMaximumScroll(400, 500), 0);
        compare(BarGeometry.taskScrollOffset(100, 180, 900, 500), 280);
        compare(BarGeometry.taskScrollOffset(100, -180, 900, 500), 0);
        compare(BarGeometry.taskScrollOffset(350, 180, 900, 500), 400);
        compare(BarGeometry.taskScrollOffset(NaN, NaN, 900, 500), 0);
    }

    function test_taskWidthsKeepShortTitlesAndShareCompression() {
        const widths = [52, 110, 224, 224];
        compare(BarGeometry.taskWidthCap(widths, 700, 4, 105), 224);
        compare(BarGeometry.taskWidthCap(widths, 500, 4, 105), 163);
        compare(BarGeometry.taskWidthCap(widths, 400, 4, 105), 113);
        compare(BarGeometry.taskWidthCap(widths, 379, 4, 105), 105);
        compare(BarGeometry.taskWidthCap(widths, 350, 4, 105), 105);
        compare(widths, [52, 110, 224, 224]);
    }

    function test_taskWidthsHandleEmptySingleAndShortOnlyLanes() {
        compare(BarGeometry.taskWidthCap([], 500, 4, 105), 0);
        compare(BarGeometry.taskWidthCap([52], 60, 4, 105), 52);
        compare(BarGeometry.taskWidthCap([224], 180, 4, 105), 180);
        compare(BarGeometry.taskWidthCap([224], 0, 4, 105), 105);
        const widths = [52, 80];
        const cap = BarGeometry.taskWidthCap(widths, 100, 4, 105);
        compare(widths.map(width => Math.min(width, cap)), widths);
    }

    function test_taskWidthsRespectScaleAndInputOrder() {
        for (const scale of [1, 1.25, 1.5, 2]) {
            const widths = [224, 52, 224, 110].map(width => width * scale);
            compare(BarGeometry.taskWidthCap(widths, 500 * scale, 4 * scale, 105 * scale), 163 * scale);
        }
    }

    function test_revealTasksWithoutUnnecessaryScrolling() {
        compare(BarGeometry.taskRevealOffset(0, 20, 105, 900, 500, 24), 0);
        compare(BarGeometry.taskRevealOffset(100, 150, 105, 900, 500, 24), 100);
        compare(BarGeometry.taskRevealOffset(0, 795, 105, 900, 500, 24), 400);
        compare(BarGeometry.taskRevealOffset(400, 795, 105, 900, 500, 24), 400);
        compare(BarGeometry.taskRevealOffset(400, 0, 105, 900, 500, 24), 0);
        compare(BarGeometry.taskRevealOffset(0, 500, 105, 1000, 500, 24), 129);
        compare(BarGeometry.taskRevealOffset(400, 300, 105, 1000, 500, 24), 276);
    }

    function test_revealHandlesNarrowViewportsAndScaling() {
        compare(BarGeometry.taskRevealOffset(0, 109, 224, 500, 100, 24), 109);
        compare(BarGeometry.taskRevealOffset(0, 0, 105, 105, 0, 24), 0);
        compare(BarGeometry.taskRevealOffset(50, 0, 105, 105, 500, 24), 0);
        for (const scale of [1, 1.25, 1.5, 2])
            compare(BarGeometry.taskRevealOffset(0, 500 * scale, 105 * scale, 1000 * scale, 500 * scale, 24 * scale), 129 * scale);
    }

    function test_pinDropBoundsRespectPaddingAndBottomEdge() {
        verify(BarGeometry.pinDropInside(0, 0, 100, 32, 6, 24));
        verify(BarGeometry.pinDropInside(-24, -24, 100, 32, 6, 24));
        verify(BarGeometry.pinDropInside(124, 62, 100, 32, 6, 24));
        verify(!BarGeometry.pinDropInside(-25, 16, 100, 32, 6, 24));
        verify(!BarGeometry.pinDropInside(125, 16, 100, 32, 6, 24));
        verify(!BarGeometry.pinDropInside(50, -25, 100, 32, 6, 24));
        verify(!BarGeometry.pinDropInside(50, 63, 100, 32, 6, 24));
        verify(!BarGeometry.pinDropInside(10, 10, 0, 32, 6, 24));
        verify(!BarGeometry.pinDropInside(NaN, 10, 100, 32, 6, 24));
    }

    function test_pinDropIndexSplitsUniformSlotsSymmetrically() {
        // 3 pins: 32px wide, 2px gap -> centers at 16, 50, 84; boundaries at 33 and 67.
        compare(BarGeometry.pinDropIndex(-10, 32, 2, 3), 0);
        compare(BarGeometry.pinDropIndex(16, 32, 2, 3), 0);
        compare(BarGeometry.pinDropIndex(32.9, 32, 2, 3), 0);
        compare(BarGeometry.pinDropIndex(33, 32, 2, 3), 1);
        compare(BarGeometry.pinDropIndex(50, 32, 2, 3), 1);
        compare(BarGeometry.pinDropIndex(66.9, 32, 2, 3), 1);
        compare(BarGeometry.pinDropIndex(67, 32, 2, 3), 2);
        compare(BarGeometry.pinDropIndex(150, 32, 2, 3), 2);
        compare(BarGeometry.pinDropIndex(16, 32, 2, 1), -1);
        compare(BarGeometry.pinDropIndex(16, 32, 2, 0), -1);
        compare(BarGeometry.pinDropIndex(NaN, 32, 2, 3), -1);
    }

    function test_pinShiftOffsetMovesOnlyInterveningSiblings() {
        // Dragging index 0 to index 2 shifts 1 and 2 left; 0 and 3 stay put.
        compare(BarGeometry.pinShiftOffset(0, 0, 2, 34), 0);
        compare(BarGeometry.pinShiftOffset(1, 0, 2, 34), -34);
        compare(BarGeometry.pinShiftOffset(2, 0, 2, 34), -34);
        compare(BarGeometry.pinShiftOffset(3, 0, 2, 34), 0);

        // Dragging index 3 to index 1 shifts 1 and 2 right; 0 and 3 stay put.
        compare(BarGeometry.pinShiftOffset(0, 3, 1, 34), 0);
        compare(BarGeometry.pinShiftOffset(1, 3, 1, 34), 34);
        compare(BarGeometry.pinShiftOffset(2, 3, 1, 34), 34);
        compare(BarGeometry.pinShiftOffset(3, 3, 1, 34), 0);

        // Same slot or cancelled target shifts nothing.
        compare(BarGeometry.pinShiftOffset(1, 1, 1, 34), 0);
        compare(BarGeometry.pinShiftOffset(1, 0, -1, 34), 0);
    }

    function test_pinDraggedOffsetClampsInsideRowBounds() {
        // 3 pins: 0..32, 34..66, 68..100 (rowWidth 100).
        compare(BarGeometry.pinDraggedOffset(16, 16, 0, 32, 100), 0);
        compare(BarGeometry.pinDraggedOffset(50, 16, 0, 32, 100), 34);
        compare(BarGeometry.pinDraggedOffset(200, 16, 0, 32, 100), 68);
        compare(BarGeometry.pinDraggedOffset(-50, 16, 68, 32, 100), -68);
        compare(BarGeometry.pinDraggedOffset(NaN, 16, 0, 32, 100), 0);
    }

    name: "BarGeometry"
}
