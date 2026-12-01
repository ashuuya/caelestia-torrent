// SPDX-License-Identifier: GPL-3.0-or-later
//
// Small MD3-styled button: text, icon or both.

import QtQuick
import Caelestia.Config
import "extern/caelestia-palette" as CaelestiaPalette

Rectangle {
    id: root

    readonly property var palette: CaelestiaPalette.Palette
    readonly property bool ready: root.palette.ready
    readonly property bool active: hover.hovered && root.enabled

    property string text: ""
    property string icon: ""
    property bool primary: false
    property bool danger: false
    property bool tonal: false
    signal clicked()

    readonly property bool iconOnly: root.text === "" && root.icon !== ""

    // Even height and square footprint for icon-only, like Caelestia's IconButton.
    implicitHeight: {
        const h = row.implicitHeight + Tokens.padding.small * 2;
        return h % 2 !== 0 ? h + 1 : h;
    }
    implicitWidth: root.iconOnly ? root.implicitHeight : row.implicitWidth + Tokens.padding.medium * 2
    radius: Tokens.rounding.full
    color: {
        if (!root.ready)
            return "transparent";
        if (root.primary)
            return root.palette.colours.primary;
        if (root.danger)
            return root.palette.colours.error;
        if (root.tonal)
            return root.palette.layer(root.palette.colours.secondaryContainer, 1);
        return root.palette.layer(root.palette.colours.surfaceContainerHigh, 1);
    }
    opacity: root.enabled ? (root.active ? 0.82 : 1) : 0.4

    Behavior on opacity {
        NumberAnimation {
            duration: Tokens.anim.durations.small
            easing: Tokens.anim.standard
        }
    }

    Row {
        id: row

        anchors.centerIn: parent
        spacing: Tokens.spacing.small

        CsIcon {
            visible: root.icon !== ""
            text: root.icon
            color: root.primary ? root.palette.colours.onPrimary : root.danger ? root.palette.colours.onError : root.tonal ? root.palette.colours.onSecondaryContainer : root.palette.colours.onSurface
        }

        Text {
            visible: root.text !== ""
            text: root.text
            font: Tokens.font.label.medium
            color: root.primary ? root.palette.colours.onPrimary : root.danger ? root.palette.colours.onError : root.tonal ? root.palette.colours.onSecondaryContainer : root.palette.colours.onSurface
        }
    }

    HoverHandler {
        id: hover
        enabled: root.enabled
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        enabled: root.enabled
        onClicked: root.clicked()
    }
}
