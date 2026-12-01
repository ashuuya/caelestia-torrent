// SPDX-License-Identifier: GPL-3.0-or-later
//
// Main frameless window: torrent list, details, add/settings dialogs.

import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Io
import Caelestia.Config
import "extern/caelestia-palette" as CaelestiaPalette
import "js/Format.js" as Format
import "js/Maindata.js" as Maindata

FloatingWindow {
    id: win

    required property var engine
    required property var settings

    readonly property var palette: CaelestiaPalette.Palette
    readonly property bool paletteReady: win.palette.ready
    readonly property int detailWidth: Tokens.font.body.medium.pointSize * 26
    readonly property bool filtered: filterMode !== "all" || query !== ""

    property string filterMode: "all"
    property string query: ""
    property string selectedHash: ""
    property string fatalMessage: ""
    property string pendingUrl: ""

    signal quitRequested()
    signal hideRequested()

    title: "Caelestia Torrent"
    implicitWidth: Tokens.font.body.medium.pointSize * 68
    implicitHeight: Tokens.font.body.medium.pointSize * 44
    minimumSize: Qt.size(Tokens.font.body.medium.pointSize * 46, Tokens.font.body.medium.pointSize * 30)
    color: win.paletteReady ? win.palette.layer(win.palette.colours.surface, 0) : "transparent"
    visible: true

    function showWindow() {
        win.visible = true;
    }

    function hideWindow() {
        win.visible = false;
        if (!win.settings.hideNoticeShown) {
            win.notify("Caelestia Torrent", "Приложение продолжает работать в трее.");
            win.settings.markHideNoticeShown();
        }
        win.hideRequested();
    }

    function toggleWindow() {
        if (win.visible)
            win.hideWindow();
        else
            win.showWindow();
    }

    function notify(summary, body) {
        Quickshell.execDetached(["notify-send", "-a", "Caelestia Torrent", "-i", "caelestia-torrent", summary, body]);
    }

    // Magnet links and .torrent files arrive from the desktop entry or a
    // second launch while this instance is already running.
    function handleExternalUrl(url) {
        const value = String(url || "").trim();
        if (value === "")
            return;
        if (!win.engine.running) {
            win.pendingUrl = value;
            win.showWindow();
            return;
        }
        const lower = value.toLowerCase();
        if (lower.startsWith("magnet:")) {
            win.engine.addUrls(value);
        } else if (lower.startsWith("file://")) {
            const path = decodeURIComponent(value.substring(7));
            if (path.toLowerCase().endsWith(".torrent"))
                win.engine.addTorrentFile(path);
        } else if (lower.endsWith(".torrent")) {
            win.engine.addTorrentFile(value);
        } else {
            win.engine.addUrls(value);
        }
        win.showWindow();
    }

    function _mapRows() {
        const out = [];
        for (let i = 0; i < win.engine.model.count; i++)
            out.push(win.engine.model.get(i));
        return out;
    }

    function _rowProps(t) {
        return {
            hash: t.hash,
            name: t.name,
            size: t.size,
            progress: t.progress,
            state: t.state,
            dlspeed: t.dlspeed,
            upspeed: t.upspeed,
            eta: t.eta,
            num_seeds: t.num_seeds,
            num_leechs: t.num_leechs
        };
    }

    function rebuildFiltered() {
        filteredModel.clear();
        for (const t of Maindata.filter(win._mapRows(), win.filterMode, win.query))
            filteredModel.append(win._rowProps(t));
    }

    onFilterModeChanged: win.rebuildFiltered()
    onQueryChanged: win.rebuildFiltered()
    onClosed: win.hideWindow()
    onResourcesLost: {
        win.visible = true;
        win.fatalMessage = "Потеряны графические ресурсы. Приложение будет закрыто.";
        fatalTimer.start();
    }

    Connections {
        target: win.engine

        function onRevisionTickChanged(): void {
            if (win.filtered)
                win.rebuildFiltered();
        }

        function onTorrentCompleted(torrent): void {
            win.notify("Загрузка завершена", torrent.name);
        }

        function onRunningChanged(): void {
            if (win.engine.running && win.pendingUrl !== "") {
                const url = win.pendingUrl;
                win.pendingUrl = "";
                win.handleExternalUrl(url);
            }
        }
    }

    Timer {
        id: fatalTimer
        interval: 4000
        onTriggered: win.quitRequested()
    }

    Shortcut {
        sequence: "Ctrl+Q"
        context: Qt.ApplicationShortcut
        onActivated: win.quitRequested()
    }

    ListModel {
        id: filteredModel
    }

    Rectangle {
        anchors.fill: parent
        // Compositor rounds at 15; keep the client radius at large (16) so the filled window covers the seam.
        radius: Tokens.rounding.large
        color: "transparent"
        clip: true

        // Nexus-style chrome: header, toolbar and the list are one dense
        // surface; the details page is a transparent hole inset from the edges.
        Shape {
            id: chrome

            anchors.fill: parent

            readonly property real outer: Tokens.rounding.large
            readonly property real inner: Tokens.rounding.extraSmall
            readonly property real px: layout.x + rightColumn.x
            readonly property real py: layout.y + bodyRow.y
            readonly property real pw: win.detailWidth
            readonly property real ph: bodyRow.height

            ShapePath {
                fillColor: win.paletteReady ? win.palette.layer(win.palette.colours.surfaceContainerLow, 1) : "transparent"
                strokeWidth: 0
                fillRule: ShapePath.OddEvenFill

                startX: chrome.outer
                startY: 0
                PathLine { x: win.width - chrome.outer; y: 0 }
                PathArc { x: win.width; y: chrome.outer; radiusX: chrome.outer; radiusY: chrome.outer }
                PathLine { x: win.width; y: win.height - chrome.outer }
                PathArc { x: win.width - chrome.outer; y: win.height; radiusX: chrome.outer; radiusY: chrome.outer }
                PathLine { x: chrome.outer; y: win.height }
                PathArc { x: 0; y: win.height - chrome.outer; radiusX: chrome.outer; radiusY: chrome.outer }
                PathLine { x: 0; y: chrome.outer }
                PathArc { x: chrome.outer; y: 0; radiusX: chrome.outer; radiusY: chrome.outer }

                PathLine { x: chrome.px + chrome.inner; y: chrome.py }
                PathLine { x: chrome.px + chrome.pw - chrome.inner; y: chrome.py }
                PathArc { x: chrome.px + chrome.pw; y: chrome.py + chrome.inner; radiusX: chrome.inner; radiusY: chrome.inner }
                PathLine { x: chrome.px + chrome.pw; y: chrome.py + chrome.ph - chrome.inner }
                PathArc { x: chrome.px + chrome.pw - chrome.inner; y: chrome.py + chrome.ph; radiusX: chrome.inner; radiusY: chrome.inner }
                PathLine { x: chrome.px + chrome.inner; y: chrome.py + chrome.ph }
                PathArc { x: chrome.px; y: chrome.py + chrome.ph - chrome.inner; radiusX: chrome.inner; radiusY: chrome.inner }
                PathLine { x: chrome.px; y: chrome.py + chrome.inner }
                PathArc { x: chrome.px + chrome.inner; y: chrome.py; radiusX: chrome.inner; radiusY: chrome.inner }
            }
        }

        Column {
            id: layout

            anchors.fill: parent
            anchors.margins: Tokens.spacing.medium
            spacing: Tokens.spacing.medium

            Row {
                id: topRow

                width: parent.width
                height: Tokens.padding.large * 3

                CsSearchBar {
                    id: searchField
                    width: Math.min(parent.width - hideButton.width - Tokens.spacing.small, Tokens.font.body.medium.pointSize * 28)
                    height: parent.height
                    placeholder: "Поиск по имени"
                    onTextChanged: win.query = searchField.text
                }

                Item {
                    width: Math.max(0, parent.width - searchField.width - hideButton.width)
                    height: 1
                }

                CsButton {
                    id: hideButton
                    height: parent.height
                    implicitWidth: implicitHeight
                    icon: "expand_more"
                    onClicked: win.hideWindow()
                }
            }

            Rectangle {
                id: errorBanner

                visible: win.engine.error !== "" && win.paletteReady
                width: parent.width
                height: visible ? bannerText.implicitHeight + Tokens.padding.small * 2 : 0
                radius: Tokens.rounding.medium
                color: win.palette.layer(win.palette.colours.errorContainer, 1)

                Text {
                    id: bannerText
                    width: parent.width - Tokens.padding.small * 2
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.verticalCenter: parent.verticalCenter
                    text: win.engine.error
                    color: win.palette.colours.onErrorContainer
                    font: Tokens.font.body.small
                    wrapMode: Text.Wrap
                }
            }

            Row {
                id: bodyRow

                width: parent.width
                height: Math.max(0, parent.height - topRow.height - errorBanner.height - 2 * Tokens.spacing.medium)
                spacing: Tokens.spacing.medium

                Column {
                    id: leftColumn

                    width: parent.width - win.detailWidth - Tokens.spacing.medium
                    height: parent.height
                    spacing: Tokens.spacing.small

                    Row {
                        id: toolbarRow

                        width: parent.width
                        height: Tokens.padding.large * 3
                        spacing: Tokens.spacing.small

                        CsButton {
                            id: filterAll
                            text: "Все"
                            primary: win.filterMode === "all"
                            tonal: win.filterMode !== "all"
                            height: parent.height
                            onClicked: win.filterMode = "all"
                        }

                        CsButton {
                            id: filterDl
                            text: "Качаются"
                            primary: win.filterMode === "downloading"
                            tonal: win.filterMode !== "downloading"
                            height: parent.height
                            onClicked: win.filterMode = "downloading"
                        }

                        CsButton {
                            id: filterDone
                            text: "Завершены"
                            primary: win.filterMode === "completed"
                            tonal: win.filterMode !== "completed"
                            height: parent.height
                            onClicked: win.filterMode = "completed"
                        }
                    }

                    Rectangle {
                        id: listPane

                        width: parent.width
                        height: Math.max(0, parent.height - toolbarRow.height - speedRow.height - 2 * Tokens.spacing.small)
                        radius: Tokens.rounding.large
                        color: "transparent"
                        clip: true

                        CsFadeListView {
                            id: list

                            anchors.fill: parent
                            anchors.margins: Tokens.spacing.extraSmall
                            spacing: Tokens.spacing.extraSmall
                            model: win.filtered ? filteredModel : win.engine.model

                            delegate: TorrentRow {
                                width: list.width
                                selected: win.selectedHash === hash
                                onActivated: win.selectedHash = win.selectedHash === hash ? "" : hash
                                onToggleClicked: paused ? win.engine.resume(hash) : win.engine.pause(hash)
                                onDeleteClicked: {
                                    deleteDialog.targetHash = hash;
                                    deleteDialog.targetName = name;
                                    deleteDialog.open = true;
                                }
                            }

                            Text {
                                anchors.centerIn: parent
                                visible: list.count === 0
                                text: win.engine.running ? "Пока пусто. Добавьте magnet-ссылку или .torrent." : "Движок не запущен."
                                color: win.paletteReady ? win.palette.colours.onSurfaceVariant : "transparent"
                                font: Tokens.font.body.medium
                            }
                        }
                    }

                    Row {
                        id: speedRow

                        width: parent.width
                        height: speedText.implicitHeight

                        Text {
                            id: speedText
                            text: `↓ ${Format.speed(win.engine.transfer.dl_info_speed || 0)}   ↑ ${Format.speed(win.engine.transfer.up_info_speed || 0)}`
                            color: win.paletteReady ? win.palette.colours.onSurfaceVariant : "transparent"
                            font: Tokens.font.label.medium
                        }
                    }
                }

                Column {
                    id: rightColumn

                    width: win.detailWidth
                    height: parent.height
                    spacing: Tokens.spacing.small

                    Item {
                        id: detailActions

                        width: parent.width
                        height: Tokens.padding.large * 3

                        Row {
                            anchors.right: parent.right
                            height: parent.height
                            spacing: Tokens.spacing.small

                            CsButton {
                                icon: "pause"
                                height: parent.height
                                implicitWidth: implicitHeight
                                onClicked: win.engine.pauseAll()
                            }

                            CsButton {
                                icon: "play_arrow"
                                height: parent.height
                                implicitWidth: implicitHeight
                                onClicked: win.engine.resumeAll()
                            }

                            CsButton {
                                icon: "add"
                                primary: true
                                height: parent.height
                                implicitWidth: implicitHeight
                                onClicked: addDialog.open = true
                            }

                            CsButton {
                                icon: "settings"
                                height: parent.height
                                implicitWidth: implicitHeight
                                onClicked: settingsDialog.openWith()
                            }
                        }
                    }

                    DetailPanel {
                        width: parent.width
                        height: Math.max(0, parent.height - detailActions.height - Tokens.spacing.small)
                        engine: win.engine
                        hash: win.selectedHash
                        onClosed: win.selectedHash = ""
                    }
                }
            }
        }

        Text {
            anchors.centerIn: parent
            visible: !win.paletteReady
            width: parent.width * 0.7
            wrapMode: Text.Wrap
            horizontalAlignment: Text.AlignHCenter
            text: win.palette.error !== "" ? `Палитра недоступна: ${win.palette.error}` : "Ожидание палитры Caelestia…"
            color: "white"
            font: Tokens.font.body.large
        }
    }

    AddDialog {
        id: addDialog
        anchors.fill: parent
        engine: win.engine
        onFileRequested: {
            addDialog.open = false;
            filePicker.startDir = win.settings.savePath;
            filePicker.open = true;
        }
    }

    SettingsDialog {
        id: settingsDialog
        anchors.fill: parent
        settings: win.settings
        engine: win.engine
    }

    FilePicker {
        id: filePicker
        anchors.fill: parent
        startDir: win.settings.savePath
        onPicked: {
            win.engine.addTorrentFile(path);
            filePicker.open = false;
        }
    }

    CsDialog {
        id: deleteDialog

        property string targetHash: ""
        property string targetName: ""

        anchors.fill: parent
        title: "Удалить торрент"

        Column {
            width: parent.width
            spacing: Tokens.spacing.medium

            Text {
                width: parent.width
                text: deleteDialog.targetName
                color: win.palette.colours.onSurface
                font: Tokens.font.body.medium
                wrapMode: Text.Wrap
                maximumLineCount: 2
                elide: Text.ElideRight
            }

            Text {
                width: parent.width
                text: "Файлы можно удалить вместе с торрентом или оставить на диске."
                color: win.palette.colours.onSurfaceVariant
                font: Tokens.font.body.small
                wrapMode: Text.Wrap
            }

            Row {
                spacing: Tokens.spacing.small

                CsButton {
                    text: "Удалить с файлами"
                    danger: true
                    onClicked: {
                        win.engine.remove(deleteDialog.targetHash, true);
                        if (win.selectedHash === deleteDialog.targetHash)
                            win.selectedHash = "";
                        deleteDialog.open = false;
                    }
                }

                CsButton {
                    text: "Оставить файлы"
                    onClicked: {
                        win.engine.remove(deleteDialog.targetHash, false);
                        if (win.selectedHash === deleteDialog.targetHash)
                            win.selectedHash = "";
                        deleteDialog.open = false;
                    }
                }
            }
        }
    }

    CsDialog {
        id: fatalDialog

        anchors.fill: parent
        open: win.fatalMessage !== ""
        title: "Ошибка"

        Text {
            width: parent.width
            text: win.fatalMessage
            color: win.palette.colours.onSurface
            font: Tokens.font.body.medium
            wrapMode: Text.Wrap
        }
    }

    Shortcut {
        sequence: "Escape"
        context: Qt.WindowShortcut
        onActivated: {
            if (deleteDialog.open)
                deleteDialog.open = false;
            else if (settingsDialog.open)
                settingsDialog.open = false;
            else if (addDialog.open)
                addDialog.open = false;
            else if (filePicker.open)
                filePicker.open = false;
            else if (win.selectedHash !== "")
                win.selectedHash = "";
        }
    }
}
