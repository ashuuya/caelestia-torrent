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
    property bool first: false
    property bool last: false
    // index is a context property of the delegate, invisible inside this file
    property int rowIndex: 0

    // Segmented list: a selected row and the group's outer edges round deep,
    // every inner corner between neighbours stays minimal.
    readonly property real cornerDeep: Tokens.rounding.extraLarge
    // Inner corners follow Caelestia's ConnectedRect (extraLarge / extraSmall).
    readonly property real cornerTight: Tokens.rounding.extraSmall

    signal activated(bool shift)
    signal toggleClicked()
    signal deleteClicked()

    height: content.implicitHeight + Tokens.padding.large * 2
    topLeftRadius: root.first || root.selected ? root.cornerDeep : root.cornerTight
    topRightRadius: root.first || root.selected ? root.cornerDeep : root.cornerTight
    bottomLeftRadius: root.last || root.selected ? root.cornerDeep : root.cornerTight
    bottomRightRadius: root.last || root.selected ? root.cornerDeep : root.cornerTight
    color: root.selected ? root.palette.layer(root.palette.colours.secondaryContainer, 1) : hover.hovered ? root.palette.layer(root.palette.colours.surfaceContainerHighest, 1) : root.palette.layer(root.palette.colours.surfaceContainerHigh, 1)

    Behavior on topLeftRadius {
        NumberAnimation {
            duration: Tokens.anim.durations.expressiveFastSpatial
            easing: Tokens.anim.expressiveFastSpatial
        }
    }

    Behavior on topRightRadius {
        NumberAnimation {
            duration: Tokens.anim.durations.expressiveFastSpatial
            easing: Tokens.anim.expressiveFastSpatial
        }
    }

    Behavior on bottomLeftRadius {
        NumberAnimation {
            duration: Tokens.anim.durations.expressiveFastSpatial
            easing: Tokens.anim.expressiveFastSpatial
        }
    }

    Behavior on bottomRightRadius {
        NumberAnimation {
            duration: Tokens.anim.durations.expressiveFastSpatial
            easing: Tokens.anim.expressiveFastSpatial
        }
    }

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
        onClicked: mouse => root.activated((mouse.modifiers & Qt.ShiftModifier) !== 0)
    }

    Row {
        id: content

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        anchors.leftMargin: Tokens.padding.extraLarge
        anchors.rightMargin: Tokens.padding.extraLarge
        spacing: Tokens.spacing.medium

        Column {
            width: parent.width - actions.width - Tokens.spacing.medium
            spacing: Tokens.spacing.extraSmall

            Text {
                width: parent.width
                text: Format.stateLabel(root.state)
                color: root.palette.colours.onSurfaceVariant
                font: Tokens.font.label.small
                elide: Text.ElideRight
            }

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
                    text: Format.bytes(root.size)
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

    CsProgressBar {
        id: bar

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        // Keep the indicator clear of the row's rounded corners.
        anchors.leftMargin: Tokens.padding.extraLarge
        anchors.rightMargin: Tokens.padding.extraLarge
        anchors.bottomMargin: Tokens.padding.medium
        value: root.progress
        // Wave only while bytes are actually moving; a finished or paused
        // transfer settles into the flat indicator.
        wavy: !root.paused && root.progress < 1 && root.dlspeed > 0
        downloading: root.dlspeed > 0
    }
}
