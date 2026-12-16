// SPDX-License-Identifier: GPL-2.0-or-later
// Stand-in for Kirigami.ImageColors, for the preview only. Like the real one
// it grabs its source item at 128 x 128 and works out the colors from the
// grabbed pixels (ImageColorsTest.analyze, done in preview.py), so a grab of
// an empty or placeholder item gives no palette or the placeholder's color,
// as it would in Plasma. The grab is also saved to ImageColorsTest.grabPath.
import QtQuick
QtObject {
    id: colors
    property var source
    property var palette: []
    property color highlight: "transparent"
    property color dominant: "transparent"
    function update() {
        const ok = source.grabToImage(result => {
            if (ImageColorsTest.grabPath.length > 0) {
                result.saveToFile(ImageColorsTest.grabPath);
            }
            ImageColorsTest.grabs += 1;
            const found = ImageColorsTest.analyze(result.image);
            colors.highlight = found.highlight ?? "transparent";
            colors.dominant = found.dominant ?? "transparent";
            colors.palette = found.palette ?? [];
        }, Qt.size(128, 128));
        if (!ok) {
            console.warn("ImageColors stand-in: grabToImage refused");
        }
    }
}
