// SPDX-License-Identifier: GPL-3.0-or-later
//
// MD3 determinate linear progress indicator: 4 dp active indicator that fills
// from 0 % to 100 %, 4 dp track after a 4 dp gap, a stop indicator at the end,
// and a wavy active indicator while the transfer is moving.
// Reference: m3.material.io/components/progress-indicators/specs

import QtQuick
import Caelestia.Components
import Caelestia.Config
import "extern/caelestia-palette" as CaelestiaPalette

Item {
    id: root

    readonly property var palette: CaelestiaPalette.Palette
    readonly property bool ready: root.palette.ready
    readonly property real clamped: Math.max(0, Math.min(1, root.value))
    readonly property real lineWidth: Tokens.padding.extraSmall
    readonly property real gap: Tokens.spacing.extraSmall
    readonly property real activeWidth: root.clamped * root.width

    property real value: 0
    property bool wavy: false
    // A download waves shorter and faster than seeding, so the two are
    // distinguishable at a glance.
    property bool downloading: false

    implicitHeight: Tokens.padding.small
    implicitWidth: Tokens.font.body.medium.pointSize * 20

    // Clipping container: the wave is drawn over the full width so its
    // wavelength stays constant, and only the active part is revealed.
    Item {
        id: waveClip

        anchors.verticalCenter: parent.verticalCenter
        width: root.activeWidth
        height: root.height
        clip: true

        Behavior on width {
            NumberAnimation {
                duration: Tokens.anim.durations.normal
                easing: Tokens.anim.standard
            }
        }

        WavyLine {
            id: wave

            width: root.width
            // The wave needs its own vertical room or it draws nothing.
            implicitHeight: root.lineWidth * (root.wavy ? 0.5 : 0) * 2 + root.lineWidth
            lineWidth: root.lineWidth
            frequency: root.downloading ? 18 : 6
            startX: 0
            fullLength: root.width
            amplitudeMultiplier: root.wavy ? 0.5 : 0
            color: root.ready ? root.palette.colours.primary : "transparent"

            Behavior on amplitudeMultiplier {
                NumberAnimation {
                    duration: Tokens.anim.durations.expressiveFastEffects
                    easing: Tokens.anim.expressiveFastEffects
                }
            }

            NumberAnimation on waveProgress {
                running: root.wavy
                from: 0
                to: 1
                duration: 1000
                loops: Animation.Infinite
                easing.type: Easing.Linear
            }
        }
    }

    Rectangle {
        id: track

        x: Math.min(parent.width, root.activeWidth + root.gap)
        anchors.verticalCenter: parent.verticalCenter
        width: Math.max(0, parent.width - x)
        height: root.lineWidth
        radius: Tokens.rounding.full
        color: root.ready ? root.palette.colours.secondaryContainer : "transparent"

        Behavior on x {
            NumberAnimation {
                duration: Tokens.anim.durations.normal
                easing: Tokens.anim.standard
            }
        }

        Behavior on width {
            NumberAnimation {
                duration: Tokens.anim.durations.normal
                easing: Tokens.anim.standard
            }
        }
    }

    Rectangle {
        id: stop

        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        width: root.lineWidth / 2
        height: width
        radius: Tokens.rounding.full
        color: root.ready ? root.palette.colours.onSecondaryContainer : "transparent"
    }
}
