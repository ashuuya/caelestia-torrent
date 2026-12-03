// SPDX-License-Identifier: GPL-3.0-or-later
//
// Files of a freshly added torrent: choose what to download before it starts.
// The torrent is added stopped, so nothing is written until this is confirmed.

import QtQuick
import Caelestia.Config
import "i18n"

CsDialog {
    id: root

    required property var engine

    property string hash: ""
    property var files: []
    // Checked means "download". Folders carry the ids of their children.
    property var checked: ({})
    property var rows: []

    title: I18n.t("files.title")

    function load(h, name, list) {
        root.hash = h;
        root.files = list;
        root.title = name !== "" ? name : I18n.t("files.title");
        const state = {};
        for (let i = 0; i < list.length; i++)
            state[i] = true;
        root.checked = state;
        root.rows = root.buildRows(list);
        root.open = true;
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

    // Cancel drops the torrent that was added stopped for this dialog.
    function cancel() {
        root.engine.remove(root.hash, false);
        root.open = false;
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
    }

    Column {
        width: parent.width
        spacing: Tokens.spacing.medium

        Flickable {
            width: parent.width
            height: Math.min(fileList.implicitHeight, Tokens.font.body.medium.pointSize * 22)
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
                onClicked: root.finish()
            }

            CsButton {
                text: I18n.t("common.cancel")
                onClicked: root.cancel()
            }
        }
    }
}
