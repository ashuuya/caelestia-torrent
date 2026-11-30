// SPDX-License-Identifier: GPL-3.0-or-later
//
// Frameless text input with MD3 surface colours.

import QtQuick
import Caelestia.Config
import "extern/caelestia-palette" as CaelestiaPalette

Rectangle {
    id: root

    readonly property var palette: CaelestiaPalette.Palette

    property alias text: input.text
    property string placeholder: ""
    property bool password: false
    signal accepted()

    implicitHeight: input.implicitHeight + Tokens.padding.small * 2
    implicitWidth: Tokens.font.body.medium.pointSize * 24
    radius: Tokens.rounding.medium
    color: root.palette.layer(root.palette.colours.surfaceContainerHigh, 1)
    border.width: input.activeFocus ? 2 : 1
    border.color: input.activeFocus ? root.palette.colours.primary : root.palette.layer(root.palette.colours.outlineVariant, 1)

    TextInput {
        id: input

        anchors.fill: parent
        anchors.leftMargin: Tokens.padding.medium
        anchors.rightMargin: Tokens.padding.medium
        verticalAlignment: TextInput.AlignVCenter
        color: root.palette.colours.onSurface
        selectionColor: root.palette.colours.primary
        selectedTextColor: root.palette.colours.onPrimary
        font: Tokens.font.body.medium
        echoMode: root.password ? TextInput.Password : TextInput.Normal
        clip: true
        onAccepted: root.accepted()

        Text {
            anchors.verticalCenter: parent.verticalCenter
            visible: input.text === "" && !input.activeFocus
            text: root.placeholder
            color: root.palette.colours.onSurfaceVariant
            font: input.font
        }
    }
}
