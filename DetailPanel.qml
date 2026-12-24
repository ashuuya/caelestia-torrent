// SPDX-License-Identifier: GPL-3.0-or-later
//
// Details of the selected torrent: properties, speeds and files.

import QtQuick
import Quickshell
import Caelestia.Config
import "js/Format.js" as Format
import "i18n"

Rectangle {
    id: root

    readonly property var palette: Colours

    required property var engine
    required property string hash
    property var props: ({})
    property var files: []
    property var torrent: null
    // File rows awaiting the filePrio response; keyed by file index.
    property var pendingFiles: ({})
    property bool _propsInFlight: false
    property bool _filesInFlight: false
    property int _propsSeq: 0
    property int _filesSeq: 0

    radius: Tokens.rounding.large
    color: "transparent"
    clip: true

    function setFilePending(index, on) {
        const next = Object.assign({}, root.pendingFiles);
        if (on)
            next[index] = true;
        else
            delete next[index];
        root.pendingFiles = next;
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
                root.files = f;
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
                                ["detail.size", root.torrent ? Format.bytes(root.torrent.size) : "—"],
                                ["detail.downloaded", root.props.total_downloaded !== undefined ? Format.bytes(root.props.total_downloaded) : "—"],
                                ["detail.uploaded", root.props.total_uploaded !== undefined ? Format.bytes(root.props.total_uploaded) : "—"]
                            ]
                        },
                        {
                            titleKey: "detail.transfer",
                            rows: [
                                ["detail.speed", root.torrent ? `↓ ${Format.speed(root.torrent.dlspeed)} · ↑ ${Format.speed(root.torrent.upspeed)}` : "—"],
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
                                readonly property bool pending: root.pendingFiles[index] === true
                                // A checked, unfinished file is downloading: its slot
                                // carries the loader, and a click stops it.
                                readonly property bool downloading: !fileRow.skipped && fileRow.modelData.progress < 1
                                readonly property bool loading: fileRow.pending || fileRow.downloading
                                readonly property bool first: index === 0
                                readonly property bool last: index === root.files.length - 1
                                readonly property bool hovered: fileLayer.containsMouse
                                readonly property bool active: fileLayer.pressed
                                readonly property real corner: Tokens.rounding.extraSmall
                                readonly property real hoverCorner: Tokens.rounding.large
                                readonly property real outerCorner: Tokens.rounding.extraLarge

                                width: fileRows.width
                                height: fileColumn.implicitHeight + Tokens.padding.small * 2
                                topLeftRadius: fileRow.first ? fileRow.outerCorner : fileRow.active ? fileRow.outerCorner : fileRow.hovered ? fileRow.hoverCorner : fileRow.corner
                                topRightRadius: fileRow.first ? fileRow.outerCorner : fileRow.active ? fileRow.outerCorner : fileRow.hovered ? fileRow.hoverCorner : fileRow.corner
                                bottomLeftRadius: fileRow.last ? fileRow.outerCorner : fileRow.active ? fileRow.outerCorner : fileRow.hovered ? fileRow.hoverCorner : fileRow.corner
                                bottomRightRadius: fileRow.last ? fileRow.outerCorner : fileRow.active ? fileRow.outerCorner : fileRow.hovered ? fileRow.hoverCorner : fileRow.corner
                                color: fileRow.active ? root.palette.layer(root.palette.colours.surfaceContainerHighest, 0) : root.palette.layer(root.palette.colours.surfaceContainerHigh, 0)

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
                                    color: root.palette.colours.onSurface
                                    onClicked: {
                                        if (fileRow.pending)
                                            return;
                                        root.setFilePending(fileRow.index, true);
                                        root.engine.setFilePriority(root.hash, [fileRow.index], fileRow.downloading ? 0 : fileRow.skipped ? 1 : 0, () => root.refresh());
                                    }
                                }

                                Row {
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.verticalCenter: parent.verticalCenter
                                    anchors.leftMargin: Tokens.padding.medium
                                    anchors.rightMargin: Tokens.padding.medium
                                    spacing: Tokens.spacing.small

                                    // File rows: the loader and the checkbox share one centred slot.
                                    Item {
                                        width: Tokens.font.icon.medium.pointSize
                                        height: parent.height

                                        CsIcon {
                                            id: fileCheck

                                            anchors.centerIn: parent
                                            visible: !fileRow.loading
                                            text: fileRow.skipped ? "check_box_outline_blank" : "check_box"
                                            color: fileRow.skipped ? root.palette.colours.onSurfaceVariant : root.palette.colours.primary

                                            onTextChanged: checkPop.restart()

                                            NumberAnimation {
                                                id: checkPop

                                                target: fileCheck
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
                                            color: root.palette.colours.primary
                                        }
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
