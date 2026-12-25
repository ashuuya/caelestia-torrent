// SPDX-License-Identifier: GPL-3.0-or-later
//
// One row of the torrent list.

import QtQuick
import Quickshell
import Caelestia.Config
import "js/Format.js" as Format
import "i18n"

Rectangle {
    id: root

    readonly property var palette: Colours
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
    property string units: "binary"
    property bool selected: false
    property bool first: false
    property bool last: false
    // index is a context property of the delegate, invisible inside this file
    property int rowIndex: 0
    readonly property bool held: rowMouse.pressed

    // Segmented list: a selected row and the group's outer edges round deep,
    // every inner corner between neighbours stays minimal.
    readonly property real cornerDeep: Tokens.rounding.extraLarge
    // Inner corners follow Caelestia's ConnectedRect (extraLarge / extraSmall).
    readonly property real cornerTight: Tokens.rounding.extraSmall

    signal activated(bool shift)
    signal toggleClicked()
    signal deleteClicked()

    // Same vertical rhythm as a Caelestia ConnectedRect row: 16 dp above
    // and below the content; the indicator sits in the lower padding.
    height: content.implicitHeight + Tokens.padding.large * 2
    topLeftRadius: root.first || root.selected || root.held ? root.cornerDeep : root.cornerTight
    topRightRadius: root.first || root.selected || root.held ? root.cornerDeep : root.cornerTight
    bottomLeftRadius: root.last || root.selected || root.held ? root.cornerDeep : root.cornerTight
    bottomRightRadius: root.last || root.selected || root.held ? root.cornerDeep : root.cornerTight
    color: root.selected ? root.palette.layer(root.palette.colours.secondaryContainer, 0) : hover.hovered || root.held ? root.palette.layer(root.palette.colours.surfaceContainerHighest, 0) : root.palette.layer(root.palette.colours.surfaceContainerHigh, 0)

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

    // Widest speed string; both speed slots keep this width and centre the
    // value, so the line does not shift as speeds change.
    Text {
        id: speedMetrics

        visible: false
        font: Tokens.font.label.small
        text: "↓ 0000 " + I18n.t(root.units === "decimal" ? "units.mb" : "units.mib") + I18n.t("units.perSecond")
    }

    readonly property real speedBoxWidth: Math.ceil(speedMetrics.implicitWidth)

    Text {
        id: percentMetrics

        visible: false
        font: Tokens.font.label.small
        text: "1000%"
    }

    readonly property real percentBoxWidth: Math.ceil(percentMetrics.implicitWidth)

    MouseArea {
        id: rowMouse

        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: mouse => root.activated((mouse.modifiers & Qt.ShiftModifier) !== 0)
    }

    Row {
        id: content

        anchors.left: parent.left
        anchors.right: parent.right
        // The title sits on the row's centre line; the meta line above it
        // is what pushes the block up.
        anchors.verticalCenter: parent.verticalCenter
        anchors.verticalCenterOffset: -metaRow.height / 2
        anchors.leftMargin: Tokens.padding.extraLarge
        anchors.rightMargin: Tokens.padding.extraLarge
        spacing: Tokens.spacing.medium

        Column {
            width: parent.width - actions.width - Tokens.spacing.medium
            spacing: 0

            // Status, size, speeds and ETA share one baseline; speed values
            // sit in fixed slots so the line never shifts.
            Row {
                id: metaRow

                width: parent.width
                height: Math.ceil(speedMetrics.implicitHeight)

                Text {
                    height: metaRow.height
                    verticalAlignment: Text.AlignVCenter
                    text: `${I18n.t(Format.stateKey(root.state))} · ${Format.bytes(root.size, root.units, I18n.t)}`
                    color: root.palette.colours.onSurfaceVariant
                    font: Tokens.font.label.small
                }

                Text {
                    height: metaRow.height
                    verticalAlignment: Text.AlignVCenter
                    text: " · "
                    color: root.palette.colours.onSurfaceVariant
                    font: Tokens.font.label.small
                }

                Item {
                    width: root.speedBoxWidth
                    height: metaRow.height

                    Text {
                        anchors.centerIn: parent
                        text: `↓ ${Format.speed(root.dlspeed, root.units, I18n.t)}`
                        color: root.palette.colours.primary
                        font: Tokens.font.label.small
                    }
                }

                Text {
                    height: metaRow.height
                    verticalAlignment: Text.AlignVCenter
                    text: " · "
                    color: root.palette.colours.onSurfaceVariant
                    font: Tokens.font.label.small
                }

                Item {
                    width: root.speedBoxWidth
                    height: metaRow.height

                    Text {
                        anchors.centerIn: parent
                        text: `↑ ${Format.speed(root.upspeed, root.units, I18n.t)}`
                        color: root.palette.colours.tertiary
                        font: Tokens.font.label.small
                    }
                }

                Text {
                    height: metaRow.height
                    verticalAlignment: Text.AlignVCenter
                    visible: root.progress > 0 && root.progress < 1
                    text: " · "
                    color: root.palette.colours.onSurfaceVariant
                    font: Tokens.font.label.small
                }

                Item {
                    width: root.percentBoxWidth
                    height: metaRow.height
                    visible: root.progress > 0 && root.progress < 1

                    Text {
                        anchors.centerIn: parent
                        text: Format.percent(root.progress)
                        color: root.palette.colours.onSurfaceVariant
                        font: Tokens.font.label.small
                    }
                }

                Text {
                    height: metaRow.height
                    verticalAlignment: Text.AlignVCenter
                    visible: !root.complete
                    text: ` · ${Format.eta(root.eta, I18n.t)}`
                    color: root.palette.colours.onSurfaceVariant
                    font: Tokens.font.label.small
                }
            }

            Text {
                width: parent.width
                text: root.name
                color: root.palette.colours.onSurface
                font: Tokens.font.body.medium
                elide: Text.ElideRight
            }
        }

        Row {
            id: actions

            // The content block sits half a meta line above the row's centre,
            // so the actions need the same offset back down.
            anchors.verticalCenter: parent.verticalCenter
            anchors.verticalCenterOffset: metaRow.height / 2
            spacing: Tokens.spacing.extraSmall
            opacity: hover.hovered ? 1 : 0
            // Slides in from the trailing edge like an M3 Expressive swipe.
            property real slide: hover.hovered ? 0 : width + Tokens.spacing.medium
            transform: Translate {
                x: actions.slide
            }

            Behavior on opacity {
                NumberAnimation {
                    duration: Tokens.anim.durations.small
                    easing: Tokens.anim.standard
                }
            }

            Behavior on slide {
                NumberAnimation {
                    duration: Tokens.anim.durations.expressiveFastEffects
                    easing: Tokens.anim.expressiveFastEffects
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
        anchors.rightMargin: hover.hovered ? Tokens.padding.extraLarge + actions.width + Tokens.spacing.medium : Tokens.padding.extraLarge
        anchors.bottomMargin: Tokens.padding.small
        value: root.progress

        Behavior on anchors.rightMargin {
            NumberAnimation {
                duration: Tokens.anim.durations.expressiveFastEffects
                easing: Tokens.anim.expressiveFastEffects
            }
        }
        // State, not live speed: resuming morphs the line back to a wave
        // immediately instead of waiting for the first speed sample.
        wavy: !root.paused && root.progress < 1 && root.state !== "error" && root.state !== "missingFiles"
        downloading: root.progress < 1
    }
}
