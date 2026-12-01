// SPDX-License-Identifier: GPL-3.0-or-later
//
// MD3 search bar: pill surface, leading search glyph, clear action.

import QtQuick
import Caelestia.Config
import "extern/caelestia-palette" as CaelestiaPalette

Rectangle {
    id: root

    readonly property var palette: CaelestiaPalette.Palette

    property alias text: input.text
    property string placeholder: ""
    signal accepted()

    implicitHeight: Math.ceil(input.implicitHeight + Tokens.padding.large * 2)
    implicitWidth: Tokens.font.body.medium.pointSize * 20
    radius: Tokens.rounding.full
    color: root.palette.layer(root.palette.colours.surfaceContainer, 1)

    MouseArea {
        anchors.fill: parent
        onClicked: input.forceActiveFocus()
    }

    CsIcon {
        id: leading

        anchors.left: parent.left
        anchors.leftMargin: Tokens.padding.large
        anchors.verticalCenter: parent.verticalCenter
        text: "search"
        color: root.palette.colours.onSurfaceVariant
    }

    TextInput {
        id: input

        anchors.fill: parent
        anchors.leftMargin: Tokens.padding.large * 2 + leading.implicitWidth
        anchors.rightMargin: root.text !== "" ? clearButton.width + Tokens.padding.small : Tokens.padding.large
        verticalAlignment: TextInput.AlignVCenter
        color: root.palette.colours.onSurface
        selectionColor: root.palette.colours.primary
        selectedTextColor: root.palette.colours.onPrimary
        font: Tokens.font.body.medium
        clip: true
        onAccepted: root.accepted()

        Text {
            anchors.verticalCenter: parent.verticalCenter
            visible: input.text === ""
            text: root.placeholder
            color: root.palette.colours.onSurfaceVariant
            font: input.font
        }
    }

    CsButton {
        id: clearButton

        anchors.right: parent.right
        anchors.rightMargin: Tokens.padding.small
        anchors.verticalCenter: parent.verticalCenter
        visible: root.text !== ""
        icon: "close"
        radiusMorph: false
        onClicked: input.text = ""
    }
}
