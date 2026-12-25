// SPDX-License-Identifier: GPL-3.0-or-later
//
// Details of the selected torrent: properties, speeds and files.

import QtQuick
import Quickshell
import Caelestia.Config
import "js/Format.js" as Format
import "js/FileTree.js" as FileTree
import "i18n"

Rectangle {
    id: root

    readonly property var palette: Colours

    required property var engine
    required property string hash
    property string units: "binary"
    property var props: ({})
    property var files: []
    property var torrent: null
    // File rows awaiting the filePrio response; keyed by file index.
    property var pendingFiles: ({})
    // File tree state mirrors the dialog; the model is only rebuilt when the
    // torrent or its file structure changes, so 3-second refreshes keep
    // loader delegates (and their animations) alive.
    property var nodes: ({})
    property var roots: []
    property var expandedMap: ({})
    property string _treeHash: ""
    property int _treeCount: -1
    property int expandedRevision: 0
    property int filesRevision: 0
    property bool _propsInFlight: false
    property bool _filesInFlight: false
    property int _propsSeq: 0
    property int _filesSeq: 0

    radius: Tokens.rounding.large
    color: "transparent"
    clip: true

    function setPending(ids, on) {
        const next = Object.assign({}, root.pendingFiles);
        for (const id of ids) {
            if (on)
                next[id] = true;
            else
                delete next[id];
        }
        root.pendingFiles = next;
    }

    function setFilePending(index, on) {
        root.setPending([index], on);
    }

    function acceptFiles(f) {
        root.files = f;
        const count = f.length;
        if (root.hash !== root._treeHash || count !== root._treeCount) {
            const built = FileTree.build(f);
            root.nodes = built.nodes;
            root.roots = built.roots;
            root.expandedMap = FileTree.defaultExpanded(built.nodes);
            root._treeHash = root.hash;
            root._treeCount = count;
            root.expandedRevision++;
            root.rebuildRows();
        }
        root.filesRevision++;
    }

    function rebuildRows() {
        const rows = FileTree.collectVisible(root.roots, root.nodes, root.expandedMap);
        fileTree.clear();
        for (let i = 0; i < rows.length; i++)
            fileTree.append(rows[i]);
    }

    function isExpanded(node) {
        // Read the revision so bindings track the in-place map update.
        const revision = root.expandedRevision;
        return revision >= 0 && root.expandedMap[node.key] === true;
    }

    function toggleExpanded(key) {
        const node = root.nodes[key];
        if (!node || node.kind !== "folder")
            return;
        let index = -1;
        for (let i = 0; i < fileTree.count; i++)
            if (fileTree.get(i).nodeKey === key) {
                index = i;
                break;
            }
        if (index < 0)
            return;
        if (root.isExpanded(node)) {
            root.expandedMap[key] = false;
            root.expandedRevision++;
            let end = index + 1;
            while (end < fileTree.count) {
                const child = root.nodes[fileTree.get(end).nodeKey];
                if (!child || child.ancestors.indexOf(key) === -1)
                    break;
                end++;
            }
            if (end > index + 1)
                fileTree.remove(index + 1, end - index - 1);
        } else {
            root.expandedMap[key] = true;
            root.expandedRevision++;
            const rows = FileTree.collectVisible(node.children, root.nodes, root.expandedMap);
            for (let i = 0; i < rows.length; i++)
                fileTree.insert(index + 1 + i, rows[i]);
        }
    }

    function checkState(key) {
        const revision = root.filesRevision;
        const node = root.nodes[key];
        if (!node || revision < 0)
            return "none";
        if (node.kind === "file") {
            const f = root.files[node.fileId];
            return f && f.priority !== 0 ? "all" : "none";
        }
        if (node.fileIds.length === 0)
            return "none";
        let selected = 0;
        for (const id of node.fileIds) {
            const f = root.files[id];
            if (f && f.priority !== 0)
                selected++;
        }
        if (selected === 0)
            return "none";
        return selected === node.fileIds.length ? "all" : "partial";
    }

    function fileLoading(id) {
        const revision = root.filesRevision;
        const f = root.files[id];
        if (!f || revision < 0)
            return false;
        return root.pendingFiles[id] === true || (f.priority !== 0 && f.progress < 1);
    }

    function folderLoading(node) {
        if (!node || node.kind !== "folder")
            return false;
        for (const id of node.fileIds)
            if (root.fileLoading(id))
                return true;
        return false;
    }

    function toggleFile(index) {
        if (root.pendingFiles[index] === true)
            return;
        const f = root.files[index];
        if (!f)
            return;
        const target = f.priority === 0 ? 1 : 0;
        root.setFilePending(index, true);
        root.engine.setFilePriority(root.hash, [index], target, () => root.refresh());
    }

    function toggleFolder(key) {
        const node = root.nodes[key];
        if (!node || node.kind !== "folder" || node.fileIds.length === 0)
            return;
        if (node.fileIds.some(id => root.pendingFiles[id] === true))
            return;
        const target = root.checkState(key) === "all" ? 0 : 1;
        root.setPending(node.fileIds, true);
        root.engine.setFilePriority(root.hash, node.fileIds, target, () => root.refresh());
    }

    function refresh() {
        if (root.hash === "" || !root.engine.running)
            return;
        root.torrent = root.engine.torrentByHash(root.hash);
        if (!root._propsInFlight) {
            root._propsInFlight = true;
            const hash = root.hash;
            const seq = root._propsSeq;
            root.engine.fetchProperties(hash, p => {
                if (root.hash !== hash || root._propsSeq !== seq)
                    return;
                root._propsInFlight = false;
                if (p)
                    root.props = p;
            });
        }
        if (!root._filesInFlight) {
            root._filesInFlight = true;
            const hash = root.hash;
            const seq = root._filesSeq;
            root.engine.fetchFiles(hash, f => {
                if (root.hash !== hash || root._filesSeq !== seq)
                    return;
                root._filesInFlight = false;
                if (!Array.isArray(f))
                    return;
                root.acceptFiles(f);
                // Fresh priorities arrived: pending rows have their answer.
                if (Object.keys(root.pendingFiles).length > 0)
                    root.pendingFiles = {};
            });
        }
    }

    onHashChanged: {
        root._propsSeq++;
        root._filesSeq++;
        root._propsInFlight = false;
        root._filesInFlight = false;
        root.files = [];
        root.nodes = {};
        root.roots = [];
        root.expandedMap = {};
        root._treeHash = "";
        root._treeCount = -1;
        root.pendingFiles = {};
        root.expandedRevision++;
        root.filesRevision++;
        root.refresh();
    }

    Timer {
        interval: 3000
        repeat: true
        running: root.visible && root.hash !== ""
        onTriggered: root.refresh()
    }

    Column {
        anchors.centerIn: parent
        width: parent.width - Tokens.padding.large * 2
        spacing: Tokens.spacing.medium
        visible: root.hash === ""

        CsIcon {
            anchors.horizontalCenter: parent.horizontalCenter
            text: "download"
            color: root.palette.colours.onSurfaceVariant
            fontStyle: Tokens.font.icon.large
        }

        Text {
            width: parent.width
            text: I18n.t("detail.select")
            color: root.palette.colours.onSurface
            font: Tokens.font.title.small
            horizontalAlignment: Text.AlignHCenter
        }

        Text {
            width: parent.width
            text: I18n.t("detail.empty")
            color: root.palette.colours.onSurfaceVariant
            font: Tokens.font.body.small
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
        }
    }

    Column {
        anchors.fill: parent
        anchors.margins: Tokens.padding.large
        // The title is the panel's headline and sits close to the top edge,
        // like the Nexus page header.
        anchors.topMargin: Tokens.padding.small
        spacing: Tokens.spacing.medium
        visible: root.hash !== ""

        Column {
            width: parent.width
            spacing: Tokens.spacing.extraSmall

            Text {
                width: parent.width
                text: root.torrent ? root.torrent.name : (root.props.name || "")
                color: root.palette.colours.onSurface
                font: Tokens.font.title.large
                elide: Text.ElideRight
                wrapMode: Text.Wrap
                maximumLineCount: 2
            }

            Text {
                width: parent.width
                text: root.props.hash || root.hash
                color: root.palette.colours.onSurfaceVariant
                font: Tokens.font.label.small
                elide: Text.ElideMiddle
            }
        }

        // The list already shows the progress; keep its slot as plain spacing.
        Item {
            width: parent.width
            height: Tokens.padding.small
        }

        CsFadeFlickable {
            id: detailScroll

            width: parent.width
            height: parent.height - y - Tokens.spacing.medium
            topMargin: Tokens.padding.large
            bottomMargin: Tokens.padding.extraLarge
            contentHeight: details.implicitHeight

            Column {
                id: details

                width: parent.width
                spacing: Tokens.spacing.small

                Repeater {
                    model: [
                        {
                            titleKey: "detail.overview",
                            rows: [
                                ["detail.progress", root.torrent ? Format.percent(root.torrent.progress) : "—"],
                                ["detail.size", root.torrent ? Format.bytes(root.torrent.size, root.units, I18n.t) : "—"],
                                ["detail.downloaded", root.props.total_downloaded !== undefined ? Format.bytes(root.props.total_downloaded, root.units, I18n.t) : "—"],
                                ["detail.uploaded", root.props.total_uploaded !== undefined ? Format.bytes(root.props.total_uploaded, root.units, I18n.t) : "—"]
                            ]
                        },
                        {
                            titleKey: "detail.transfer",
                            rows: [
                                ["detail.speed", root.torrent ? `↓ ${Format.speed(root.torrent.dlspeed, root.units, I18n.t)} · ↑ ${Format.speed(root.torrent.upspeed, root.units, I18n.t)}` : "—"],
                                ["detail.remaining", root.torrent ? Format.eta(root.torrent.eta, I18n.t) : "—"],
                                ["detail.seedsPeers", root.torrent ? `${root.props.seeds ?? "-"} / ${root.props.peers ?? "-"} · ${I18n.t("detail.connected", root.torrent.num_seeds, root.torrent.num_leechs)}` : "—"]
                            ]
                        },
                        {
                            titleKey: "detail.storage",
                            rows: [
                                ["detail.directory", root.torrent ? root.torrent.save_path : "—"]
                            ]
                        }
                    ]

                    Column {
                        required property var modelData

                        width: details.width
                        spacing: Tokens.spacing.small

                        Text {
                            leftPadding: Tokens.padding.small
                            text: I18n.t(modelData.titleKey)
                            color: root.palette.colours.onSurfaceVariant
                            font: Tokens.font.label.medium
                        }

                        Rectangle {
                            width: parent.width
                            height: sectionRows.implicitHeight
                            radius: Tokens.rounding.large
                            color: root.palette.layer(root.palette.colours.surfaceContainerHigh, 0)

                            Column {
                                id: sectionRows

                                anchors.top: parent.top
                                width: parent.width

                                Repeater {
                                    id: sectionRowsRepeater

                                    model: modelData.rows

                                    delegate: Rectangle {
                                        id: infoRow

                                        required property var modelData
                                        required property int index

                                        readonly property bool actionable: infoRow.modelData[0] === "detail.directory" && root.torrent !== null
                                        readonly property bool first: infoRow.index === 0
                                        readonly property bool last: infoRow.index === sectionRowsRepeater.count - 1
                                        readonly property real outerCorner: Tokens.rounding.large
                                        readonly property real innerCorner: Tokens.rounding.small

                                        width: sectionRows.width
                                        height: infoTexts.implicitHeight + Tokens.padding.medium * 2
                                        topLeftRadius: infoRow.first ? infoRow.outerCorner : infoRow.innerCorner
                                        topRightRadius: infoRow.first ? infoRow.outerCorner : infoRow.innerCorner
                                        bottomLeftRadius: infoRow.last ? infoRow.outerCorner : infoRow.innerCorner
                                        bottomRightRadius: infoRow.last ? infoRow.outerCorner : infoRow.innerCorner
                                        color: infoRow.actionable && (infoMouse.pressed || infoMouse.containsMouse) ? root.palette.layer(root.palette.colours.surfaceContainerHighest, 0) : "transparent"

                                        Behavior on color {
                                            ColorAnimation {
                                                duration: Tokens.anim.durations.normal
                                            }
                                        }

                                        Row {
                                            id: infoTexts

                                            x: Tokens.padding.medium
                                            width: parent.width - Tokens.padding.medium * 2
                                            anchors.verticalCenter: parent.verticalCenter
                                            spacing: Tokens.spacing.small

                                            Text {
                                                width: parent.width * 0.4
                                                text: I18n.t(infoRow.modelData[0])
                                                color: root.palette.colours.onSurfaceVariant
                                                font: Tokens.font.label.small
                                                elide: Text.ElideRight
                                            }

                                            Text {
                                                width: parent.width * 0.6 - Tokens.spacing.small
                                                text: infoRow.modelData[1]
                                                color: root.palette.colours.onSurface
                                                font: Tokens.font.body.small
                                                horizontalAlignment: Text.AlignRight
                                                elide: Text.ElideMiddle
                                            }
                                        }

                                        MouseArea {
                                            id: infoMouse

                                            anchors.fill: parent
                                            enabled: infoRow.actionable
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: Quickshell.execDetached(["xdg-open", root.torrent.save_path])
                                        }

                                        Rectangle {
                                            anchors.bottom: parent.bottom
                                            anchors.left: parent.left
                                            anchors.leftMargin: Tokens.padding.medium
                                            width: parent.width - Tokens.padding.medium * 2
                                            height: 1
                                            visible: index < sectionRowsRepeater.count - 1
                                            color: root.palette.layer(root.palette.colours.outlineVariant, 1)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                Column {
                    width: details.width
                    spacing: Tokens.spacing.small

                    Text {
                        leftPadding: Tokens.padding.small
                        text: I18n.t("detail.files", root.files.length)
                        color: root.palette.colours.onSurfaceVariant
                        font: Tokens.font.label.medium
                    }

                    // Multi-select segmented tree: folders and nesting match
                    // the torrent files dialog; the loader takes the checkbox
                    // slot while a file or anything inside a folder downloads.
                    Column {
                        id: fileRows

                        width: parent.width
                        spacing: Tokens.spacing.extraSmall / 2
                        visible: root.files.length > 0

                        ListModel {
                            id: fileTree
                        }

                        Repeater {
                            model: fileTree

                            delegate: Rectangle {
                                id: fileRow

                                required property string nodeKey
                                required property string nodeLabel
                                required property string nodeKind
                                required property int nodeDepth
                                required property real nodeSize
                                required property int fileId
                                required property int index

                                readonly property var node: root.nodes[nodeKey] || null
                                readonly property bool isFolder: fileRow.nodeKind === "folder"
                                readonly property bool expanded: fileRow.isFolder && fileRow.node ? root.isExpanded(fileRow.node) : false
                                readonly property string checkState: root.checkState(fileRow.nodeKey)
                                readonly property bool loading: fileRow.isFolder ? root.folderLoading(fileRow.node) : root.fileLoading(fileRow.fileId)
                                readonly property bool selected: fileRow.checkState === "all"
                                readonly property bool skipped: !fileRow.isFolder && fileRow.checkState === "none"
                                readonly property real fileProgress: {
                                    const revision = root.filesRevision;
                                    const f = !fileRow.isFolder && revision >= 0 ? root.files[fileRow.fileId] : null;
                                    return f ? f.progress : 0;
                                }
                                readonly property bool first: fileRow.index === 0
                                readonly property bool last: fileRow.index === fileTree.count - 1
                                readonly property bool hovered: fileLayer.containsMouse || checkLayer.containsMouse
                                readonly property bool active: fileLayer.pressed || checkLayer.pressed
                                readonly property real corner: Tokens.rounding.extraSmall
                                readonly property real hoverCorner: Tokens.rounding.large
                                readonly property real outerCorner: Tokens.rounding.extraLarge

                                width: fileRows.width
                                height: fileColumn.implicitHeight + Tokens.padding.small * 2
                                topLeftRadius: fileRow.first ? fileRow.outerCorner : fileRow.active ? fileRow.outerCorner : fileRow.hovered ? fileRow.hoverCorner : fileRow.corner
                                topRightRadius: fileRow.first ? fileRow.outerCorner : fileRow.active ? fileRow.outerCorner : fileRow.hovered ? fileRow.hoverCorner : fileRow.corner
                                bottomLeftRadius: fileRow.last ? fileRow.outerCorner : fileRow.active ? fileRow.outerCorner : fileRow.hovered ? fileRow.hoverCorner : fileRow.corner
                                bottomRightRadius: fileRow.last ? fileRow.outerCorner : fileRow.active ? fileRow.outerCorner : fileRow.hovered ? fileRow.hoverCorner : fileRow.corner
                                color: fileRow.selected ? root.palette.layer(root.palette.colours.secondaryContainer, 0) : fileRow.hovered || fileRow.active ? root.palette.layer(root.palette.colours.surfaceContainerHighest, 0) : root.palette.layer(root.palette.colours.surfaceContainerHigh, 0)

                                Behavior on topLeftRadius {
                                    NumberAnimation {
                                        duration: Tokens.anim.durations.expressiveFastSpatial
                                        easing: Tokens.anim.expressiveFastSpatial
                                    }
                                }

                                Behavior on topRightRadius {
                                    NumberAnimation {
                                        duration: Tokens.anim.durations.expressiveFastSpatial
                                        easing: Tokens.anim.expressiveFastSpatial
                                    }
                                }

                                Behavior on bottomLeftRadius {
                                    NumberAnimation {
                                        duration: Tokens.anim.durations.expressiveFastSpatial
                                        easing: Tokens.anim.expressiveFastSpatial
                                    }
                                }

                                Behavior on bottomRightRadius {
                                    NumberAnimation {
                                        duration: Tokens.anim.durations.expressiveFastSpatial
                                        easing: Tokens.anim.expressiveFastSpatial
                                    }
                                }

                                Behavior on color {
                                    ColorAnimation {
                                        duration: Tokens.anim.durations.normal
                                        easing: Tokens.anim.standard
                                    }
                                }

                                CsStateLayer {
                                    id: fileLayer

                                    anchors.fill: parent
                                    shapeMorph: true
                                    radius: fileRow.corner
                                    topLeftRadius: fileRow.topLeftRadius
                                    topRightRadius: fileRow.topRightRadius
                                    bottomLeftRadius: fileRow.bottomLeftRadius
                                    bottomRightRadius: fileRow.bottomRightRadius
                                    color: fileRow.selected ? root.palette.colours.onSecondaryContainer : root.palette.colours.onSurface
                                    stateOpacity: 0
                                    onClicked: {
                                        if (fileRow.isFolder)
                                            root.toggleExpanded(fileRow.nodeKey);
                                        else
                                            root.toggleFile(fileRow.fileId);
                                    }
                                }

                                Item {
                                    id: checkArea

                                    x: Tokens.padding.medium + fileRow.nodeDepth * Tokens.padding.large
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: Tokens.font.icon.medium.pointSize
                                    height: width

                                    CsStateLayer {
                                        id: checkLayer

                                        anchors.fill: parent
                                        radius: Tokens.rounding.full
                                        shapeMorph: true
                                        color: fileRow.selected ? root.palette.colours.onSecondaryContainer : fileRow.skipped ? root.palette.colours.onSurfaceVariant : root.palette.colours.primary
                                        onClicked: {
                                            if (fileRow.isFolder)
                                                root.toggleFolder(fileRow.nodeKey);
                                            else
                                                root.toggleFile(fileRow.fileId);
                                        }
                                    }

                                    CsIcon {
                                        id: checkIcon

                                        anchors.centerIn: parent
                                        visible: !fileRow.loading
                                        text: fileRow.checkState === "all" ? "check_box" : fileRow.checkState === "partial" ? "indeterminate_check_box" : "check_box_outline_blank"
                                        color: fileRow.selected ? root.palette.colours.onSecondaryContainer : fileRow.skipped ? root.palette.colours.onSurfaceVariant : root.palette.colours.primary

                                        onTextChanged: checkPop.restart()

                                        NumberAnimation {
                                            id: checkPop

                                            target: checkIcon
                                            property: "scale"
                                            from: 0.8
                                            to: 1
                                            duration: Tokens.anim.durations.expressiveFastSpatial
                                            easing: Tokens.anim.expressiveFastSpatial
                                        }
                                    }

                                    CsLoadingIndicator {
                                        anchors.centerIn: parent
                                        visible: fileRow.loading
                                        implicitSize: Tokens.font.icon.medium.pointSize
                                        color: fileRow.selected ? root.palette.colours.onSecondaryContainer : root.palette.colours.primary
                                    }
                                }

                                Item {
                                    id: folderIcon

                                    visible: fileRow.isFolder
                                    anchors.left: checkArea.right
                                    anchors.leftMargin: Tokens.spacing.small
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: closedFolder.implicitWidth
                                    height: closedFolder.implicitHeight

                                    CsIcon {
                                        id: closedFolder

                                        anchors.centerIn: parent
                                        text: "folder"
                                        color: fileRow.selected ? root.palette.colours.onSecondaryContainer : root.palette.colours.onSurfaceVariant
                                        opacity: fileRow.expanded ? 0 : 1
                                        scale: fileRow.expanded ? 0.8 : 1
                                        transformOrigin: Item.Center

                                        Behavior on opacity {
                                            NumberAnimation {
                                                duration: Tokens.anim.durations.expressiveFastEffects
                                                easing: Tokens.anim.standard
                                            }
                                        }

                                        Behavior on scale {
                                            NumberAnimation {
                                                duration: Tokens.anim.durations.expressiveFastSpatial
                                                easing: Tokens.anim.expressiveFastSpatial
                                            }
                                        }
                                    }

                                    CsIcon {
                                        id: openFolder

                                        anchors.centerIn: parent
                                        text: "folder_open"
                                        color: fileRow.selected ? root.palette.colours.onSecondaryContainer : root.palette.colours.onSurfaceVariant
                                        opacity: fileRow.expanded ? 1 : 0
                                        scale: fileRow.expanded ? 1 : 0.8
                                        transformOrigin: Item.Center

                                        Behavior on opacity {
                                            NumberAnimation {
                                                duration: Tokens.anim.durations.expressiveFastEffects
                                                easing: Tokens.anim.standard
                                            }
                                        }

                                        Behavior on scale {
                                            NumberAnimation {
                                                duration: Tokens.anim.durations.expressiveFastSpatial
                                                easing: Tokens.anim.expressiveFastSpatial
                                            }
                                        }
                                    }
                                }

                                Column {
                                    id: fileColumn

                                    anchors.left: fileRow.isFolder ? folderIcon.right : checkArea.right
                                    anchors.leftMargin: Tokens.spacing.small
                                    anchors.right: parent.right
                                    anchors.rightMargin: Tokens.padding.medium
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: Tokens.spacing.extraSmall / 2

                                    Text {
                                        width: parent.width
                                        text: fileRow.nodeLabel
                                        color: fileRow.selected ? root.palette.colours.onSecondaryContainer : fileRow.skipped ? root.palette.colours.onSurfaceVariant : root.palette.colours.onSurface
                                        font: fileRow.isFolder ? Tokens.font.label.medium : Tokens.font.body.small
                                        elide: Text.ElideMiddle
                                    }

                                    Text {
                                        text: fileRow.isFolder ? Format.bytes(fileRow.nodeSize, root.units, I18n.t) : `${Format.bytes(fileRow.nodeSize, root.units, I18n.t)} · ${Format.percent(fileRow.fileProgress)}`
                                        color: fileRow.selected ? root.palette.colours.onSecondaryContainer : root.palette.colours.onSurfaceVariant
                                        font: Tokens.font.label.small
                                    }
                                }
                            }
                        }
                    }
                }

                Item {
                    width: 1
                    height: Tokens.padding.medium
                }
            }
        }
    }
}
