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

    property string text: ""
    property string icon: ""
    property bool primary: false
    property bool danger: false
    property bool tonal: false
    property bool radiusMorph: true
    signal clicked()

    readonly property bool iconOnly: root.text === "" && root.icon !== ""

    // Even height and square footprint for icon-only, like Caelestia's IconButton.
    implicitHeight: {
        const h = row.implicitHeight + Tokens.padding.small * 2;
        return h % 2 !== 0 ? h + 1 : h;
    }
    implicitWidth: root.iconOnly ? root.implicitHeight : row.implicitWidth + Tokens.padding.medium * 2
    // MD3 Expressive shape morph: the pill pulls in while held.
    radius: root.radiusMorph && stateLayer.pressed ? Tokens.rounding.small : Tokens.rounding.full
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
    opacity: root.enabled ? 1 : 0.4

    Behavior on radius {
        NumberAnimation {
            duration: Tokens.anim.durations.expressiveFastEffects
            easing: Tokens.anim.standard
        }
    }

    Behavior on opacity {
        NumberAnimation {
            duration: Tokens.anim.durations.small
            easing: Tokens.anim.standard
        }
    }

    CsStateLayer {
        id: stateLayer

        anchors.fill: parent
        enabled: root.enabled
        color: root.primary ? root.palette.colours.onPrimary : root.danger ? root.palette.colours.onError : root.tonal ? root.palette.colours.onSecondaryContainer : root.palette.colours.onSurface
        shapeMorph: root.radiusMorph
        onClicked: root.clicked()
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
}
