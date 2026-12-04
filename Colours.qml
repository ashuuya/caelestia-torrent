// SPDX-License-Identifier: GPL-3.0-or-later
//
// Palette for the whole app: the live Caelestia palette when it is readable,
// otherwise the bundled snapshot, so no window ever runs on empty colours.

pragma Singleton

import QtQuick
import Quickshell
import Caelestia.Config
import "extern/caelestia-palette"
import "js/DefaultScheme.js" as DefaultScheme

Singleton {
    id: root

    // True while the bundled snapshot is in use: no scheme.json, unreadable
    // file or invalid colours. The palette module logs the reason itself.
    readonly property bool usingDefault: !CaelestiaPalette.ready

    readonly property bool ready: true
    readonly property var colours: root.usingDefault ? DefaultScheme.colours : CaelestiaPalette.colours
    readonly property string mode: root.usingDefault ? DefaultScheme.mode : CaelestiaPalette.mode
    readonly property string error: root.usingDefault ? CaelestiaPalette.error : ""
    readonly property bool light: root.mode === "light"

    function layer(c: color, layer: var): color {
        if (!root.usingDefault)
            return CaelestiaPalette.layer(c, layer);
        return math.layer(c, layer);
    }

    function alterColour(c: color, alter: var, layer: var): color {
        if (!root.usingDefault)
            return CaelestiaPalette.alterColour(c, alter, layer);
        if (layer === undefined)
            return math.alterColour(c, math.layers, alter ?? 1);
        return math.alterColour(c, alter, layer);
    }

    function on(c: color): color {
        if (!root.usingDefault)
            return CaelestiaPalette.on(c);
        return math.on(c);
    }

    // The same maths the palette module applies to the live scheme.
    PaletteMath {
        id: math

        light: root.light
        enabled: Tokens.transparency.enabled
        base: Math.max(0, Math.min(1, Tokens.transparency.base - (root.light ? 0.1 : 0)))
        layers: Math.max(0, Math.min(1, Tokens.transparency.layers))
        wallLuminance: 0
    }
}
