// SPDX-License-Identifier: GPL-3.0-or-later
//
// Wheel scrolling past a list edge stretches the content like a drag and
// springs it back once the wheel stops.

import QtQuick
import Caelestia.Config

WheelHandler {
    id: root

    property var flick: parent
    property real maxStretch: 56
    property real pull: 0
    property int direction: 0

    function topBound(): real {
        return -root.flick.topMargin;
    }

    function bottomBound(): real {
        return Math.max(root.topBound(), root.flick.contentHeight - root.flick.height + root.flick.bottomMargin);
    }

    // Only events that would move past an edge are consumed; the rest reach
    // the Flickable's own wheel handling untouched.
    blocking: false
    target: null

    onWheel: event => {
        if (!root.flick || !root.flick.interactive)
            return;
        const delta = event.angleDelta.y;
        if (delta === 0)
            return;
        const top = root.topBound();
        const bottom = root.bottomBound();
        const dir = delta > 0 ? -1 : 1;
        const atEdge = dir < 0 ? root.flick.contentY <= top + 0.5 : root.flick.contentY >= bottom - 0.5;
        if (!atEdge && root.direction !== dir) {
            event.accepted = false;
            return;
        }
        event.accepted = true;
        if (root.direction !== dir) {
            root.direction = dir;
            root.pull = 0;
        }
        pullAnim.stop();
        const notches = Math.max(0.25, Math.abs(delta) / 120);
        root.pull = Math.min(root.maxStretch, root.pull + notches * 26 * (1 - root.pull / (root.maxStretch * 1.5)));
        pullAnim.from = root.flick.contentY;
        pullAnim.to = dir < 0 ? top - root.pull : bottom + root.pull;
        pullAnim.start();
        releaseTimer.restart();
    }

    function release(): void {
        if (root.direction === 0)
            return;
        root.direction = 0;
        root.pull = 0;
        if (root.flick.moving)
            return;
        root.flick.returnToBounds();
    }

    property NumberAnimation pullAnim: NumberAnimation {
        target: root.flick
        property: "contentY"
        duration: Tokens.anim.durations.expressiveFastSpatial
        easing: Tokens.anim.expressiveFastSpatial
    }

    property Timer releaseTimer: Timer {
        interval: 140
        onTriggered: root.release()
    }
}
