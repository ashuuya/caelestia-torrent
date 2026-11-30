// SPDX-License-Identifier: GPL-3.0-or-later
//
// One row of the torrent list.

import QtQuick
import Quickshell
import Caelestia.Config
import "extern/caelestia-palette" as CaelestiaPalette
import "js/Format.js" as Format

Rectangle {
    id: root

    readonly property var palette: CaelestiaPalette.Palette
    readonly property bool paused: String(state).startsWith("paused") || String(state).startsWith("stopped")
    readonly property bool complete: progress >= 1

    required property string hash
    required property string name
    required property real size
    required property real progress
    required property string state
    required property real dlspeed
    required property real upspeed
    required property real eta
    required property int num_seeds
    required property int num_leechs
    property bool selected: false

    signal activated()
    signal toggleClicked()
    signal deleteClicked()

    height: content.implicitHeight + Tokens.padding.medium * 2
    radius: Tokens.rounding.large
    color: root.selected ? root.palette.layer(root.palette.colours.secondaryContainer, 1) : hover.hovered ? root.palette.layer(root.palette.colours.surfaceContainerHigh, 1) : "transparent"

    Behavior on color {
        ColorAnimation {
            duration: Tokens.anim.durations.small
            easing: Tokens.anim.standard
        }
    }

    HoverHandler {
        id: hover
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: root.activated()
    }

    Row {
        id: content

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        anchors.leftMargin: Tokens.padding.medium
        anchors.rightMargin: Tokens.padding.small
        spacing: Tokens.spacing.medium

        Column {
            width: parent.width - actions.width - Tokens.spacing.medium
            spacing: Tokens.spacing.extraSmall

            Text {
                width: parent.width
                text: root.name
                color: root.palette.colours.onSurface
                font: Tokens.font.body.medium
                elide: Text.ElideRight
            }

            Row {
                spacing: Tokens.spacing.small

                Text {
                    text: Format.stateLabel(root.state)
                    color: root.palette.colours.onSurfaceVariant
                    font: Tokens.font.label.small
                }

                Text {
                    text: `· ${Format.bytes(root.size)}`
                    color: root.palette.colours.onSurfaceVariant
                    font: Tokens.font.label.small
                }

                Text {
                    visible: root.progress > 0 && root.progress < 1
                    text: `· ${Format.percent(root.progress)}`
                    color: root.palette.colours.onSurfaceVariant
                    font: Tokens.font.label.small
                }

                Text {
                    text: `· ↓ ${Format.speed(root.dlspeed)}`
                    color: root.palette.colours.primary
                    font: Tokens.font.label.small
                }

                Text {
                    text: `· ↑ ${Format.speed(root.upspeed)}`
                    color: root.palette.colours.tertiary
                    font: Tokens.font.label.small
                }

                Text {
                    visible: !root.complete
                    text: `· ${Format.eta(root.eta)}`
                    color: root.palette.colours.onSurfaceVariant
                    font: Tokens.font.label.small
                }
            }
        }

        Row {
            id: actions

            anchors.verticalCenter: parent.verticalCenter
            spacing: Tokens.spacing.extraSmall
            opacity: hover.hovered || root.selected ? 1 : 0

            Behavior on opacity {
                NumberAnimation {
                    duration: Tokens.anim.durations.small
                    easing: Tokens.anim.standard
                }
            }

            CsButton {
                implicitWidth: implicitHeight
                icon: root.paused ? "play_arrow" : "pause"
                onClicked: root.toggleClicked()
            }

            CsButton {
                implicitWidth: implicitHeight
                icon: "delete"
                onClicked: root.deleteClicked()
            }
        }
    }

    Rectangle {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.leftMargin: Tokens.padding.medium
        anchors.rightMargin: Tokens.padding.small
        anchors.bottomMargin: Tokens.padding.extraSmall / 2
        height: Tokens.padding.extraSmall / 2
        radius: Tokens.rounding.full
        color: root.palette.layer(root.palette.colours.surfaceContainerHighest, 1)

        Rectangle {
            width: parent.width * Math.max(0, Math.min(1, root.progress))
            height: parent.height
            radius: parent.radius
            color: root.complete ? root.palette.colours.tertiary : root.palette.colours.primary

            Behavior on width {
                NumberAnimation {
                    duration: Tokens.anim.durations.normal
                    easing: Tokens.anim.standard
                }
            }
        }
    }
}
