// SPDX-License-Identifier: GPL-3.0-or-later
//
// Flickable with soft fading edges, following Caelestia's
// VerticalFadeFlickable (installed 2.5.0). An edge fades only when there is
// content hidden behind it; fades animate out and back in on scroll/rebound.

import QtQuick
import Caelestia.Config

Flickable {
    id: root

    property real fadeAmount: 0.2

    property real topFadeOpacity: root.fadeShouldBeActive(true) ? 0 : 1
    property real bottomFadeOpacity: root.fadeShouldBeActive(false) ? 0 : 1

    function fadeShouldBeActive(isStart: bool): bool {
        // When content is smaller than the flickable, hide the fade while rebounding.
        if (contentHeight + topMargin + bottomMargin < height && rebound !== null && rebound.running && (isStart ? verticalOvershoot > 0 : verticalOvershoot < 0))
            return false;

        if (isStart)
            return visibleArea.yPosition > 0;
        return visibleArea.yPosition + visibleArea.heightRatio < 1;
    }

    clip: true
    boundsBehavior: Flickable.StopAtBounds
    flickableDirection: Flickable.VerticalFlick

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
