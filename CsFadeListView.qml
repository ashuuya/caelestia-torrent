// SPDX-License-Identifier: GPL-3.0-or-later
//
// List with soft fading edges, following Caelestia's VerticalFadeListView
// (installed 2.5.0). The effect is an opacity mask, not a blur; an edge fades
// only when there is content hidden behind it, and fades animate in/out.

import QtQuick
import Caelestia.Config

ListView {
    id: root

    property real fadeAmount: 0.2
    property bool doneFakeFlick

    property real topFadeOpacity: root.fadeShouldBeActive(true) ? 0 : 1
    property real bottomFadeOpacity: root.fadeShouldBeActive(false) ? 0 : 1

    function fadeShouldBeActive(isStart: bool): bool {
        // When content is smaller than the list, hide the fade while rebounding.
        if (contentHeight + topMargin + bottomMargin < height && rebound.running && (isStart ? verticalOvershoot > 0 : verticalOvershoot < 0))
            return false;

        if (isStart)
            return visibleArea.yPosition > 0;
        return visibleArea.yPosition + visibleArea.heightRatio < 1;
    }

    maximumFlickVelocity: 3000
    flickableDirection: Flickable.VerticalFlick
    orientation: ListView.Vertical

    rebound: Transition {
        onRunningChanged: {
            if (!running && !root.doneFakeFlick) {
                root.doneFakeFlick = true;
                root.flick(1, 1);
                root.flick(-1, -1);
                Qt.callLater(() => root.cancelFlick());
            }
        }

        NumberAnimation {
            properties: "x,y"
            duration: Tokens.anim.durations.expressiveDefaultSpatial
            easing: Tokens.anim.expressiveDefaultSpatial
        }
    }

    Timer {
        running: root.doneFakeFlick
        interval: 10
        onTriggered: root.doneFakeFlick = false
    }

    CsWheelOvershoot {
        flick: root
    }

    layer.enabled: true
    layer.effect: CsFadeMask {
        topOpacity: root.topFadeOpacity
        bottomOpacity: root.bottomFadeOpacity
        fadeAmount: root.fadeAmount
    }

    Behavior on topFadeOpacity {
        NumberAnimation {
            duration: Tokens.anim.durations.expressiveSlowEffects
            easing: Tokens.anim.expressiveSlowEffects
        }
    }

    Behavior on bottomFadeOpacity {
        NumberAnimation {
            duration: Tokens.anim.durations.expressiveSlowEffects
            easing: Tokens.anim.expressiveSlowEffects
        }
    }
}
