// SPDX-License-Identifier: GPL-3.0-or-later
//
// Caelestia Torrent entry point. Run with: qs -p <this directory>

import QtQuick
import Quickshell
import Quickshell.Io
import "extern/caelestia-palette" as CaelestiaPalette
import "i18n"

ShellRoot {
    id: root

    readonly property var palette: CaelestiaPalette.Palette
    property bool _quitting: false
    property string _pendingUrl: ""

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

    // The window is built only after the palette is readable, so no binding
    // ever evaluates against an empty colour set.
    Loader {
        id: windowLoader
        active: root.palette.ready
        sourceComponent: windowComponent
        onLoaded: {
            if (root._pendingUrl !== "") {
                const url = root._pendingUrl;
                root._pendingUrl = "";
                item.handleExternalUrl(url);
            }
        }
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
        const url = Quickshell.env("CAELESTIA_TORRENT_URL");
        if (url)
            root._pendingUrl = url;
    }
}
