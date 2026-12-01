// SPDX-License-Identifier: GPL-3.0-or-later
//
// List with a soft edge fade while scrolling, ported from Caelestia's
// VerticalFadeListView (installed 2.5.0). The effect is an opacity mask,
// not a blur: a gradient alpha mask on the list's layer.

import QtQuick
import QtQuick.Effects
import Caelestia.Config

ListView {
    id: root

    property real fadeAmount: 0.2
    property real topFadeOpacity: fadeShouldBeActive(true) ? 0 : 1
    property real bottomFadeOpacity: fadeShouldBeActive(false) ? 0 : 1

    function fadeShouldBeActive(isStart: bool): bool {
        if (contentHeight + topMargin + bottomMargin < height && rebound && rebound.running && ((isStart ? verticalOvershoot > 0 : verticalOvershoot < 0)))
            return false;

        if (isStart)
            return visibleArea.yPosition > 0;
        return visibleArea.yPosition + visibleArea.heightRatio < 1;
    }

    maximumFlickVelocity: 3000
    flickableDirection: Flickable.VerticalFlick
    orientation: ListView.Vertical
    clip: true

    layer.enabled: true
    layer.effect: MultiEffect {
        maskEnabled: true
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
                    color: Qt.rgba(0, 0, 0, root.topFadeOpacity)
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
                    color: Qt.rgba(0, 0, 0, root.bottomFadeOpacity)
                }
            }
        }
    }

    Behavior on topFadeOpacity {
        NumberAnimation {
            duration: Tokens.anim.durations.normal
            easing: Tokens.anim.standard
        }
    }

    Behavior on bottomFadeOpacity {
        NumberAnimation {
            duration: Tokens.anim.durations.normal
            easing: Tokens.anim.standard
        }
    }
}
