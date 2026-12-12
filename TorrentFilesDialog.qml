// SPDX-License-Identifier: GPL-3.0-or-later
//
// Files of a freshly added torrent: choose what to download before it starts.
// The dialog opens at once; a magnet has no file list until the metadata is
// in, so the list area shows the contained loading indicator meanwhile.

import QtQuick
import Caelestia.Config
import "i18n"

CsDialog {
    id: root

    required property var engine

    property string hash: ""
    property var files: []
    // True while the metadata (and with it the file list) is still on its way.
    property bool loading: false
    // Checked means "download". Folders carry the ids of their children.
    property var checked: ({})
    property var rows: []

    title: I18n.t("files.title")

    readonly property real listHeight: Tokens.font.body.medium.pointSize * 22

    // files === null: the torrent is added, the list is not known yet.
    function load(h, name, list) {
        root.hash = h;
        root.title = name !== "" ? name : I18n.t("files.title");
        root.open = true;
        if (!list) {
            root.loading = true;
            root.files = [];
            root.checked = {};
            root.rows = [];
            return;
        }
        root.loading = false;
        root.files = list;
        const state = {};
        for (let i = 0; i < list.length; i++)
            state[i] = true;
        root.checked = state;
        root.rows = root.buildRows(list);
    }

    function buildRows(list) {
        const rows = [];
        const folders = {};
        for (let i = 0; i < list.length; i++) {
            const name = list[i].name;
            const slash = name.indexOf("/");
            if (slash > 0) {
                const dir = name.slice(0, slash);
                if (folders[dir] === undefined) {
                    folders[dir] = {kind: "folder", label: dir, ids: []};
                    rows.push(folders[dir]);
                }
                folders[dir].ids.push(i);
                rows.push({kind: "file", label: name.slice(slash + 1), ids: [i], nested: true});
            } else {
                rows.push({kind: "file", label: name, ids: [i], nested: false});
            }
        }
        return rows;
    }

    function isChecked(row) {
        for (const id of row.ids)
            if (!root.checked[id])
                return false;
        return true;
    }

    function toggle(row) {
        const next = Object.assign({}, root.checked);
        const on = !root.isChecked(row);
        for (const id of row.ids)
            next[id] = on;
        root.checked = next;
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
        const skipped = [];
        for (let i = 0; i < root.files.length; i++)
            if (!root.checked[i])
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

    Column {
        width: parent.width
        spacing: Tokens.spacing.medium

        Item {
            width: parent.width
            height: root.listHeight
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

        Flickable {
            width: parent.width
            height: Math.min(fileList.implicitHeight, root.listHeight)
            visible: !root.loading
            contentHeight: fileList.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds

            Column {
                id: fileList

                width: parent.width

                Repeater {
                    model: root.rows

                    delegate: Rectangle {
                        id: fileRow

                        required property var modelData

                        width: fileList.width
                        height: rowContent.implicitHeight + Tokens.padding.small * 2
                        readonly property bool held: fileMouse.pressed
                        radius: hover.hovered || fileRow.held ? Tokens.rounding.large : Tokens.rounding.small
                        color: hover.hovered || fileRow.held ? root.palette.layer(root.palette.colours.surfaceContainerHigh, 1) : "transparent"

                        Behavior on radius {
                            NumberAnimation {
                                duration: Tokens.anim.durations.expressiveFastEffects
                                easing: Tokens.anim.standard
                            }
                        }

                        HoverHandler {
                            id: hover
                        }

                        Row {
                            id: rowContent

                            anchors.verticalCenter: parent.verticalCenter
                            x: Tokens.padding.small + (fileRow.modelData.nested ? Tokens.padding.large : 0)
                            width: parent.width - x - Tokens.padding.small
                            spacing: Tokens.spacing.small

                            CsIcon {
                                anchors.verticalCenter: parent.verticalCenter
                                text: fileRow.modelData.kind === "folder" ? "folder" : root.isChecked(fileRow.modelData) ? "check_box" : "check_box_outline_blank"
                                color: root.palette.colours.onSurfaceVariant
                            }

                            Text {
                                width: parent.width - parent.spacing - Tokens.font.icon.medium.pointSize
                                text: fileRow.modelData.label
                                color: root.isChecked(fileRow.modelData) ? root.palette.colours.onSurface : root.palette.colours.onSurfaceVariant
                                font: fileRow.modelData.kind === "folder" ? Tokens.font.label.medium : Tokens.font.body.small
                                elide: Text.ElideMiddle
                            }
                        }

                        MouseArea {
                            id: fileMouse

                            anchors.fill: parent
                            onClicked: root.toggle(fileRow.modelData)
                        }
                    }
                }
            }
        }

        Row {
            width: parent.width
            spacing: Tokens.spacing.small
            layoutDirection: Qt.RightToLeft

            CsButton {
                text: I18n.t("files.downloadSelected")
                primary: true
                enabled: !root.loading
                onClicked: root.finish()
            }

            CsButton {
                text: I18n.t("common.cancel")
                onClicked: root.cancel()
            }
        }
    }
}
