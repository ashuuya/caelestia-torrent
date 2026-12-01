// SPDX-License-Identifier: GPL-3.0-or-later
//
// Minimal .torrent file chooser built on ls(1); no native dialog dependency.

import QtQuick
import Quickshell
import Quickshell.Io
import Caelestia.Config
import "extern/caelestia-palette" as CaelestiaPalette

CsDialog {
    id: root

    required property string startDir
    property string dir: root.startDir
    property var entries: []

    signal picked(string path)

    title: "Выбрать .torrent"

    function join(base, name) {
        return base.endsWith("/") ? base + name : `${base}/${name}`;
    }

    function parse(text) {
        const out = [];
        for (const raw of String(text).split("\n")) {
            const name = raw.trim();
            if (name === "")
                continue;
            if (name.endsWith("/"))
                out.push({ name: name.slice(0, -1), dir: true });
            else if (name.toLowerCase().endsWith(".torrent"))
                out.push({ name: name, dir: false });
        }
        root.entries = out;
    }

    onDirChanged: lister.running = true

    Process {
        id: lister
        command: ["ls", "-1p", "--", root.dir]
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: root.parse(text)
        }
    }

    Column {
        width: parent.width
        spacing: Tokens.spacing.small

        CsTextField {
            width: parent.width
            text: root.dir
            onAccepted: root.dir = text
        }

        Rectangle {
            width: parent.width
            height: Tokens.font.body.medium.pointSize * 14
            radius: Tokens.rounding.medium
            color: root.palette.layer(root.palette.colours.surfaceContainer, 1)
            clip: true

            ListView {
                anchors.fill: parent
                anchors.margins: Tokens.spacing.extraSmall
                clip: true
                model: [{ name: "..", dir: true }].concat(root.entries)

                delegate: Rectangle {
                    width: ListView.view.width
                    height: Tokens.font.body.medium.pointSize * 2.2
                    radius: Tokens.rounding.small
                    color: entryMouse.containsMouse ? root.palette.layer(root.palette.colours.surfaceContainerHigh, 1) : "transparent"

                    required property var modelData

                    MouseArea {
                        id: entryMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (modelData.name === "..") {
                                const trimmed = root.dir.replace(/\/+$/, "");
                                const slash = trimmed.lastIndexOf("/");
                                root.dir = slash > 0 ? trimmed.slice(0, slash) : "/";
                            } else if (modelData.dir) {
                                root.dir = root.join(root.dir, modelData.name);
                            } else {
                                root.picked(root.join(root.dir, modelData.name));
                                root.open = false;
                            }
                        }
                    }

                    Row {
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.left: parent.left
                        anchors.leftMargin: Tokens.padding.small
                        spacing: Tokens.spacing.small

                        CsIcon {
                            text: modelData.dir ? "folder" : "description"
                            fontStyle: Tokens.font.icon.small
                            color: root.palette.colours.onSurfaceVariant
                        }

                        Text {
                            text: modelData.name
                            font: Tokens.font.body.small
                            color: root.palette.colours.onSurface
                        }
                    }
                }
            }
        }
    }
}
