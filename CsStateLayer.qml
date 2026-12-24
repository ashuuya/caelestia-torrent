// SPDX-License-Identifier: GPL-3.0-or-later
//
// MD3 state layer: hover tint and a press ripple that follows the parent's
// rounded shape. Behaviour mirrors Caelestia's components/StateLayer.qml.

import QtQuick
import QtQuick.Shapes
import Caelestia.Config

MouseArea {
    id: root

    readonly property var palette: Colours

    property color color: root.palette.colours.onSurface
    property real radius: parent && parent.radius !== undefined ? parent.radius : 0
    // Split and connected shapes need corners that differ, like Caelestia's StateLayer.
    property real topLeftRadius: root.radius
    property real topRightRadius: root.radius
    property real bottomLeftRadius: root.radius
    property real bottomRightRadius: root.radius
    property bool shapeMorph: false
    property bool interactive: true
    property real stateOpacity: containsMouse && enabled ? 0.08 : 0

    property real pressX: width / 2
    property real pressY: height / 2
    property real circleRadius
    readonly property real endRadius: {
        const d1 = distSq(0, 0);
        const d2 = distSq(width, 0);
        const d3 = distSq(0, height);
        const d4 = distSq(width, height);
        return (Math.sqrt(Math.max(d1, d2, d3, d4)) + (root.shapeMorph ? 24 : 0)) * 1.3;
    }
    property real endRadiusAtPress

    function distSq(x: real, y: real): real {
        return (root.pressX - x) ** 2 + (root.pressY - y) ** 2;
    }

    // Scale all corners together when opposite radii exceed an edge, like
    // Rectangle does; the ripple keeps the row's per-corner silhouette.
    readonly property real fit: Math.min(1, root.width / Math.max(1, root.topLeftRadius + root.topRightRadius), root.width / Math.max(1, root.bottomLeftRadius + root.bottomRightRadius), root.height / Math.max(1, root.topLeftRadius + root.bottomLeftRadius), root.height / Math.max(1, root.topRightRadius + root.bottomRightRadius))
    readonly property real fitTL: Math.max(0, root.topLeftRadius) * root.fit
    readonly property real fitTR: Math.max(0, root.topRightRadius) * root.fit
    readonly property real fitBL: Math.max(0, root.bottomLeftRadius) * root.fit
    readonly property real fitBR: Math.max(0, root.bottomRightRadius) * root.fit

    function press(x: real, y: real): void {
        root.pressX = x;
        root.pressY = y;
        fadeAnim.complete();
        root.circleRadius = 0;
        circle.opacity = 0.1;
        rippleAnim.restart();
        root.endRadiusAtPress = root.endRadius;
    }

    anchors.fill: parent
    hoverEnabled: true
    cursorShape: enabled && interactive ? Qt.PointingHandCursor : undefined
    onPressed: e => {
        if (root.interactive)
            root.press(e.x, e.y);
    }

    onPressedChanged: {
        if (!pressed && !rippleAnim.running && circle.opacity > 0)
            fadeAnim.start();
    }

    onCircleRadiusChanged: {
        if (!pressed && root.circleRadius > root.endRadiusAtPress * 0.99 && !fadeAnim.running)
            fadeAnim.start();
    }

    NumberAnimation {
        id: rippleAnim

        alwaysRunToEnd: true
        target: root
        property: "circleRadius"
        to: root.endRadius
        easing: Tokens.anim.standard
        duration: Tokens.anim.durations.expressiveSlowEffects * 2
    }

    NumberAnimation {
        id: fadeAnim

        target: circle
        property: "opacity"
        to: 0
        duration: Tokens.anim.durations.normal
        easing: Tokens.anim.standard
    }

    Rectangle {
        id: base

        anchors.fill: parent
        radius: root.radius
        topLeftRadius: root.topLeftRadius
        topRightRadius: root.topRightRadius
        bottomLeftRadius: root.bottomLeftRadius
        bottomRightRadius: root.bottomRightRadius
        color: root.color
        opacity: root.stateOpacity

        Behavior on opacity {
            NumberAnimation {
                duration: Tokens.anim.durations.normal
                easing: Tokens.anim.standard
            }
        }
    }

    Shape {
        id: circle

        anchors.fill: parent
        opacity: 0
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            strokeWidth: 0
            strokeColor: "transparent"
            fillColor: root.color
            fillGradient: RadialGradient {
                centerX: root.pressX
                centerY: root.pressY
                centerRadius: root.circleRadius
                focalX: centerX
                focalY: centerY

                GradientStop {
                    position: 0
                    color: Qt.alpha(root.color, 1)
                }
                GradientStop {
                    position: Math.max(0.01, Math.min(0.99, 1 - 0.2 * root.endRadius / Math.max(root.circleRadius, 1)))
                    color: Qt.alpha(root.color, 1)
                }
                GradientStop {
                    position: 1
                    color: Qt.alpha(root.color, Math.max(0, Math.min(1, (root.circleRadius / Math.max(root.endRadius, 1) - 0.9) / 0.1)))
                }
            }

            startX: root.fitTL
            startY: 0

            PathLine {
                x: root.width - root.fitTR
                y: 0
            }
            PathArc {
                relativeX: root.fitTR
                relativeY: root.fitTR
                radiusX: root.fitTR
                radiusY: root.fitTR
            }
            PathLine {
                x: root.width
                y: root.height - root.fitBR
            }
            PathArc {
                relativeX: -root.fitBR
                relativeY: root.fitBR
                radiusX: root.fitBR
                radiusY: root.fitBR
            }
            PathLine {
                x: root.fitBL
                y: root.height
            }
            PathArc {
                relativeX: -root.fitBL
                relativeY: -root.fitBL
                radiusX: root.fitBL
                radiusY: root.fitBL
            }
            PathLine {
                x: 0
                y: root.fitTL
            }
            PathArc {
                x: root.fitTL
                y: 0
                radiusX: root.fitTL
                radiusY: root.fitTL
            }
        }
    }
}
