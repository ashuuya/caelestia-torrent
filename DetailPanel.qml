// SPDX-License-Identifier: GPL-3.0-or-later
//
// Details of the selected torrent: properties, speeds and files.

import QtQuick
import QtQuick.Effects
import Quickshell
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

        CsProgressBar {
            width: parent.width
            value: root.torrent ? root.torrent.progress : 0
            wavy: root.torrent !== null && root.torrent.progress < 1 && root.torrent.dlspeed > 0
            downloading: root.torrent !== null && root.torrent.dlspeed > 0
        }

        Flickable {
            id: detailScroll

            width: parent.width
            height: parent.height - y - Tokens.spacing.medium
            contentHeight: details.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            flickableDirection: Flickable.VerticalFlick

            // Same fading edges as the torrent list.
            readonly property bool canScroll: contentHeight > height + 1
            readonly property real fadeRatio: Math.min(0.5, Tokens.padding.extraExtraLarge / Math.max(1, height))
            readonly property real topFade: canScroll && contentY > 1 ? fadeRatio : 0
            readonly property real bottomFade: canScroll && contentY < contentHeight - height - 1 ? fadeRatio : 0
            readonly property real topEdge: Math.max(0.0001, topFade)
            readonly property real bottomEdge: 1 - Math.max(0.0001, bottomFade)

            layer.enabled: true
            layer.effect: MultiEffect {
                maskEnabled: detailScroll.canScroll
                maskSpreadAtMin: 1
                maskThresholdMin: 0.5
                maskSource: detailMask

                Rectangle {
                    id: detailMask

                    anchors.fill: parent
                    visible: false
                    layer.enabled: true

                    gradient: Gradient {
                        orientation: Gradient.Vertical

                        GradientStop { position: 0; color: Qt.rgba(0, 0, 0, detailScroll.topFade > 0 ? 0 : 1) }
                        GradientStop { position: detailScroll.topEdge; color: Qt.rgba(0, 0, 0, 1) }
                        GradientStop { position: detailScroll.bottomEdge; color: Qt.rgba(0, 0, 0, 1) }
                        GradientStop { position: 1; color: Qt.rgba(0, 0, 0, detailScroll.bottomFade > 0 ? 0 : 1) }
                    }
                }
            }

            Column {
                id: details

                width: parent.width
                spacing: Tokens.spacing.small

                Repeater {
                    model: [
                        {
                            title: "Обзор",
                            rows: [
                                ["Прогресс", root.torrent ? Format.percent(root.torrent.progress) : "—"],
                                ["Размер", root.torrent ? Format.bytes(root.torrent.size) : "—"],
                                ["Скачано", root.props.total_downloaded !== undefined ? Format.bytes(root.props.total_downloaded) : "—"],
                                ["Отдано", root.props.total_uploaded !== undefined ? Format.bytes(root.props.total_uploaded) : "—"]
                            ]
                        },
                        {
                            title: "Передача",
                            rows: [
                                ["Скорость", root.torrent ? `↓ ${Format.speed(root.torrent.dlspeed)} · ↑ ${Format.speed(root.torrent.upspeed)}` : "—"],
                                ["Осталось", root.torrent ? Format.eta(root.torrent.eta) : "—"],
                                ["Сиды / пиры", root.torrent ? `${root.props.seeds ?? "-"} / ${root.props.peers ?? "-"} · подключено ${root.torrent.num_seeds} / ${root.torrent.num_leechs}` : "—"]
                            ]
                        },
                        {
                            title: "Хранение",
                            rows: [
                                ["Каталог", root.torrent ? root.torrent.save_path : "—"]
                            ]
                        }
                    ]

                    Column {
                        required property var modelData

                        width: details.width
                        spacing: Tokens.spacing.small

                        Text {
                            leftPadding: Tokens.padding.small
                            text: modelData.title
                            color: root.palette.colours.onSurfaceVariant
                            font: Tokens.font.label.medium
                        }

                        Rectangle {
                            width: parent.width
                            height: sectionRows.implicitHeight + Tokens.padding.extraSmall * 2
                            radius: Tokens.rounding.large
                            color: root.palette.layer(root.palette.colours.surfaceContainerLow, 1)

                            Column {
                                id: sectionRows

                                anchors.top: parent.top
                                anchors.topMargin: Tokens.padding.extraSmall
                                width: parent.width

                                Repeater {
                                    id: sectionRowsRepeater

                                    model: modelData.rows

                                    delegate: Item {
                                        id: infoRow

                                        required property var modelData
                                        required property int index

                                        width: sectionRows.width
                                        height: infoTexts.implicitHeight + Tokens.padding.medium * 2

                                        Row {
                                            id: infoTexts

                                            x: Tokens.padding.medium
                                            width: parent.width - Tokens.padding.medium * 2
                                            anchors.verticalCenter: parent.verticalCenter
                                            spacing: Tokens.spacing.small

                                            Text {
                                                width: parent.width * 0.4
                                                text: infoRow.modelData[0]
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
                                            anchors.fill: parent
                                            enabled: infoRow.modelData[0] === "Каталог" && root.torrent !== null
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
                        text: `Файлы · ${root.files.length}`
                        color: root.palette.colours.onSurfaceVariant
                        font: Tokens.font.label.medium
                    }

                    // Multi-select segmented list: each file is its own segment;
                    // clicking toggles whether it is downloaded.
                    Column {
                        id: fileRows

                        width: parent.width
                        spacing: Tokens.spacing.extraSmall / 2
                        visible: root.files.length > 0

                        Repeater {
                            model: root.files

                            delegate: Rectangle {
                                id: fileRow

                                required property var modelData
                                required property int index

                                readonly property bool skipped: root.files[index].priority === 0
                                readonly property bool first: index === 0
                                readonly property bool last: index === root.files.length - 1
                                readonly property real corner: Tokens.rounding.small
                                readonly property real outerCorner: Tokens.rounding.large

                                width: fileRows.width
                                height: fileColumn.implicitHeight + Tokens.padding.small * 2
                                topLeftRadius: fileRow.first ? fileRow.outerCorner : fileRow.corner
                                topRightRadius: fileRow.first ? fileRow.outerCorner : fileRow.corner
                                bottomLeftRadius: fileRow.last ? fileRow.outerCorner : fileRow.corner
                                bottomRightRadius: fileRow.last ? fileRow.outerCorner : fileRow.corner
                                color: skipped ? root.palette.layer(root.palette.colours.surfaceContainerLow, 0.5) : root.palette.layer(root.palette.colours.surfaceContainerLow, 1)

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.engine.setFilePriority(root.hash, [fileRow.index], fileRow.skipped ? 1 : 0)
                                }

                                Row {
                                    anchors.fill: parent
                                    anchors.leftMargin: Tokens.padding.medium
                                    anchors.rightMargin: Tokens.padding.medium
                                    spacing: Tokens.spacing.small

                                    CsIcon {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: fileRow.skipped ? "check_box_outline_blank" : "check_box"
                                        color: fileRow.skipped ? root.palette.colours.onSurfaceVariant : root.palette.colours.primary
                                    }

                                    Column {
                                        id: fileColumn

                                        width: parent.width - parent.spacing - Tokens.font.icon.medium.pointSize
                                        anchors.verticalCenter: parent.verticalCenter
                                        spacing: Tokens.spacing.extraSmall / 2

                                        Text {
                                            width: parent.width
                                            text: fileRow.modelData.name
                                            color: fileRow.skipped ? root.palette.colours.onSurfaceVariant : root.palette.colours.onSurface
                                            font: Tokens.font.body.small
                                            elide: Text.ElideMiddle
                                        }

                                        Text {
                                            text: `${Format.bytes(fileRow.modelData.size)} · ${Format.percent(fileRow.modelData.progress)}`
                                            color: root.palette.colours.onSurfaceVariant
                                            font: Tokens.font.label.small
                                        }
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
