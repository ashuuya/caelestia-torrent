// SPDX-License-Identifier: GPL-3.0-or-later
//
// Caelestia Torrent entry point. Run with: qs -p <this directory>

import QtQuick
import Quickshell
import Quickshell.Io
import "i18n"

ShellRoot {
    id: root

    readonly property var palette: Colours
    property bool _quitting: false
    // Read at construction: the Loader below can finish before
    // Component.onCompleted runs, and the old read there lost the URL.
    property string _pendingUrl: Quickshell.env("CAELESTIA_TORRENT_URL") || ""

    function deliverPendingUrl() {
        if (!windowLoader.item || root._pendingUrl === "")
            return;
        const url = root._pendingUrl;
        root._pendingUrl = "";
        windowLoader.item.handleExternalUrl(url);
    }

    Settings {
        id: appSettings
    }

    Engine {
        id: engineBackend
        settings: appSettings
    }

    Connections {
        target: appSettings

        function onChanged(): void {
            I18n.setLanguage(appSettings.language);
        }
    }

    // Colours.qml always yields a full set (live palette or the bundled
    // snapshot), so the window can be built unconditionally.
    Loader {
        id: windowLoader
        sourceComponent: windowComponent
        onLoaded: root.deliverPendingUrl()
    }

    Component {
        id: windowComponent

        MainWindow {
            engine: engineBackend
            settings: appSettings
            onQuitRequested: root.quitApp()
        }
    }

    IpcHandler {
        target: "caelestia-torrent"

        function show(): void {
            if (root._quitting)
                return;
            if (windowLoader.item)
                windowLoader.item.showWindow();
        }

        function hide(): void {
            if (windowLoader.item)
                windowLoader.item.hideWindow();
        }

        function toggle(): void {
            if (root._quitting)
                return;
            if (windowLoader.item)
                windowLoader.item.toggleWindow();
        }

        function openUrl(url: string): void {
            if (root._quitting)
                return;
            if (windowLoader.item)
                windowLoader.item.handleExternalUrl(url);
            else
                root._pendingUrl = url;
        }

        function pauseAll(): void {
            engineBackend.pauseAll();
        }

        function resumeAll(): void {
            engineBackend.resumeAll();
        }

        function quit(): void {
            root.quitApp();
        }
    }

    function quitApp() {
        if (root._quitting)
            return;
        root._quitting = true;
        // Hide at once: the engine may need a second or two to save resume
        // data, and a visible window waiting on it reads as a hung quit.
        if (windowLoader.item)
            windowLoader.item.visible = false;
        engineBackend.shutdown();
        quitFallback.start();
    }

    function exitProcess() {
        Quickshell.execDetached(["kill", "-TERM", String(Quickshell.processId)]);
    }

    Connections {
        target: engineBackend

        function onStopped(): void {
            if (root._quitting)
                root.exitProcess();
        }
    }

    Timer {
        id: quitFallback
        interval: 8000
        onTriggered: root.exitProcess()
    }

    Component.onCompleted: {
        engineBackend.init();
        root.deliverPendingUrl();
    }
}
