// SPDX-License-Identifier: GPL-3.0-or-later
//
// Opacity-mask effect shared by fade edges: a vertical alpha gradient on the
// source layer, as in Caelestia's Mask.

import QtQuick
import QtQuick.Effects

MultiEffect {
    id: root

    property real topOpacity: 1
    property real bottomOpacity: 1
    property real fadeAmount: 0.2

    maskEnabled: root.topOpacity < 1 || root.bottomOpacity < 1
    maskSpreadAtMin: 1
    maskThresholdMin: 0.5
    maskSource: mask

    Rectangle {
        id: mask

        anchors.fill: parent
        visible: false
        layer.enabled: true

        gradient: Gradient {
            orientation: Gradient.Vertical

            GradientStop {
                position: 0
                color: Qt.rgba(0, 0, 0, root.topOpacity)
            }
            GradientStop {
                position: root.fadeAmount
                color: Qt.rgba(0, 0, 0, 1)
            }
            GradientStop {
                position: 1 - root.fadeAmount
                color: Qt.rgba(0, 0, 0, 1)
            }
            GradientStop {
                position: 1
                color: Qt.rgba(0, 0, 0, root.bottomOpacity)
            }
        }
    }
}
