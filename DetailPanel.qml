// SPDX-License-Identifier: GPL-3.0-or-later
//
// Details of the selected torrent: properties, speeds and files.

import QtQuick
import Caelestia.Config
import "extern/caelestia-palette" as CaelestiaPalette
import "js/Format.js" as Format

Rectangle {
    id: root

    readonly property var palette: CaelestiaPalette.Palette

    required property var engine
    required property string hash
    property var props: ({})
    property var files: []
    property var torrent: null

    signal closed()

    radius: Tokens.rounding.large
    color: "transparent"
    clip: true

    function refresh() {
        if (root.hash === "" || !root.engine.running)
            return;
        root.torrent = root.engine.torrentByHash(root.hash);
        root.engine.fetchProperties(root.hash, p => {
            if (p)
                root.props = p;
        });
        root.engine.fetchFiles(root.hash, f => {
            if (Array.isArray(f))
                root.files = f;
        });
    }

    onHashChanged: root.refresh()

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
            text: "Выберите торрент"
            color: root.palette.colours.onSurface
            font: Tokens.font.title.small
            horizontalAlignment: Text.AlignHCenter
        }

        Text {
            width: parent.width
            text: "Свойства, файлы и скорости появятся здесь."
            color: root.palette.colours.onSurfaceVariant
            font: Tokens.font.body.small
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
        }
    }

    Column {
        anchors.fill: parent
        anchors.margins: Tokens.padding.large
        spacing: Tokens.spacing.medium
        visible: root.hash !== ""

        Row {
            width: parent.width
            spacing: Tokens.spacing.small

            Column {
                width: parent.width - closeButton.width - Tokens.spacing.small
                spacing: Tokens.spacing.extraSmall

                Text {
                    width: parent.width
                    text: root.torrent ? root.torrent.name : (root.props.name || "")
                    color: root.palette.colours.onSurface
                    font: Tokens.font.title.small
                    elide: Text.ElideRight
                    wrapMode: Text.Wrap
                    maximumLineCount: 2
                }

                Text {
                    text: `${root.palette.mode === "light" ? "" : ""}${root.props.hash || root.hash}`
                    color: root.palette.colours.onSurfaceVariant
                    font: Tokens.font.label.small
                    elide: Text.ElideMiddle
                    width: parent.width
                }
            }

            CsButton {
                id: closeButton
                implicitWidth: implicitHeight
                icon: "close"
                onClicked: root.closed()
            }
        }

        Rectangle {
            width: parent.width
            height: Tokens.padding.extraSmall
            radius: Tokens.rounding.full
            color: root.palette.layer(root.palette.colours.surfaceContainerHighest, 1)

            Rectangle {
                width: parent.width * Math.max(0, Math.min(1, root.torrent ? root.torrent.progress : 0))
                height: parent.height
                radius: parent.radius
                color: root.palette.colours.primary
            }
        }

        Flickable {
            width: parent.width
            height: parent.height - y - Tokens.spacing.medium
            contentHeight: details.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            flickableDirection: Flickable.VerticalFlick

            Column {
                id: details

                width: parent.width
                spacing: Tokens.spacing.small

                Repeater {
                    model: [
                        ["Прогресс", root.torrent ? Format.percent(root.torrent.progress) : "—"],
                        ["Размер", root.torrent ? Format.bytes(root.torrent.size) : "—"],
                        ["Скачано", root.props.total_downloaded !== undefined ? Format.bytes(root.props.total_downloaded) : "—"],
                        ["Отдано", root.props.total_uploaded !== undefined ? Format.bytes(root.props.total_uploaded) : "—"],
                        ["Скорость", root.torrent ? `↓ ${Format.speed(root.torrent.dlspeed)} · ↑ ${Format.speed(root.torrent.upspeed)}` : "—"],
                        ["Осталось", root.torrent ? Format.eta(root.torrent.eta) : "—"],
                        ["Сиды / пиры", root.torrent ? `${root.props.seeds ?? "-"} / ${root.props.peers ?? "-"} · подключено ${root.torrent.num_seeds} / ${root.torrent.num_leechs}` : "—"],
                        ["Каталог", root.torrent ? root.torrent.save_path : "—"]
                    ]

                    Row {
                        width: details.width
                        spacing: Tokens.spacing.small

                        required property var modelData

                        Text {
                            width: details.width * 0.34
                            text: modelData[0]
                            color: root.palette.colours.onSurfaceVariant
                            font: Tokens.font.label.small
                        }

                        Text {
                            width: details.width * 0.66 - Tokens.spacing.small
                            text: modelData[1]
                            color: root.palette.colours.onSurface
                            font: Tokens.font.body.small
                            elide: Text.ElideMiddle
                        }
                    }
                }

                Text {
                    topPadding: Tokens.spacing.medium
                    text: `Файлы · ${root.files.length}`
                    color: root.palette.colours.onSurface
                    font: Tokens.font.title.small
                }

                Repeater {
                    model: root.files

                    Column {
                        width: details.width
                        spacing: Tokens.spacing.extraSmall

                        required property var modelData

                        Text {
                            width: parent.width
                            text: modelData.name
                            color: root.palette.colours.onSurface
                            font: Tokens.font.body.small
                            elide: Text.ElideMiddle
                        }

                        Text {
                            text: `${Format.bytes(modelData.size)} · ${Format.percent(modelData.progress)}`
                            color: root.palette.colours.onSurfaceVariant
                            font: Tokens.font.label.small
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
