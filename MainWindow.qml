// SPDX-License-Identifier: GPL-3.0-or-later
//
// Main frameless window: torrent list, details, add/settings dialogs.

import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import Caelestia.Blobs
import Caelestia.Config
import "js/Format.js" as Format
import "js/Maindata.js" as Maindata
import "i18n"

FloatingWindow {
    id: win

    required property var engine
    required property var settings

    readonly property var palette: Colours
    readonly property bool paletteReady: win.palette.ready
    readonly property int detailWidth: Math.round(win.width * 0.40)
    readonly property color blobColour: win.paletteReady ? win.palette.layer(win.palette.colours.surfaceContainerLow, 1) : "transparent"
    readonly property bool filtered: filterMode !== "all" || query !== ""
    readonly property var filterOptions: [
        {
            value: "all",
            text: I18n.t("filter.all"),
            icon: win.width >= 980 ? "list" : ""
        },
        {
            value: "downloading",
            text: I18n.t("filter.downloading"),
            icon: win.width >= 980 ? "downloading" : ""
        },
        {
            value: "completed",
            text: I18n.t("filter.completed"),
            icon: win.width >= 980 ? "check_circle" : ""
        },
        {
            value: "broken",
            text: I18n.t("filter.broken"),
            icon: win.width >= 980 ? "error" : ""
        }
    ]

    property string filterMode: "all"
    property string query: ""
    property string selectedHash: ""
    // Shift-click builds a multi-selection; the toolbar acts on it.
    property var multiSelection: []
    property string fatalMessage: ""
    property string pendingUrl: ""

    signal quitRequested()
    signal hideRequested()

    title: "Caelestia Torrent"
    // Tokens and palette resolve per screen; without this the config falls back
    // to defaults and colours come back undefined.
    Config.screen: win.screen ? win.screen.name : ""
    Tokens.screen: win.screen ? win.screen.name : ""
    // Same opening size as the Caelestia settings window (Nexus).
    implicitWidth: Math.round(implicitHeight * Tokens.sizes.nexus.ratio)
    implicitHeight: Math.round((win.screen ? win.screen.height : 1440) * Tokens.sizes.nexus.heightMult)
    minimumSize: Qt.size(Tokens.sizes.nexus.minWidth, Tokens.sizes.nexus.minHeight)
    color: win.paletteReady ? win.palette.layer(win.palette.colours.surface, 0) : "transparent"
    visible: true

    function showWindow() {
        win.visible = true;
    }

    function hideWindow() {
        win.visible = false;
        if (!win.settings.hideNoticeShown) {
            win.notify("Caelestia Torrent", I18n.t("main.trayNotice"));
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

    function listModel() {
        return win.filtered ? filteredModel : win.engine.model;
    }

    function edgeRow(hash, last) {
        const model = win.listModel();
        if (model.count === 0)
            return false;
        return model.get(last ? model.count - 1 : 0).hash === hash;
    }

    function selectionIndex(hash) {
        return win.multiSelection.indexOf(hash);
    }

    function toggleSelection(hash) {
        const out = win.multiSelection.slice();
        const i = out.indexOf(hash);
        if (i >= 0)
            out.splice(i, 1);
        else
            out.push(hash);
        win.multiSelection = out;
        win.selectedHash = out.length === 1 ? out[0] : "";
    }

    // Pause/resume respects what is on screen: the multi-selection first, then
    // the active filter, and only then everything.
    function bulkAction(stop) {
        let hashes = win.multiSelection;
        if (hashes.length === 0 && (win.filterMode !== "all" || win.query !== "")) {
            const model = win.filtered ? filteredModel : win.engine.model;
            hashes = [];
            for (let i = 0; i < model.count; i++)
                hashes.push(model.get(i).hash);
        }
        if (hashes.length === 0) {
            if (stop)
                win.engine.pauseAll();
            else
                win.engine.resumeAll();
            return;
        }
        for (const hash of hashes) {
            if (stop)
                win.engine.pause(hash);
            else
                win.engine.resume(hash);
        }
    }

    onFilterModeChanged: win.rebuildFiltered()
    onQueryChanged: win.rebuildFiltered()
    onClosed: win.hideWindow()
    onResourcesLost: {
        win.visible = true;
        win.fatalMessage = I18n.t("main.fatalGraphics");
        fatalTimer.start();
    }

    Connections {
        target: win.engine

        function onRevisionTickChanged(): void {
            if (win.filtered)
                win.rebuildFiltered();
        }

        function onTorrentCompleted(torrent): void {
            win.notify(I18n.t("main.downloadComplete"), torrent.name);
        }

        function onRunningChanged(): void {
            if (win.engine.running && win.pendingUrl !== "") {
                const url = win.pendingUrl;
                win.pendingUrl = "";
                win.handleExternalUrl(url);
            }
        }
    }

    // 300 ms is the usual typing debounce: short enough to feel instant, long
    // enough that a typed word runs one query instead of one per keystroke.
    Timer {
        id: queryTimer
        interval: 300
        onTriggered: win.query = searchField.text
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

        // Nexus chrome: one continuous blob surface; the details column is a
        // hole in it, and the hide button sits in a blob merged with the corner.
        BlobGroup {
            id: blobGroup

            Tokens.screen: win.Tokens.screen
            smoothing: Tokens.rounding.medium
            color: win.blobColour
        }

        BlobInvertedRect {
            anchors.fill: parent
            group: blobGroup
            opacity: win.blobColour.a
            radius: Tokens.rounding.large

            borderLeft: win.width - win.detailWidth - Tokens.padding.large
            borderRight: Tokens.padding.large
            borderTop: Tokens.padding.large
            borderBottom: Tokens.padding.large
        }

        BlobRect {
            id: hideBlob

            anchors.top: parent.top
            anchors.right: parent.right
            group: blobGroup
            opacity: win.blobColour.a
            radius: Tokens.rounding.medium

            implicitWidth: hideButton.implicitWidth + Tokens.padding.extraSmall * 2
            implicitHeight: hideButton.implicitHeight + Tokens.padding.extraSmall
        }

        CsButton {
            id: hideButton

            anchors.centerIn: hideBlob
            flat: true
            icon: "close"
            iconFill: 0
            foreground: win.paletteReady ? win.palette.colours.onSurfaceVariant : "transparent"
            stateLayerOpacity: 0
            // Nexus IconButton: icon plus small padding on both sides.
            implicitWidth: Tokens.font.icon.medium.pointSize + Tokens.padding.small * 2
            implicitHeight: implicitWidth
            onClicked: win.hideWindow()
        }

        // A click outside the search field leaves it, so the bar collapses.
        TapHandler {
            onTapped: win.contentItem.forceActiveFocus()
        }

        Column {
            id: layout

            anchors.fill: parent
            anchors.margins: Tokens.padding.large
            // Keep clear of the details column, which now spans the full height.
            anchors.rightMargin: Tokens.padding.large + win.detailWidth + Tokens.spacing.large
            spacing: Tokens.padding.large

            Row {
                id: topRow

                width: parent.width
                height: searchField.implicitHeight
                spacing: Tokens.spacing.small

                // MD3 floating toolbar: one rounded container holding flat icon
                // buttons; the primary add button keeps its filled circle.
                Item {
                    id: actionBar

                    readonly property real inner: Tokens.padding.extraSmall

                    width: windowActions.width + inner * 2
                    height: parent.height

                    // Shadow copy of the container, so the surface reads as
                    // floating above the list.
                    Rectangle {
                        anchors.fill: barSurface
                        radius: barSurface.radius
                        color: win.palette.light ? win.palette.colours.onSurface : win.palette.colours.surfaceContainerLowest
                        layer.enabled: true
                        layer.effect: MultiEffect {
                            shadowEnabled: true
                            shadowColor: win.palette.light ? win.palette.colours.onSurface : win.palette.colours.surfaceContainerLowest
                            shadowOpacity: 0.6
                            shadowBlur: 0.8
                            shadowVerticalOffset: Tokens.spacing.extraSmall / 2
                        }
                    }

                    Rectangle {
                        id: barSurface

                        anchors.fill: parent
                        radius: height / 2
                        color: win.paletteReady ? win.palette.layer(win.palette.colours.surfaceContainerHigh, 0) : "transparent"
                    }

                    Row {
                        id: windowActions

                        anchors.centerIn: parent
                        height: parent.height - actionBar.inner * 2
                        spacing: actionBar.inner

                        CsButton {
                            icon: "settings"
                            flat: true
                            height: parent.height
                            implicitWidth: parent.height
                            onClicked: settingsDialog.openWith()
                        }

                        // With a keyboard selection the action slot becomes
                        // "delete the selected torrents".
                        CsButton {
                            icon: win.multiSelection.length > 0 ? "delete" : "add"
                            primary: win.multiSelection.length === 0
                            danger: win.multiSelection.length > 0
                            height: parent.height
                            implicitWidth: parent.height
                            onClicked: {
                                if (win.multiSelection.length > 0) {
                                    deleteDialog.targetHashes = win.multiSelection.slice();
                                    deleteDialog.targetName = I18n.t("main.selectedCount", win.multiSelection.length);
                                    deleteDialog.open = true;
                                } else {
                                    win.pickTorrent();
                                }
                            }
                        }

                        CsButton {
                            icon: "pause"
                            flat: true
                            height: parent.height
                            implicitWidth: parent.height
                            onClicked: win.bulkAction(true)
                        }

                        CsButton {
                            icon: "play_arrow"
                            flat: true
                            height: parent.height
                            implicitWidth: parent.height
                            onClicked: win.bulkAction(false)
                        }
                    }
                }

                CsSearchBar {
                    id: searchField
                    width: maxWidth
                    maxWidth: parent.width - actionBar.width - Tokens.spacing.small
                    placeholder: I18n.t("main.search")
                    onTextChanged: queryTimer.restart()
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
                height: Math.max(0, parent.height - topRow.height - errorBanner.height - 2 * Tokens.spacing.large)
                spacing: Tokens.spacing.large

                Column {
                    id: leftColumn

                    width: parent.width
                    height: parent.height
                    spacing: Tokens.spacing.small

                    Rectangle {
                        id: listPane

                        width: parent.width
                        height: Math.max(0, parent.height - filterRow.height - speedRow.height - 2 * Tokens.spacing.small)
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
                                units: win.settings.effectiveUnits
                                first: win.edgeRow(hash, false)
                                last: win.edgeRow(hash, true)
                                selected: win.selectionIndex(hash) >= 0 || win.selectedHash === hash
                                onActivated: shift => {
                                    win.contentItem.forceActiveFocus();
                                    if (shift) {
                                        win.toggleSelection(hash);
                                    } else {
                                        win.multiSelection = [];
                                        win.selectedHash = win.selectedHash === hash ? "" : hash;
                                    }
                                }
                                onToggleClicked: paused ? win.engine.resume(hash) : win.engine.pause(hash)
                                onDeleteClicked: {
                                    deleteDialog.targetHashes = [hash];
                                    deleteDialog.targetName = name;
                                    deleteDialog.open = true;
                                }
                            }

                            Column {
                                anchors.centerIn: parent
                                spacing: Tokens.spacing.medium
                                visible: list.count === 0 && !win.engine.loaded && win.engine.error === ""

                                Rectangle {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    implicitWidth: spinner.implicitSize + Tokens.padding.large * 2
                                    implicitHeight: spinner.implicitSize + Tokens.padding.large * 2
                                    radius: Tokens.rounding.full
                                    color: win.paletteReady ? win.palette.colours.primaryContainer : "transparent"

                                    CsLoadingIndicator {
                                        id: spinner
                                        anchors.centerIn: parent
                                        implicitSize: Math.round(Tokens.font.icon.large.pointSize * 1.5)
                                        color: win.paletteReady ? win.palette.colours.onPrimaryContainer : "transparent"
                                    }
                                }

                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: win.engine.running ? I18n.t("main.loadingTorrents") : I18n.t("main.startingEngine")
                                    color: win.paletteReady ? win.palette.colours.onSurfaceVariant : "transparent"
                                    font: Tokens.font.body.medium
                                }
                            }

                            Text {
                                anchors.centerIn: parent
                                visible: list.count === 0 && win.engine.loaded
                                text: I18n.t("main.empty")
                                color: win.paletteReady ? win.palette.colours.onSurfaceVariant : "transparent"
                                font: Tokens.font.body.medium
                            }
                        }
                    }

                    Row {
                        id: filterRow

                        width: parent.width
                        height: filterButtons.height

                        CsSegmentedButtons {
                            id: filterButtons

                            options: win.filterOptions
                            value: win.filterMode
                            onSelected: value => win.filterMode = value
                        }
                    }

                    Row {
                        id: speedRow

                        width: parent.width
                        height: speedText.implicitHeight

                        Text {
                            id: speedText
                            text: `↓ ${Format.speed(win.engine.transfer.dl_info_speed || 0, win.settings.effectiveUnits, I18n.t)}   ↑ ${Format.speed(win.engine.transfer.up_info_speed || 0, win.settings.effectiveUnits, I18n.t)}`
                            color: win.paletteReady ? win.palette.colours.onSurfaceVariant : "transparent"
                            font: Tokens.font.label.medium
                        }
                    }
                }
            }
        }

        // Details column: full height on the right, so its headline sits at the
        // window's top margin instead of below the toolbar.
        DetailPanel {
            id: detailPanel

            anchors.top: parent.top
            anchors.bottom: parent.bottom
            anchors.right: parent.right
            anchors.topMargin: Tokens.padding.large
            anchors.bottomMargin: Tokens.padding.large
            anchors.rightMargin: Tokens.padding.large
            width: win.detailWidth
            units: win.settings.effectiveUnits
            engine: win.engine
            hash: win.selectedHash
        }

        Text {
            anchors.centerIn: parent
            visible: !win.paletteReady
            width: parent.width * 0.7
            wrapMode: Text.Wrap
            horizontalAlignment: Text.AlignHCenter
            text: win.palette.error !== "" ? I18n.t("main.paletteUnavailable", win.palette.error) : I18n.t("main.paletteWaiting")
            color: "white"
            font: Tokens.font.body.large
        }
    }

    // The portal chooser is the same window other desktop apps open; the tray
    // helper carries the D-Bus call and prints the picked paths.
    function pickTorrent() {
        if (torrentPicker.running)
            return;
        torrentPicker.running = true;
    }

    Process {
        id: torrentPicker

        command: [win.engine.helperBin, "--pick-files", I18n.t("main.addTorrents"), win.settings.savePath]
        stdout: StdioCollector {
            id: torrentPickerOutput

            waitForEnd: true
        }
        onExited: (code) => {
            if (code !== 0)
                return;
            for (const path of torrentPickerOutput.text.split("\n")) {
                if (path !== "")
                    win.engine.addTorrentFile(path);
            }
        }
    }

    Connections {
        target: win.engine

        function onTorrentPending(hash, name, files): void {
            filesDialog.load(hash, name, files);
        }
    }

    TorrentFilesDialog {
        id: filesDialog
        anchors.fill: parent
        units: win.settings.effectiveUnits
        engine: win.engine
    }

    SettingsDialog {
        id: settingsDialog
        anchors.fill: parent
        settings: win.settings
        engine: win.engine
    }

    CsDialog {
        id: deleteDialog

        property var targetHashes: []
        property string targetName: ""

        anchors.fill: parent
        title: deleteDialog.targetHashes.length > 1 ? I18n.t("main.deleteTorrents") : I18n.t("main.deleteTorrent")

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
                text: I18n.t("main.deleteBody")
                color: win.palette.colours.onSurfaceVariant
                font: Tokens.font.body.small
                wrapMode: Text.Wrap
            }

            Row {
                spacing: Tokens.spacing.small

                CsButton {
                    text: I18n.t("main.deleteWithFiles")
                    danger: true
                    onClicked: {
                        for (const h of deleteDialog.targetHashes)
                            win.engine.remove(h, true);
                        win.selectedHash = "";
                        win.multiSelection = [];
                        deleteDialog.open = false;
                    }
                }

                CsButton {
                    text: I18n.t("main.keepFiles")
                    onClicked: {
                        for (const h of deleteDialog.targetHashes)
                            win.engine.remove(h, false);
                        win.selectedHash = "";
                        win.multiSelection = [];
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
        title: I18n.t("common.error")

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
            if (filesDialog.open)
                filesDialog.cancel();
            else if (deleteDialog.open)
                deleteDialog.open = false;
            else if (settingsDialog.open)
                settingsDialog.open = false;
            else if (win.selectedHash !== "")
                win.selectedHash = "";
        }
    }
}
