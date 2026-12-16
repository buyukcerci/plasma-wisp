// SPDX-License-Identifier: GPL-2.0-or-later
// Runs the wisp's WispController against the real Plasma modules; driven by
// realkde.py. "ui" is a copy of package/contents/ui made by realkde.py.
//
// realkde.py never touches the QML objects themselves (PySide can't take
// types made in QML). Five times a second this copies what it checks into
// bridge, a property map from realkde.py; realkde.py takes its pictures of
// the window itself.
import QtQuick
import "ui"

Item {
    WispController {
        id: controller
        systemAccent: "#3daee9"
    }

    // A picture to test whether grabbing an item works here: Kirigami's
    // ImageColors reads the cover by grabbing it.
    Image {
        id: grabProbe
        parent: controller.window.contentItem
        z: 1000
        width: 10
        height: 10
        visible: bridge.grabProbe.length > 0
        source: bridge.grabProbe
        onStatusChanged: {
            if (status === Image.Ready) {
                grabToImage(result => {
                    result.saveToFile(`${bridge.pictureDir}/grab-probe.png`);
                    bridge.grabProbeDone = true;
                });
            }
        }
    }

    // The cover pictures shown in the capsule: whether each has its image,
    // and its rectangle in the window.
    function covers(item: Item, found: var): var {
        for (const child of item.children) {
            if (child.hasImage !== undefined && child.accentColor !== undefined && child.radius !== undefined
                    && shownInWindow(child)) {
                const p = child.mapToItem(null, 0, 0);
                found.push({ hasImage: child.hasImage, x: p.x, y: p.y, width: child.width, height: child.height,
                             source: String(child.source) });
            }
            covers(child, found);
        }
        return found;
    }

    function shownInWindow(item: Item): bool {
        for (let i = item; i; i = i.parent) {
            if (!i.visible || i.opacity < 0.5) {
                return false;
            }
        }
        return true;
    }

    Timer {
        interval: 200
        repeat: true
        running: true
        triggeredOnStart: true
        onTriggered: {
            const window = controller.window;
            const wisp = window.wisp;
            const watch = controller.fullScreenWatch;
            const media = controller.media;
            bridge.loaded = true;
            bridge.windowVisible = window.visible;
            bridge.windowWidth = window.width;
            bridge.screen = window.screen ? `${window.screen.virtualX},${window.screen.virtualY} ${window.screen.width}x${window.screen.height}` : "";
            bridge.zone = `${window.zone.x},${window.zone.y} ${window.zone.width}x${window.zone.height}`;
            bridge.tucked = controller.tucked;
            bridge.inputWidth = window.inputRect.width;
            bridge.wispHeight = wisp.height;
            bridge.mediaActive = wisp.mediaActive;
            bridge.title = media.title;
            bridge.artUrl = String(media.artUrl);
            bridge.playerName = media.playerName;
            bridge.accent = String(wisp.accentColor);
            bridge.windowRects = JSON.stringify(watch.windowRects);
            bridge.showingDesktop = watch.showingDesktop;
            bridge.covers = JSON.stringify(covers(window.contentItem, []));
        }
    }
}
