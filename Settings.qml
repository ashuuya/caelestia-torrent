// SPDX-License-Identifier: GPL-3.0-or-later
//
// Application settings, persisted at ~/.config/caelestia-torrent/settings.json.

import QtQuick
import Quickshell
import Quickshell.Io
import "js/Format.js" as Format

QtObject {
    id: root

    readonly property string home: Quickshell.env("HOME")
    readonly property string configDir: `${root.home}/.config/caelestia-torrent`
    readonly property string filePath: `${root.configDir}/settings.json`
    readonly property string defaultSavePath: `${root.home}/Downloads`

    property string savePath: root.defaultSavePath
    property int downloadLimit: 0
    property int uploadLimit: 0
    property int port: 0
    property bool hideNoticeShown: false
    property string language: "ru"
    property string units: "system"
    property string systemUnits: "binary"
    readonly property string effectiveUnits: Format.resolveUnits(root.units, root.systemUnits)
    property bool loaded: false

    property bool _attached: false

    signal changed()

    function load(text) {
        try {
            const data = JSON.parse(text);
            if (typeof data.savePath === "string" && data.savePath !== "")
                root.savePath = data.savePath;
            root.downloadLimit = Math.max(0, Number(data.downloadLimit) || 0);
            root.uploadLimit = Math.max(0, Number(data.uploadLimit) || 0);
            root.port = Math.max(0, Number(data.port) || 0);
            root.hideNoticeShown = data.hideNoticeShown === true;
            root.language = data.language === "en" ? "en" : "ru";
            root.units = data.units === "binary" || data.units === "decimal" ? data.units : "system";
        } catch (e) {
            console.log(`caelestia-torrent: settings unreadable: ${e.message}`);
        }
        root.loaded = true;
        root.changed();
    }

    function save() {
        file.setText(JSON.stringify({
            savePath: root.savePath,
            downloadLimit: root.downloadLimit,
            uploadLimit: root.uploadLimit,
            port: root.port,
            hideNoticeShown: root.hideNoticeShown,
            language: root.language,
            units: root.units
        }, null, 2) + "\n");
    }

    function setSavePath(path) {
        const value = String(path).trim();
        if (value === "")
            return;
        root.savePath = value;
        root.save();
        root.changed();
    }

    function setLimits(downloadBytes, uploadBytes) {
        root.downloadLimit = Math.max(0, Number(downloadBytes) || 0);
        root.uploadLimit = Math.max(0, Number(uploadBytes) || 0);
        root.save();
        root.changed();
    }

    function markHideNoticeShown() {
        root.hideNoticeShown = true;
        root.save();
    }

    function setLanguage(code) {
        root.language = code === "en" ? "en" : "ru";
        root.save();
        root.changed();
    }

    function setUnits(value) {
        root.units = value === "binary" || value === "decimal" ? value : "system";
        root.save();
        root.changed();
    }

    // Read-only view of the shell's own data-size preference.
    property FileView shellFile: FileView {
        path: `${root.home}/.config/caelestia/shell.json`
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try {
                const value = JSON.parse(text()).services.dataUnits;
                root.systemUnits = String(value).toLowerCase() === "decimal" ? "decimal" : "binary";
            } catch (e) {
                root.systemUnits = "binary";
            }
        }
        onLoadFailed: root.systemUnits = "binary"
    }

    property Process mkdir: Process {
        id: mkdir
        command: ["mkdir", "-p", root.configDir]
        onExited: {
            root._attached = true;
            file.reload();
        }
    }

    property FileView file: FileView {
        id: file
        path: root._attached ? root.filePath : ""
        atomicWrites: true
        watchChanges: false
        onLoaded: root.load(text())
        onLoadFailed: {
            if (!root._attached)
                return;
            root.loaded = true;
            root.save();
        }

        Component.onCompleted: mkdir.running = true
    }
}
