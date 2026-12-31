// SPDX-License-Identifier: GPL-3.0-or-later
//
// Unit tests for the INI writer and sync/maindata merge. Runs inside
// Quickshell like the palette tests; see tests/run.sh.

import QtQuick
import Quickshell
import "lib/Ini.js" as Ini
import "lib/Maindata.js" as Maindata
import "lib/I18n.js" as I18nCore
import "lib/Format.js" as Format
import "lib/i18n/ru.js" as Ru
import "lib/i18n/en.js" as En

ShellRoot {
    id: root

    property int passes: 0
    property int failures: 0
    property bool finished: false

    function check(ok: bool, label: string): void {
        if (ok) {
            root.passes++;
        } else {
            root.failures++;
            console.log(`FAIL ${label}`);
        }
    }

    function checkEqual(actual, expected, label): void {
        root.check(actual === expected, `${label}: got ${JSON.stringify(actual)}, expected ${JSON.stringify(expected)}`);
    }

    function testIni(): void {
        const key = "qbt_" + "aB3dE5gH7jK9mN1pQ3sT5vX7zA9c".slice(0, 28);
        const text = Ini.confText(18473, key);

        root.check(text.startsWith("[Preferences]\n"), "ini starts with section");
        root.check(text.includes("WebUI\\Address=127.0.0.1\n"), "ini address line");
        root.check(text.includes("WebUI\\Port=18473\n"), "ini port line");
        root.check(text.includes(`WebUI\\APIKey=${key}\n`), "ini key line");
        root.check(text.includes("WebUI\\CSRFProtection=false\n"), "ini csrf line");

        const parsed = Ini.parse(text);
        root.checkEqual(parsed["WebUI\\Port"], "18473", "parse flat port");
        root.checkEqual(parsed["WebUI\\APIKey"], key, "parse flat key");

        const sectioned = Ini.parse("[WebUI]\nAddress=127.0.0.1\nPort=19000\nAPIKey=" + key + "\n");
        root.checkEqual(sectioned["WebUI\\Port"], "19000", "parse sectioned port");
        root.checkEqual(sectioned["WebUI\\APIKey"], key, "parse sectioned key");

        root.checkEqual(Ini.escapeValue("a\\b\nc"), "a\\\\b\\nc", "value escaping");
        root.check(Ini.validApiKey(key), "valid key accepted");
        root.check(!Ini.validApiKey("qbt_short"), "short key rejected");
        root.check(!Ini.validApiKey(key + "x"), "long key rejected");
        root.check(!Ini.validApiKey(key.replace("qbt_", "key_")), "wrong prefix rejected");
    }

    function testMaindata(): void {
        const map = {};
        const first = Maindata.apply(map, {
            torrents: {
                aaa: { name: "Alpha", progress: 0.2, state: "downloading", added_on: 10, size: 100 },
                bbb: { name: "Beta", progress: 1, state: "pausedUP", added_on: 20, size: 200 },
                ccc: { name: "Broken", progress: 0.3, state: "error", added_on: 30, size: 300 },
                ddd: { name: "Lost", progress: 1, state: "missingFiles", added_on: 40, size: 400 }
            }
        });
        root.checkEqual(first.changed.length, 4, "full update torrent count");
        root.checkEqual(map.aaa.name, "Alpha", "full update name");

        Maindata.apply(map, { torrents: { aaa: { progress: 0.5 } } });
        root.checkEqual(map.aaa.progress, 0.5, "partial update progress");
        root.checkEqual(map.aaa.name, "Alpha", "partial update keeps name");
        root.checkEqual(map.aaa.state, "downloading", "partial update keeps state");

        const rows = Maindata.rows(map);
        root.checkEqual(rows.length, 4, "rows count");
        root.checkEqual(rows[0].name, "Lost", "rows sorted by added_on desc");

        root.checkEqual(Maindata.filter(rows, "all", "").length, 4, "filter all");
        root.checkEqual(Maindata.filter(rows, "downloading", "").length, 1, "filter downloading excludes errors");
        root.checkEqual(Maindata.filter(rows, "completed", "").length, 2, "filter completed excludes incomplete errors");
        root.checkEqual(Maindata.filter(rows, "broken", "").length, 1, "filter broken keeps only incomplete errors");
        root.checkEqual(Maindata.filter(rows, "all", "alp").length, 1, "search is case-insensitive");

        const removed = Maindata.apply(map, { torrents_removed: ["aaa"], torrents: {} });
        root.checkEqual(removed.removed.length, 1, "removal reported");
        root.check(map.aaa === undefined, "removal deletes entry");
        root.checkEqual(Maindata.rows(map).length, 3, "rows after removal");
    }

    function testI18n(): void {
        const tables = { ru: Ru.strings, en: En.strings };

        root.checkEqual(I18nCore.normalize(tables, "en"), "en", "i18n keeps English");
        root.checkEqual(I18nCore.normalize(tables, "de"), "ru", "i18n falls back to Russian");
        root.checkEqual(I18nCore.normalize(tables, ""), "ru", "i18n empty code falls back");
        root.checkEqual(I18nCore.t(tables, "en", "common.save"), "Save", "i18n English value");
        root.checkEqual(I18nCore.t(tables, "ru", "common.save"), "Сохранить", "i18n Russian value");
        root.checkEqual(I18nCore.t(tables, "en", "main.selectedCount", 3), "Selected torrents: 3", "i18n placeholder 0");
        root.checkEqual(I18nCore.t(tables, "en", "detail.connected", 0, 0), "connected 0 / 0", "i18n placeholder 1");
        root.checkEqual(I18nCore.t(tables, "en", "detail.files", 5), "Files · 5", "i18n middle dot value");
        root.checkEqual(I18nCore.t({ ru: { "only.ru": "Русский" }, en: {} }, "en", "only.ru"), "Русский", "i18n key falls back to Russian");
        root.checkEqual(I18nCore.t(tables, "en", "missing.key"), "missing.key", "i18n missing key returns key");
        root.checkEqual(JSON.stringify(Object.keys(Ru.strings).sort()), JSON.stringify(Object.keys(En.strings).sort()), "i18n key parity");
        root.checkEqual(Format.stateKey("stalledDL"), "state.stalled", "format state key");
        const trEn = (key, a, b) => I18nCore.t(tables, "en", key, a, b);
        const trRu = (key, a, b) => I18nCore.t(tables, "ru", key, a, b);
        root.checkEqual(Format.eta(90000, trEn), "1 d 1 h", "format ETA in English");
        root.checkEqual(Format.bytes(1023, "binary", trEn), "1023 B", "format binary bytes boundary");
        root.checkEqual(Format.bytes(1024, "binary", trEn), "1.0 KiB", "format binary KiB");
        root.checkEqual(Format.bytes(1536, "binary", trEn), "1.5 KiB", "format binary size default");
        root.checkEqual(Format.speed(1048576, "binary", trEn), "1.0 MiB/s", "format binary speed default");
        root.checkEqual(Format.bytes(999, "decimal", trEn), "999 B", "format decimal bytes boundary");
        root.checkEqual(Format.bytes(1000, "decimal", trEn), "1.0 KB", "format decimal KB");
        root.checkEqual(Format.bytes(1536, "decimal", trEn), "1.5 KB", "format decimal size");
        root.checkEqual(Format.speed(1000000, "decimal", trEn), "1.0 MB/s", "format decimal speed");
        root.checkEqual(Format.bytes(0, "decimal", trEn), "0 B", "format zero bytes");
        root.checkEqual(Format.bytes(1536, "binary", trRu), "1.5 КиБ", "format Russian binary size");
        root.checkEqual(Format.bytes(1536, "decimal", trRu), "1.5 КБ", "format Russian decimal size");
        root.checkEqual(Format.speed(1048576, "binary", trRu), "1.0 МиБ/с", "format Russian binary speed");
        root.checkEqual(Format.speed(1000000, "decimal", trRu), "1.0 МБ/с", "format Russian decimal speed");
        root.checkEqual(Format.bytes(1500000000, "decimal", trRu), "1.5 ГБ", "format Russian GB");
        root.checkEqual(Format.bytes(0, "decimal", trRu), "0 Б", "format Russian zero bytes");
        root.checkEqual(Format.resolveUnits("system", "Decimal"), "decimal", "units system decimal");
        root.checkEqual(Format.resolveUnits("system", "Binary"), "binary", "units system binary");
        root.checkEqual(Format.resolveUnits("system", undefined), "binary", "units system missing falls back to binary");
        root.checkEqual(Format.resolveUnits("decimal", "Binary"), "decimal", "units explicit overrides system");
        root.checkEqual(Format.resolveUnits("binary", "Decimal"), "binary", "units explicit binary overrides system");
    }

    function finish(): void {
        if (root.finished)
            return;
        root.finished = true;
        console.log(root.failures === 0 ? `TESTS PASSED ${root.passes}` : `TESTS FAILED ${root.failures} of ${root.passes + root.failures}`);
        Quickshell.execDetached(["kill", "-TERM", String(Quickshell.processId)]);
    }

    Timer {
        interval: 100
        running: true
        onTriggered: {
            root.testIni();
            root.testMaindata();
            root.testI18n();
            root.finish();
        }
    }
}
