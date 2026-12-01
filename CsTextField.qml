// SPDX-License-Identifier: GPL-3.0-or-later
//
// MD3 filled text field: tonal surface, bottom line, floating label.

import QtQuick
import Caelestia.Config
import "extern/caelestia-palette" as CaelestiaPalette

Rectangle {
    id: root

    readonly property var palette: CaelestiaPalette.Palette
    readonly property bool floating: input.activeFocus || input.text !== ""

    property alias text: input.text
    property string placeholder: ""
    property bool password: false
    signal accepted()

    implicitHeight: Math.ceil(input.implicitHeight + Tokens.padding.large * 2)
    implicitWidth: Tokens.font.body.medium.pointSize * 24
    radius: Tokens.rounding.small
    color: root.palette.layer(root.palette.colours.surfaceContainerHighest, 1)
    clip: true

    MouseArea {
        anchors.fill: parent
        onClicked: input.forceActiveFocus()
    }

    TextInput {
        id: input

        anchors.fill: parent
        anchors.leftMargin: Tokens.padding.large
        anchors.rightMargin: Tokens.padding.large
        anchors.topMargin: Tokens.padding.small
        verticalAlignment: TextInput.AlignVCenter
        color: root.palette.colours.onSurface
        selectionColor: root.palette.colours.primary
        selectedTextColor: root.palette.colours.onPrimary
        font: Tokens.font.body.medium
        echoMode: root.password ? TextInput.Password : TextInput.Normal
        clip: true
        onAccepted: root.accepted()
    }

    Text {
        id: label

        anchors.left: parent.left
        anchors.leftMargin: Tokens.padding.large
        anchors.verticalCenter: parent.verticalCenter
        anchors.verticalCenterOffset: root.floating ? Tokens.padding.small - (parent.height - implicitHeight) / 2 : 0
        text: root.placeholder
        color: input.activeFocus ? root.palette.colours.primary : root.palette.colours.onSurfaceVariant
        font: root.floating ? Tokens.font.label.small : Tokens.font.body.medium

        Behavior on anchors.verticalCenterOffset {
            NumberAnimation {
                duration: Tokens.anim.durations.expressiveFastEffects
                easing: Tokens.anim.standard
            }
        }

        Behavior on color {
            ColorAnimation {
                duration: Tokens.anim.durations.normal
            }
        }
    }

    Rectangle {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: input.activeFocus ? 2 : 1
        color: input.activeFocus ? root.palette.colours.primary : root.palette.colours.onSurfaceVariant

        Behavior on height {
            NumberAnimation {
                duration: Tokens.anim.durations.normal
                easing: Tokens.anim.standard
            }
        }

        Behavior on color {
            ColorAnimation {
                duration: Tokens.anim.durations.normal
            }
        }
    }
}
