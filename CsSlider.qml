// SPDX-License-Identifier: GPL-3.0-or-later
//
// MD3 Expressive slider drawn like Caelestia's Audio page: a 24 dp bar with
// 8 dp outer corners and 2 dp corners at the handle, a 4 dp pill handle that
// grows on press, and a dot closing the unfilled end. The value grows
// exponentially between neighbouring stops; the stops carry no marks.
// Only the fill animates (from empty when replay() runs), so the bar's ends
// never move.
// Reference: caelestia-shell components/controls/StyledSlider.qml

import QtQuick
import Caelestia.Config

Item {
    id: root

    readonly property var palette: Colours
    readonly property bool ready: root.palette.ready
    readonly property real barHeight: Tokens.padding.medium * 2
    readonly property real barShape: Tokens.rounding.small
    // One small spacing step separates the handle from both bar segments.
    readonly property real gap: Tokens.spacing.extraSmall
    readonly property real handleWidth: Tokens.spacing.extraSmall
    // The handle stands 3x the bar and flattens as the bar thickens, as in the
    // reference: 1.65x rest and 2x pressed at 24 dp.
    readonly property real handleT: Math.max(0, Math.min(1, (root.barHeight - 12) / 16))
    readonly property real handleRest: root.barHeight * (3 - 1.8 * root.handleT)
    readonly property real handlePressed: root.barHeight * (3.5 - 2 * root.handleT)
    readonly property real travel: Math.max(1, root.width - root.handleWidth - root.gap * 2)
    readonly property real fraction: root.fractionOf(root.value)
    // The only animated value: the handle position and both bar segments
    // derive from it, so a value change moves the fill alone.
    property real shownFraction: root.fraction
    readonly property real handleX: root.gap + Math.max(0, Math.min(root.travel, root.shownFraction * root.travel))
    readonly property real activeEnd: Math.max(0, root.handleX - root.gap)
    readonly property real inactiveStart: root.handleX + root.handleWidth + root.gap
    // The unfilled tail thins and fades as it runs out, like the reference.
    readonly property real tailOpacity: Math.min(Math.max(0, root.width - root.inactiveStart), 12) / 12

    // Ascending stops; the first one may be 0 (no limit).
    property var stops: []
    property real value: 0

    signal moved(real value)

    implicitHeight: root.handleRest

    Behavior on shownFraction {
        id: fillBehavior

        NumberAnimation {
            duration: Tokens.anim.durations.expressiveDefaultSpatial
            easing: Tokens.anim.expressiveDefaultSpatial
        }
    }

    // Refill from empty like the Audio page in system settings. The binding is
    // dropped to jump to zero, then restored to animate up to the value.
    function replay() {
        fillBehavior.enabled = false;
        root.shownFraction = 0;
        fillBehavior.enabled = true;
        root.shownFraction = Qt.binding(() => root.fraction);
    }

    function valueAt(f) {
        const n = root.stops.length;
        if (n < 2)
            return 0;
        const pos = Math.max(0, Math.min(1, f)) * (n - 1);
        const i = Math.min(n - 2, Math.floor(pos));
        const t = pos - i;
        const a = root.stops[i];
        const b = root.stops[i + 1];
        return Math.round(a <= 0 ? b * t : a * Math.pow(b / a, t));
    }

    function fractionOf(v) {
        const n = root.stops.length;
        if (n < 2)
            return 0;
        let i = 0;
        while (i < n - 2 && v > root.stops[i + 1])
            i++;
        const a = root.stops[i];
        const b = root.stops[i + 1];
        const t = a <= 0 ? Math.max(0, v) / b : Math.log(Math.max(a, v) / a) / Math.log(b / a);
        return (i + Math.max(0, Math.min(1, t))) / (n - 1);
    }

    Rectangle {
        id: activeTrack

        anchors.verticalCenter: parent.verticalCenter
        width: root.activeEnd
        height: root.barHeight
        radius: root.barShape
        topRightRadius: Tokens.rounding.extraSmall / 2
        bottomRightRadius: Tokens.rounding.extraSmall / 2
        color: root.ready ? root.palette.colours.primary : "transparent"
    }

    Rectangle {
        id: inactiveTrack

        x: root.inactiveStart
        anchors.verticalCenter: parent.verticalCenter
        width: Math.max(0, root.width - root.inactiveStart)
        height: root.barHeight * Math.min(root.tailOpacity * 2, 1)
        opacity: root.tailOpacity
        radius: root.barShape
        topLeftRadius: Tokens.rounding.extraSmall / 2
        bottomLeftRadius: Tokens.rounding.extraSmall / 2
        color: root.ready ? root.palette.colours.secondaryContainer : "transparent"
    }

    Rectangle {
        id: tailDot

        x: root.width - root.gap * 2 * root.tailOpacity
        anchors.verticalCenter: parent.verticalCenter
        width: root.gap * root.tailOpacity
        height: width
        opacity: root.tailOpacity
        radius: Tokens.rounding.full
        color: root.ready ? root.palette.colours.primary : "transparent"
    }

    Rectangle {
        id: handle

        x: root.handleX
        anchors.verticalCenter: parent.verticalCenter
        width: root.handleWidth
        height: dragArea.pressed ? root.handlePressed : root.handleRest
        radius: Tokens.rounding.full
        color: root.ready ? root.palette.colours.primary : "transparent"

        Behavior on height {
            NumberAnimation {
                duration: Tokens.anim.durations.expressiveFastSpatial
                easing: Tokens.anim.expressiveFastSpatial
            }
        }
    }

    MouseArea {
        id: dragArea

        property real pressStartX
        property real pressStartPos
        property real dragMovement

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        height: root.handlePressed
        cursorShape: Qt.PointingHandCursor
        preventStealing: true

        function fractionAt(x) {
            return Math.max(0, Math.min(1, (x - root.gap - root.handleWidth / 2) / root.travel));
        }

        // Dragging moves the handle relative to the press point, a plain click
        // lands it under the pointer, both as on the Audio page.
        onPressed: (mouse) => {
            fillBehavior.enabled = false;
            pressStartX = mouse.x;
            pressStartPos = root.shownFraction;
            dragMovement = 0;
        }
        onPositionChanged: (mouse) => {
            if (!pressed)
                return;
            dragMovement = (mouse.x - pressStartX) / root.travel;
            root.moved(root.valueAt(pressStartPos + dragMovement));
        }
        onReleased: (mouse) => {
            root.moved(root.valueAt(dragMovement === 0 ? fractionAt(mouse.x) : pressStartPos + dragMovement));
            dragMovement = 0;
            fillBehavior.enabled = true;
        }
        // One scale step per notch, like the volume step on the Audio page.
        onWheel: (wheel) => {
            const step = root.stops.length > 1 ? 1 / (root.stops.length - 1) : 0;
            if (step === 0)
                return;
            root.moved(root.valueAt(root.fraction + (wheel.angleDelta.y > 0 ? step : -step)));
            wheel.accepted = true;
        }
    }
}
