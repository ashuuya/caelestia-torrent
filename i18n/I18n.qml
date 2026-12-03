// SPDX-License-Identifier: GPL-3.0-or-later
//
// Singleton language state. The dialog writes the choice to Settings; shell.qml
// keeps this object in sync with the persisted value.

pragma Singleton

import QtQuick
import "../js/I18n.js" as Core
import "ru.js" as Ru
import "en.js" as En

QtObject {
    id: root

    readonly property var languages: [
        { code: "ru", name: "Русский" },
        { code: "en", name: "English" }
    ]

    property string language: "ru"

    readonly property var tables: ({
        ru: Ru.strings,
        en: En.strings
    })

    function t(key, a, b) {
        return Core.t(root.tables, root.language, key, a, b);
    }

    function setLanguage(code) {
        root.language = Core.normalize(root.tables, code);
    }
}
