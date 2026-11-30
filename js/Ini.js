// SPDX-License-Identifier: GPL-3.0-or-later
//
// qBittorrent.conf writer/reader. Keys use a single backslash as the group
// separator ("WebUI\Port"); the file itself is what qBittorrent's INI parser
// expects, so keys are written verbatim and only values are escaped.

.pragma library

function escapeValue(value) {
    return String(value).replace(/\\/g, "\\\\").replace(/\n/g, "\\n").replace(/\r/g, "");
}

function unescapeValue(value) {
    return String(value).replace(/\\n/g, "\n").replace(/\\\\/g, "\\");
}

function entry(key, value) {
    if (/[\r\n=]/.test(key))
        throw new Error(`invalid INI key: ${key}`);
    return `${key}=${escapeValue(value)}`;
}

function confText(port, apiKey) {
    return ["[Preferences]", entry("WebUI\\Address", "127.0.0.1"), entry("WebUI\\Port", port), entry("WebUI\\APIKey", apiKey), entry("WebUI\\CSRFProtection", "false"), ""].join("\n");
}

function parse(text) {
    const out = {};
    let section = "";
    for (const raw of String(text).split(/\r?\n/)) {
        const line = raw.trim();
        if (line === "" || line.startsWith(";") || line.startsWith("#"))
            continue;
        if (line.startsWith("[") && line.endsWith("]")) {
            section = line.slice(1, -1);
            continue;
        }
        const eq = line.indexOf("=");
        if (eq < 0)
            continue;
        const key = line.slice(0, eq).trim();
        const value = unescapeValue(line.slice(eq + 1).trim());
        // qBittorrent writes WebUI settings as a [WebUI] section; the
        // pre-seeded file uses flat WebUI\Key entries under [Preferences].
        if (section === "Preferences")
            out[key] = value;
        else if (section === "WebUI")
            out[`WebUI\\${key}`] = value;
    }
    return out;
}

function validApiKey(key) {
    return typeof key === "string" && /^qbt_[A-Za-z0-9]{28}$/.test(key);
}
