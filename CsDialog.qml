// SPDX-License-Identifier: GPL-3.0-or-later
//
// Modal card used by the add and settings dialogs.

import QtQuick
import Caelestia.Config

Item {
    id: root

    readonly property var palette: Colours

    default property alias content: body.data
    property string title: ""
    property bool open: false
    // Dialogs that carry a connected list sit on the page surface; alerts keep
    // the raised surface.
    property color cardColor: root.palette.ready ? root.palette.layer(root.palette.colours.surfaceContainerHigh, 0) : "transparent"
    // MD3 basic dialog: up to 560 dp wide.
    property real cardWidth: Math.min(Tokens.font.body.medium.pointSize * 40, root.width - Tokens.padding.extraLarge * 4)
    property real cardHeight: column.implicitHeight + Tokens.padding.extraLarge * 2
    // Let the content take the card's height instead of sizing the card.
    property bool fillBody: false
    signal closed()

    visible: open
    anchors.fill: parent
    z: 100

    // Every dialog closes through this signal; keep `open` in sync so the
    // backdrop click and the close button actually dismiss the modal.
    onClosed: root.open = false

    Rectangle {
        anchors.fill: parent
        color: Qt.alpha(root.palette.light ? root.palette.colours.onSurface : root.palette.colours.surfaceContainerLowest, 0.45)

        MouseArea {
            anchors.fill: parent
            onClicked: root.closed()
        }
    }

    Rectangle {
        id: card

        anchors.centerIn: parent
        width: root.cardWidth
        height: root.cardHeight
        radius: Tokens.rounding.extraLarge
        color: root.cardColor

        MouseArea {
            anchors.fill: parent
        }

        Column {
            id: column

            anchors.fill: parent
            anchors.margins: Tokens.padding.extraLarge
            spacing: Tokens.spacing.medium

            Row {
                id: headerRow

                width: parent.width
                spacing: Tokens.spacing.small

                Text {
                    width: parent.width - closeButton.width - Tokens.spacing.small
                    text: root.title
                    color: root.palette.colours.onSurface
                    font: Tokens.font.title.medium
                    elide: Text.ElideRight
                }

                CsButton {
                    id: closeButton
                    flat: true
                    icon: "close"
                    iconFill: 0
                    implicitWidth: implicitHeight
                    onClicked: root.closed()
                }
            }

            Column {
                id: body

                width: parent.width
                height: root.fillBody ? Math.max(0, column.height - headerRow.height - column.spacing) : implicitHeight
                spacing: Tokens.spacing.medium
            }
        }
    }
}
