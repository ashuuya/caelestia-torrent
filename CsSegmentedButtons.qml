// SPDX-License-Identifier: GPL-3.0-or-later
//
// MD3 connected button group: buttons sit next to each other with a 2 dp gap,
// stay square (8 dp) and hug their content; the selected one is filled with
// secondaryContainer (m3.material.io/components/button-groups).

import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import "extern/caelestia-palette" as CaelestiaPalette

Row {
    id: root

    readonly property var palette: CaelestiaPalette.Palette
    readonly property bool ready: root.palette.ready
    readonly property real gap: Tokens.padding.extraSmall / 2
    readonly property int duration: Tokens.anim.durations.expressiveFastEffects

    // [{ value, text, icon }]
    property var options: []
    property string value: ""

    signal selected(string value)

    height: Tokens.padding.extraLarge + Tokens.padding.medium
    spacing: root.gap

    Repeater {
        model: root.options

        delegate: Rectangle {
            id: segment

            required property var modelData

            readonly property bool current: root.value === segment.modelData.value
            // MD3 Expressive: a square (8 dp) button morphs into a pill while
            // held and back to square when another one is selected.
            readonly property bool rounded: segment.current || stateLayer.pressed
            readonly property color content: !root.ready ? "transparent" : segment.current ? root.palette.colours.onSecondaryContainer : root.palette.colours.onSurfaceVariant

            width: labelRow.implicitWidth + Tokens.padding.large * 2
            height: root.height
            radius: segment.rounded ? segment.height / 2 : Tokens.rounding.small
            color: !root.ready ? "transparent" : segment.current ? root.palette.colours.secondaryContainer : root.palette.layer(root.palette.colours.surfaceContainerHigh, 1)

            Behavior on radius {
                NumberAnimation {
                    duration: root.duration
                    easing: Tokens.anim.expressiveFastSpatial
                }
            }

            Behavior on color {
                ColorAnimation {
                    duration: root.duration
                    easing: Tokens.anim.standard
                }
            }

            CsStateLayer {
                id: stateLayer

                anchors.fill: parent
                radius: segment.radius
                color: segment.content
                onClicked: root.selected(segment.modelData.value)
            }

            RowLayout {
                id: labelRow

                anchors.centerIn: parent
                spacing: Tokens.spacing.small

                CsIcon {
                    Layout.alignment: Qt.AlignVCenter
                    text: segment.modelData.icon
                    color: segment.content

                    Behavior on color {
                        ColorAnimation {
                            duration: root.duration
                            easing: Tokens.anim.standard
                        }
                    }
                }

                Text {
                    Layout.alignment: Qt.AlignVCenter
                    text: segment.modelData.text
                    font: Tokens.font.label.medium
                    color: segment.content

                    Behavior on color {
                        ColorAnimation {
                            duration: root.duration
                            easing: Tokens.anim.standard
                        }
                    }
                }
            }
        }
    }
}
