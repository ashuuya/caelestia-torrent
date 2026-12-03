// SPDX-License-Identifier: GPL-3.0-or-later
//
// Language lookup shared by QML and the unit tests. Keeps translations as plain
// string tables so a new language is one more table plus a qmldir entry.

.pragma library

function normalize(tables, code) {
    const key = String(code || "");
    return tables && tables[key] ? key : "ru";
}

function t(tables, language, key, a, b) {
    if (!tables)
        return String(key);
    const lang = normalize(tables, language);
    const table = tables[lang] || {};
    const fallback = tables.ru || {};
    let value = table[key];
    if (value === undefined)
        value = fallback[key];
    if (value === undefined)
        return String(key);
    let out = String(value);
    if (a !== undefined)
        out = out.split("{0}").join(String(a));
    if (b !== undefined)
        out = out.split("{1}").join(String(b));
    return out;
}
