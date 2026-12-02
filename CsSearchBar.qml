// SPDX-License-Identifier: GPL-3.0-or-later
//
// MD3 expressive search bar: collapsed until focused, then morphs open to the
// full width. The search glyph sits on the trailing edge, clear in front of it.

import QtQuick
import Caelestia.Config
import "extern/caelestia-palette" as CaelestiaPalette

Rectangle {
    id: root

    readonly property var palette: CaelestiaPalette.Palette
    readonly property bool expanded: input.activeFocus

    property alias text: input.text
    property string placeholder: ""
    property real maxWidth: Tokens.font.body.medium.pointSize * 20
    // Space kept free on the trailing side when collapsed.
    property real collapsedGutter: 0

    signal accepted()

    implicitHeight: Math.ceil(input.implicitHeight + Tokens.padding.large * 2)
    implicitWidth: root.expanded ? root.maxWidth : Math.max(root.implicitHeight * 2, root.maxWidth - root.collapsedGutter)
    radius: Tokens.rounding.full
    color: root.palette.layer(root.palette.colours.surfaceContainer, 1)

    Behavior on implicitWidth {
        NumberAnimation {
            duration: Tokens.anim.durations.expressiveFastEffects
            easing: Tokens.anim.expressiveFastEffects
        }
    }

    MouseArea {
        anchors.fill: parent
        onClicked: input.forceActiveFocus()
    }

    CsIcon {
        id: trailing

        anchors.right: parent.right
        anchors.rightMargin: Tokens.padding.large
        anchors.verticalCenter: parent.verticalCenter
        text: "search"
        color: root.palette.colours.onSurfaceVariant
    }

    CsButton {
        id: clearButton

        anchors.right: trailing.left
        anchors.rightMargin: Tokens.padding.extraSmall
        anchors.verticalCenter: parent.verticalCenter
        visible: root.text !== ""
        icon: "close"
        radiusMorph: false
        onClicked: input.text = ""
    }

    TextInput {
        id: input

        anchors.fill: parent
        anchors.leftMargin: Tokens.padding.large
        anchors.rightMargin: Tokens.padding.large * 2 + trailing.implicitWidth + (clearButton.visible ? clearButton.width : 0)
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
}
