// SPDX-License-Identifier: GPL-2.0-or-later
// Stand-in for Kirigami.ImageColors, for the preview only. Like the real one
// it grabs its source item at 128 x 128; the grab is saved to
// ImageColorsTest.grabPath so the preview can check it, and the palette is
// ImageColorsTest.highlight.
import QtQuick
QtObject {
    id: colors
    property var source
    property var palette: []
    property color highlight: "#3daee9"
    property color dominant: "#3daee9"
    function update() {
        const ok = source.grabToImage(result => {
            if (ImageColorsTest.grabPath.length > 0) {
                result.saveToFile(ImageColorsTest.grabPath);
            }
            ImageColorsTest.grabs += 1;
            colors.highlight = ImageColorsTest.highlight;
            colors.dominant = ImageColorsTest.highlight;
            colors.palette = [ImageColorsTest.highlight];
        }, Qt.size(128, 128));
        if (!ok) {
            console.warn("ImageColors stand-in: grabToImage refused");
        }
    }
}
