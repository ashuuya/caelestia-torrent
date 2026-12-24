// SPDX-License-Identifier: GPL-3.0-or-later
//
// Files of a freshly added torrent: choose what to download before it starts.
// The dialog opens at once; a magnet has no file list until the metadata is
// in, so the list area shows the contained loading indicator meanwhile.

import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import "i18n"
import "js/Format.js" as Format

CsDialog {
    id: root

    required property var engine

    property string hash: ""
    property var files: []
    // True while the metadata (and with it the file list) is still on its way.
    property bool loading: false
    // Tree nodes keyed by "d:<path>" and "f:<api index>". Geometry and
    // counters live here so delegates only read derived state.
    property var nodes: ({})
    property var roots: []
    property var checkedMap: ({})
    property var folderCounts: ({})
    property var expandedMap: ({})
    property int selectedCount: 0
    // Mutated maps below bump a revision so bindings re-read them.
    property int checkRevision: 0
    property int expandedRevision: 0

    title: I18n.t("files.title")
    cardWidth: Math.max(800, root.width * 0.8)
    cardHeight: Math.max(500, root.height * 0.8)
    fillBody: true

    // files === null: the torrent is added, the list is not known yet.
    function load(h, name, list) {
        root.hash = h;
        root.title = name !== "" ? name : I18n.t("files.title");
        root.open = true;
        visibleModel.clear();
        root.nodes = {};
        root.roots = [];
        root.checkedMap = {};
        root.folderCounts = {};
        root.expandedMap = {};
        root.selectedCount = 0;
        root.checkRevision++;
        root.expandedRevision++;
        listView.currentIndex = -1;
        if (!list) {
            root.loading = true;
            root.files = [];
            return;
        }
        root.loading = false;
        root.files = list;

        const built = root.buildTree(list);
        root.nodes = built.nodes;
        root.roots = built.roots;
        for (let i = 0; i < list.length; i++)
            root.checkedMap[i] = true;
        root.selectedCount = list.length;
        for (const key in root.nodes) {
            const node = root.nodes[key];
            if (node.kind === "folder") {
                root.folderCounts[key] = node.fileIds.length;
                // On open only the first nesting level is unfolded.
                root.expandedMap[key] = node.ancestors.length === 0;
            }
        }
        root.checkRevision++;

        const rows = [];
        root.collectVisible(root.roots, rows);
        if (rows.length > 0)
            visibleModel.append(rows);
        listView.currentIndex = rows.length > 0 ? 0 : -1;
        Qt.callLater(() => {
            if (!root.open || root.loading)
                return;
            listView.forceActiveFocus();
            listView.positionViewAtBeginning();
        });
    }

    function buildTree(list) {
        const nodes = {};
        const roots = [];
        for (let i = 0; i < list.length; i++) {
            const name = String(list[i].name || "");
            const parts = name.split("/");
            const pieces = [];
            for (let p = 0; p < parts.length; p++)
                if (parts[p] !== "")
                    pieces.push(parts[p]);
            if (pieces.length === 0)
                continue;

            let parent = null;
            const ancestors = [];
            let path = "";
            for (let p = 0; p < pieces.length - 1; p++) {
                path = path !== "" ? path + "/" + pieces[p] : pieces[p];
                const key = "d:" + path;
                let folder = nodes[key];
                if (!folder) {
                    folder = {
                        kind: "folder",
                        key: key,
                        label: pieces[p],
                        children: [],
                        fileIds: [],
                        size: 0,
                        ancestors: ancestors.slice(),
                        parentKey: parent ? parent.key : ""
                    };
                    nodes[key] = folder;
                    if (parent)
                        parent.children.push(folder);
                    else
                        roots.push(folder);
                }
                parent = folder;
                ancestors.push(key);
            }

            const size = Number(list[i].size) || 0;
            const fileNode = {
                kind: "file",
                key: "f:" + i,
                label: pieces[pieces.length - 1],
                fileId: i,
                size: size,
                ancestors: ancestors.slice(),
                parentKey: parent ? parent.key : ""
            };
            nodes[fileNode.key] = fileNode;
            if (parent)
                parent.children.push(fileNode);
            else
                roots.push(fileNode);
            for (const folderKey of ancestors) {
                const folder = nodes[folderKey];
                folder.fileIds.push(i);
                folder.size += size;
            }
        }
        return { nodes: nodes, roots: roots };
    }

    function isExpanded(node) {
        // Read the revision so bindings track the in-place map update.
        const revision = root.expandedRevision;
        return revision >= 0 && root.expandedMap[node.key] === true;
    }

    function collectVisible(list, out) {
        for (let i = 0; i < list.length; i++) {
            const node = list[i];
            out.push({
                nodeKey: node.key,
                nodeLabel: node.label,
                nodeKind: node.kind,
                nodeDepth: node.ancestors.length,
                nodeSize: node.size
            });
            if (node.kind === "folder" && root.isExpanded(node))
                root.collectVisible(node.children, out);
        }
    }

    function checkState(key) {
        const revision = root.checkRevision;
        const node = root.nodes[key];
        if (!node)
            return "none";
        if (node.kind === "file")
            return revision >= 0 && root.checkedMap[node.fileId] === true ? "all" : "none";
        const count = root.folderCounts[key] || 0;
        if (count <= 0)
            return "none";
        if (count >= node.fileIds.length)
            return "all";
        return "partial";
    }

    function visibleIndex(key) {
        for (let i = 0; i < visibleModel.count; i++)
            if (visibleModel.get(i).nodeKey === key)
                return i;
        return -1;
    }

    function toggleExpanded(key, rowIndex) {
        const node = root.nodes[key];
        if (!node || node.kind !== "folder")
            return;
        const index = rowIndex !== undefined ? rowIndex : root.visibleIndex(key);
        if (index < 0)
            return;
        if (root.isExpanded(node)) {
            root.expandedMap[key] = false;
            root.expandedRevision++;
            let end = index + 1;
            const count = visibleModel.count;
            while (end < count) {
                const row = visibleModel.get(end);
                const child = root.nodes[row.nodeKey];
                if (!child || child.ancestors.indexOf(key) === -1)
                    break;
                end++;
            }
            if (end > index + 1)
                visibleModel.remove(index + 1, end - index - 1);
        } else {
            root.expandedMap[key] = true;
            root.expandedRevision++;
            const rows = [];
            root.collectVisible(node.children, rows);
            if (rows.length > 0)
                visibleModel.insert(index + 1, rows);
        }
    }

    function toggleNode(key) {
        const node = root.nodes[key];
        if (!node)
            return;
        if (node.kind === "file") {
            const current = root.checkedMap[node.fileId] === true;
            const next = !current;
            root.checkedMap[node.fileId] = next;
            const delta = next ? 1 : -1;
            for (const ancestor of node.ancestors)
                root.folderCounts[ancestor] = (root.folderCounts[ancestor] || 0) + delta;
            root.selectedCount += delta;
            root.checkRevision++;
            return;
        }
        const nextOn = root.checkState(key) !== "all";
        const oldCount = root.folderCounts[key] || 0;
        const newCount = nextOn ? node.fileIds.length : 0;
        for (const id of node.fileIds)
            root.checkedMap[id] = nextOn;
        // A folder toggle sets every descendant folder's counter too.
        for (const child of node.children)
            if (child.kind === "folder")
                root.setSubtreeCounts(child, nextOn);
        if (oldCount === newCount)
            return;
        root.folderCounts[key] = newCount;
        const delta = newCount - oldCount;
        for (const ancestor of node.ancestors)
            root.folderCounts[ancestor] = (root.folderCounts[ancestor] || 0) + delta;
        root.selectedCount += delta;
        root.checkRevision++;
    }

    function setSubtreeCounts(folder, on) {
        root.folderCounts[folder.key] = on ? folder.fileIds.length : 0;
        for (const child of folder.children)
            if (child.kind === "folder")
                root.setSubtreeCounts(child, on);
    }

    function currentRow() {
        const index = listView.currentIndex;
        if (index < 0 || index >= visibleModel.count)
            return null;
        return visibleModel.get(index);
    }

    function moveCurrent(index) {
        const count = visibleModel.count;
        if (count === 0)
            return;
        const next = Math.max(0, Math.min(count - 1, index));
        listView.currentIndex = next;
        listView.positionViewAtIndex(next, ListView.Contain);
    }

    // Cancel (or the close button, or a click on the backdrop) drops the
    // torrent that was added for this dialog.
    function cancel() {
        root.engine.remove(root.hash, false);
        root.open = false;
        // After the dialog is closed: the next queued torrent opens its own.
        root.engine.chooseFinished(root.hash);
    }

    function finish() {
        if (root.loading || root.selectedCount === 0)
            return;
        const skipped = [];
        for (let i = 0; i < root.files.length; i++)
            if (root.checkedMap[i] !== true)
                skipped.push(i);
        if (skipped.length > 0)
            root.engine.setFilePriority(root.hash, skipped, 0);
        root.engine.torrentAction(root.hash, "start", "resume");
        root.open = false;
        root.engine.chooseFinished(root.hash);
    }

    // The dialog is dismissed by the close button or the backdrop too, and
    // that must not leave the torrent behind without a way to pick files.
    onClosed: root.cancel()

    ListModel {
        id: visibleModel
    }

    ColumnLayout {
        width: parent.width
        height: parent.height
        spacing: Tokens.spacing.medium

        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true
            visible: root.loading

            Column {
                anchors.centerIn: parent
                spacing: Tokens.spacing.medium

                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    implicitWidth: spinner.implicitSize + Tokens.padding.large * 2
                    implicitHeight: spinner.implicitSize + Tokens.padding.large * 2
                    radius: Tokens.rounding.full
                    color: root.palette.colours.primaryContainer

                    CsLoadingIndicator {
                        id: spinner

                        anchors.centerIn: parent
                        implicitSize: Math.round(Tokens.font.icon.large.pointSize * 1.5)
                        color: root.palette.colours.onPrimaryContainer
                    }
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: I18n.t("files.fetching")
                    color: root.palette.colours.onSurfaceVariant
                    font: Tokens.font.body.medium
                }
            }
        }

        CsFadeListView {
            id: listView

            visible: !root.loading
            Layout.fillWidth: true
            Layout.fillHeight: true
            model: visibleModel
            spacing: Tokens.spacing.extraSmall / 2
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            focus: root.open && !root.loading
            activeFocusOnTab: root.open && !root.loading

            // Only the visible rows exist as delegates. Collapsing removes
            // rows at once and lets the displaced rows slide, so rapid
            // toggles never leave stale animated items behind.
            add: Transition {
                NumberAnimation {
                    property: "opacity"
                    from: 0
                    to: 1
                    duration: Tokens.anim.durations.expressiveFastEffects
                    easing: Tokens.anim.standard
                }
                NumberAnimation {
                    property: "scale"
                    from: 0.96
                    to: 1
                    duration: Tokens.anim.durations.expressiveDefaultSpatial
                    easing: Tokens.anim.expressiveDefaultSpatial
                }
            }

            displaced: Transition {
                NumberAnimation {
                    property: "y"
                    duration: Tokens.anim.durations.expressiveDefaultSpatial
                    easing: Tokens.anim.expressiveDefaultSpatial
                }
            }

            Keys.onPressed: (event) => {
                if (root.loading || visibleModel.count === 0)
                    return;
                const row = root.currentRow();
                const node = row ? root.nodes[row.nodeKey] : null;
                let handled = true;
                if (event.key === Qt.Key_Up) {
                    root.moveCurrent(listView.currentIndex - 1);
                } else if (event.key === Qt.Key_Down) {
                    root.moveCurrent(listView.currentIndex + 1);
                } else if (event.key === Qt.Key_Home) {
                    root.moveCurrent(0);
                } else if (event.key === Qt.Key_End) {
                    root.moveCurrent(visibleModel.count - 1);
                } else if (event.key === Qt.Key_Right) {
                    if (node && node.kind === "folder") {
                        if (!root.isExpanded(node)) {
                            root.toggleExpanded(node.key, listView.currentIndex);
                        } else if (listView.currentIndex + 1 < visibleModel.count) {
                            const childRow = visibleModel.get(listView.currentIndex + 1);
                            const child = root.nodes[childRow.nodeKey];
                            if (child && child.parentKey === node.key)
                                root.moveCurrent(listView.currentIndex + 1);
                        }
                    }
                } else if (event.key === Qt.Key_Left) {
                    if (node) {
                        if (node.kind === "folder" && root.isExpanded(node)) {
                            root.toggleExpanded(node.key, listView.currentIndex);
                        } else if (node.parentKey !== "") {
                            const parentIndex = root.visibleIndex(node.parentKey);
                            if (parentIndex >= 0)
                                root.moveCurrent(parentIndex);
                        }
                    }
                } else if (event.key === Qt.Key_Space || event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                    if (node)
                        root.toggleNode(node.key);
                } else {
                    handled = false;
                }
                if (handled)
                    event.accepted = true;
            }

            delegate: Item {
                id: row

                required property string nodeKey
                required property string nodeLabel
                required property string nodeKind
                required property int nodeDepth
                required property real nodeSize
                required property int index

                readonly property var node: root.nodes[nodeKey] || null
                readonly property bool isFolder: row.nodeKind === "folder"
                readonly property bool expanded: row.node ? root.isExpanded(row.node) : false
                readonly property string checkState: root.checkState(row.nodeKey)
                readonly property bool focused: listView.activeFocus && listView.currentIndex === row.index
                readonly property real indent: row.nodeDepth * Tokens.padding.large
                readonly property real checkSize: Math.max(Tokens.padding.large * 3, Tokens.font.icon.medium.pointSize + Tokens.padding.medium * 2)
                readonly property bool hovered: rowLayer.containsMouse || checkLayer.containsMouse
                readonly property bool active: row.focused || (row.isFolder && rowLayer.pressed)
                // Connected list: outer corners of the group stay deep; hover
                // is an intermediate morph and the active row is a full pill.
                property real topLeftRadius: row.index === 0 ? Tokens.rounding.extraLarge : row.active ? Tokens.rounding.extraLarge : row.hovered ? Tokens.rounding.large : Tokens.rounding.extraSmall
                property real topRightRadius: row.index === 0 ? Tokens.rounding.extraLarge : row.active ? Tokens.rounding.extraLarge : row.hovered ? Tokens.rounding.large : Tokens.rounding.extraSmall
                property real bottomLeftRadius: row.index === visibleModel.count - 1 ? Tokens.rounding.extraLarge : row.active ? Tokens.rounding.extraLarge : row.hovered ? Tokens.rounding.large : Tokens.rounding.extraSmall
                property real bottomRightRadius: row.index === visibleModel.count - 1 ? Tokens.rounding.extraLarge : row.active ? Tokens.rounding.extraLarge : row.hovered ? Tokens.rounding.large : Tokens.rounding.extraSmall

                width: listView.width
                height: Tokens.font.icon.medium.pointSize + Tokens.padding.medium * 2
                transformOrigin: Item.Center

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

                // Segmented MD3 Expressive row: a visible rounded container in
                // rest, morphing to a deep pill on hover, press and focus.
                Rectangle {
                    id: rowSurface

                    anchors.fill: parent
                    topLeftRadius: row.topLeftRadius
                    topRightRadius: row.topRightRadius
                    bottomLeftRadius: row.bottomLeftRadius
                    bottomRightRadius: row.bottomRightRadius
                    color: root.palette.layer(root.palette.colours.surfaceContainerHighest, 0)
                }

                CsStateLayer {
                    id: rowLayer

                    anchors.fill: parent
                    // Files are not activated by the row itself; only the
                    // hover tint belongs to them.
                    interactive: row.isFolder
                    shapeMorph: row.isFolder
                    radius: row.topLeftRadius
                    topLeftRadius: row.topLeftRadius
                    topRightRadius: row.topRightRadius
                    bottomLeftRadius: row.bottomLeftRadius
                    bottomRightRadius: row.bottomRightRadius
                    color: root.palette.colours.onSurface
                    onClicked: {
                        if (!row.isFolder)
                            return;
                        listView.forceActiveFocus();
                        listView.currentIndex = row.index;
                        root.toggleExpanded(row.nodeKey, row.index);
                    }
                }

                Item {
                    id: checkArea

                    x: Tokens.padding.small + row.indent
                    anchors.verticalCenter: parent.verticalCenter
                    width: row.checkSize
                    height: row.checkSize

                    CsStateLayer {
                        id: checkLayer

                        anchors.fill: parent
                        radius: Tokens.rounding.full
                        shapeMorph: true
                        color: row.checkState === "none" ? root.palette.colours.onSurfaceVariant : root.palette.colours.primary
                        onClicked: {
                            listView.forceActiveFocus();
                            listView.currentIndex = row.index;
                            root.toggleNode(row.nodeKey);
                        }
                    }

                    CsIcon {
                        id: checkIcon

                        anchors.centerIn: parent
                        text: row.checkState === "all" ? "check_box" : row.checkState === "partial" ? "indeterminate_check_box" : "check_box_outline_blank"
                        color: row.checkState === "none" ? root.palette.colours.onSurfaceVariant : root.palette.colours.primary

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

                        Behavior on color {
                            ColorAnimation {
                                duration: Tokens.anim.durations.expressiveFastEffects
                                easing: Tokens.anim.standard
                            }
                        }
                    }
                }

                Item {
                    id: nameArea

                    anchors.left: checkArea.right
                    anchors.leftMargin: Tokens.spacing.small
                    anchors.right: sizeText.left
                    anchors.rightMargin: Tokens.spacing.medium
                    anchors.verticalCenter: parent.verticalCenter
                    height: Math.max(folderIcon.implicitHeight, nameText.implicitHeight)

                    Item {
                        id: folderIcon

                        visible: row.isFolder
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        width: closedFolder.implicitWidth
                        height: closedFolder.implicitHeight
                        opacity: row.checkState === "none" ? 0.65 : 1

                        Behavior on opacity {
                            NumberAnimation {
                                duration: Tokens.anim.durations.expressiveFastEffects
                                easing: Tokens.anim.standard
                            }
                        }

                        CsIcon {
                            id: closedFolder

                            anchors.centerIn: parent
                            text: "folder"
                            color: root.palette.colours.onSurfaceVariant
                            opacity: row.expanded ? 0 : 1
                            scale: row.expanded ? 0.8 : 1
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
                            color: root.palette.colours.onSurfaceVariant
                            opacity: row.expanded ? 1 : 0
                            scale: row.expanded ? 1 : 0.8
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

                    Text {
                        id: nameText

                        anchors.left: row.isFolder ? folderIcon.right : parent.left
                        anchors.leftMargin: row.isFolder ? Tokens.spacing.small : 0
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        text: row.nodeLabel
                        color: row.checkState === "none" ? root.palette.colours.onSurfaceVariant : root.palette.colours.onSurface
                        font: row.isFolder ? Tokens.font.label.medium : Tokens.font.body.small
                        elide: Text.ElideMiddle

                        Behavior on color {
                            ColorAnimation {
                                duration: Tokens.anim.durations.expressiveFastEffects
                                easing: Tokens.anim.standard
                            }
                        }
                    }
                }

                Text {
                    id: sizeText

                    anchors.right: parent.right
                    anchors.rightMargin: Tokens.padding.medium
                    anchors.verticalCenter: parent.verticalCenter
                    text: Format.bytes(row.nodeSize)
                    color: root.palette.colours.onSurfaceVariant
                    font: Tokens.font.label.small
                    opacity: row.checkState === "none" ? 0.65 : 1

                    Behavior on opacity {
                        NumberAnimation {
                            duration: Tokens.anim.durations.expressiveFastEffects
                            easing: Tokens.anim.standard
                        }
                    }
                }

                Rectangle {
                    visible: opacity > 0
                    opacity: row.focused ? 1 : 0
                    anchors.fill: parent
                    topLeftRadius: row.topLeftRadius
                    topRightRadius: row.topRightRadius
                    bottomLeftRadius: row.bottomLeftRadius
                    bottomRightRadius: row.bottomRightRadius
                    color: "transparent"
                    border.color: root.palette.colours.primary
                    border.width: Tokens.padding.extraSmall / 2
                    z: 10

                    Behavior on opacity {
                        NumberAnimation {
                            duration: Tokens.anim.durations.normal
                            easing: Tokens.anim.standard
                        }
                    }
                }
            }
        }

        Row {
            Layout.fillWidth: true
            spacing: Tokens.spacing.small
            layoutDirection: Qt.RightToLeft

            CsButton {
                text: I18n.t("files.downloadSelected")
                primary: true
                enabled: !root.loading && root.selectedCount > 0
                onClicked: root.finish()
            }

            CsButton {
                text: I18n.t("common.cancel")
                onClicked: root.cancel()
            }
        }
    }
}
