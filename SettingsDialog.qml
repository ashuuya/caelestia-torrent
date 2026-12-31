// SPDX-License-Identifier: GPL-3.0-or-later
//
// Settings: download directory and global speed limits. Limits use stops from
// 0 (no limit) and 1 MiB/s to 100 MiB/s with an exponential step between them.

import QtQuick
import Quickshell.Io
import Caelestia.Config
import "js/Format.js" as Format
import "i18n"

CsDialog {
    id: root

    required property var settings
    required property var engine

    title: I18n.t("settings.title")
    // The connected rows sit on the page surface, like the detail sections.
    cardColor: root.palette.ready ? root.palette.layer(root.palette.colours.surface, 0) : "transparent"

    // Positioners skip invisible children, so this adds no layout gap.
    Version {
        id: appVersion

        visible: false
    }

    property string dirText: ""
    // KiB/s; 0 means no limit.
    property real downloadValue: 0
    property real uploadValue: 0

    // KiB/s: 0 is "no limit", then 1 MiB/s up to 100 MiB/s.
    readonly property var limitStops: [0, 1024, 1536, 2048, 3072, 4096, 6144, 8192, 12288, 16384, 20480, 25600, 30720, 40960, 51200, 61440, 71680, 81920, 92160, 102400]

    function openWith() {
        root.dirText = root.settings.savePath;
        root.downloadValue = root.settings.downloadLimit / 1024;
        root.uploadValue = root.settings.uploadLimit / 1024;
        downloadSlider.replay();
        uploadSlider.replay();
        root.open = true;
    }

    function limitLabel(kib, units) {
        return kib <= 0 ? I18n.t("common.noLimit") : Format.speed(Math.round(kib * 1024), units, I18n.t);
    }

    function apply() {
        const path = dirField.text.trim();
        if (path !== "")
            root.settings.setSavePath(path);
        root.settings.setLimits(Math.round(root.downloadValue) * 1024, Math.round(root.uploadValue) * 1024);
        root.engine.setSavePath(root.settings.savePath);
        root.engine.setLimits(root.settings.downloadLimit, root.settings.uploadLimit);
        root.open = false;
    }

    // Same GTK portal window as the torrent picker; the tray helper carries
    // the D-Bus call and prints the chosen directory.
    function chooseFolder() {
        if (folderPicker.running)
            return;
        folderPicker.running = true;
    }

    Process {
        id: folderPicker

        command: [root.engine.helperBin, "--pick-folder", I18n.t("settings.downloadDir"), root.dirText || root.settings.savePath]
        stdout: StdioCollector {
            id: folderPickerOutput

            waitForEnd: true
        }
        onExited: (code) => {
            if (code !== 0)
                return;
            const path = folderPickerOutput.text.trim();
            if (path !== "")
                root.dirText = path;
        }
    }

    Column {
        width: parent.width
        spacing: Tokens.spacing.large

        CsFadeFlickable {
            id: scroll

            width: parent.width
            // Keep the save row on screen; the list scrolls instead of
            // pushing the dialog past a short window.
            height: Math.min(content.implicitHeight, Math.max(0, root.height - Tokens.padding.extraLarge * 7))
            contentHeight: content.implicitHeight

            Column {
                id: content

                width: scroll.width
                spacing: Tokens.spacing.large

                Column {
                    width: parent.width
                    spacing: Tokens.spacing.small

                    Text {
                        leftPadding: Tokens.padding.small
                        text: I18n.t("common.downloads")
                        color: root.palette.colours.onSurfaceVariant
                        font: Tokens.font.label.medium
                    }

                    Rectangle {
                        width: parent.width
                        height: downloadRows.implicitHeight
                        radius: Tokens.rounding.large
                        color: root.palette.layer(root.palette.colours.surfaceContainerHigh, 0)

                        Column {
                            id: downloadRows

                            width: parent.width

                            Item {
                                width: parent.width
                                height: dirRow.height + Tokens.padding.large + Tokens.padding.largeIncreased

                                CsIcon {
                                    id: dirIcon

                                    x: Tokens.padding.largeIncreased
                                    y: (parent.height - height) / 2
                                    text: "folder"
                                    color: root.palette.colours.onSurfaceVariant
                                }

                                Row {
                                    id: dirRow

                                    x: dirIcon.x + dirIcon.width + Tokens.spacing.medium
                                    y: Tokens.padding.large
                                    width: parent.width - x - Tokens.padding.largeIncreased
                                    spacing: Tokens.spacing.small

                                    CsTextField {
                                        id: dirField
                                        width: parent.width - browseButton.width - Tokens.spacing.small
                                        text: root.dirText
                                        placeholder: I18n.t("settings.downloadDir")
                                        readOnly: true
                                    }

                                    CsButton {
                                        id: browseButton
                                        height: dirField.height
                                        text: I18n.t("common.browse")
                                        onClicked: root.chooseFolder()
                                    }
                                }
                            }

                            Rectangle {
                                width: parent.width - Tokens.padding.largeIncreased * 2
                                height: 1
                                anchors.horizontalCenter: parent.horizontalCenter
                                color: root.palette.layer(root.palette.colours.outlineVariant, 1)
                            }

                            Item {
                                width: parent.width
                                height: downloadRow.implicitHeight + Tokens.padding.large + Tokens.padding.largeIncreased

                                CsIcon {
                                    id: downloadIcon

                                    x: Tokens.padding.largeIncreased
                                    y: (parent.height - height) / 2
                                    text: "download"
                                    color: root.palette.colours.onSurfaceVariant
                                }

                                Column {
                                    id: downloadRow

                                    x: downloadIcon.x + downloadIcon.width + Tokens.spacing.medium
                                    y: Tokens.padding.large
                                    width: parent.width - x - Tokens.padding.largeIncreased
                                    spacing: Tokens.spacing.medium

                                    Row {
                                        width: parent.width
                                        spacing: Tokens.spacing.small

                                        Text {
                                            width: parent.width - downloadValueText.implicitWidth - Tokens.spacing.small
                                            text: I18n.t("settings.downloadLimit")
                                            color: root.palette.colours.onSurfaceVariant
                                            font: Tokens.font.label.medium
                                            elide: Text.ElideRight
                                        }

                                        Text {
                                            id: downloadValueText
                                            text: root.limitLabel(root.downloadValue, root.settings.effectiveUnits)
                                            color: root.palette.colours.onSurface
                                            font: Tokens.font.label.medium
                                        }
                                    }

                                    CsSlider {
                                        id: downloadSlider
                                        width: parent.width
                                        stops: root.limitStops
                                        value: root.downloadValue
                                        onMoved: (value) => root.downloadValue = value
                                    }
                                }
                            }

                            Rectangle {
                                width: parent.width - Tokens.padding.largeIncreased * 2
                                height: 1
                                anchors.horizontalCenter: parent.horizontalCenter
                                color: root.palette.layer(root.palette.colours.outlineVariant, 1)
                            }

                            Item {
                                width: parent.width
                                height: uploadRow.implicitHeight + Tokens.padding.large + Tokens.padding.largeIncreased

                                CsIcon {
                                    id: uploadIcon

                                    x: Tokens.padding.largeIncreased
                                    y: (parent.height - height) / 2
                                    text: "upload"
                                    color: root.palette.colours.onSurfaceVariant
                                }

                                Column {
                                    id: uploadRow

                                    x: uploadIcon.x + uploadIcon.width + Tokens.spacing.medium
                                    y: Tokens.padding.large
                                    width: parent.width - x - Tokens.padding.largeIncreased
                                    spacing: Tokens.spacing.medium

                                    Row {
                                        width: parent.width
                                        spacing: Tokens.spacing.small

                                        Text {
                                            width: parent.width - uploadValueText.implicitWidth - Tokens.spacing.small
                                            text: I18n.t("settings.uploadLimit")
                                            color: root.palette.colours.onSurfaceVariant
                                            font: Tokens.font.label.medium
                                            elide: Text.ElideRight
                                        }

                                        Text {
                                            id: uploadValueText
                                            text: root.limitLabel(root.uploadValue, root.settings.effectiveUnits)
                                            color: root.palette.colours.onSurface
                                            font: Tokens.font.label.medium
                                        }
                                    }

                                    CsSlider {
                                        id: uploadSlider
                                        width: parent.width
                                        stops: root.limitStops
                                        value: root.uploadValue
                                        onMoved: (value) => root.uploadValue = value
                                    }
                                }
                            }
                        }
                    }
                }

                Column {
                    width: parent.width
                    spacing: Tokens.spacing.small

                    Text {
                        leftPadding: Tokens.padding.small
                        text: I18n.t("common.interface")
                        color: root.palette.colours.onSurfaceVariant
                        font: Tokens.font.label.medium
                    }

                    Rectangle {
                        width: parent.width
                        height: interfaceRows.implicitHeight + Tokens.padding.medium * 2
                        radius: Tokens.rounding.large
                        color: root.palette.layer(root.palette.colours.surfaceContainerHigh, 0)

                        Column {
                            id: interfaceRows

                            x: Tokens.padding.medium
                            y: Tokens.padding.medium
                            width: parent.width - Tokens.padding.medium * 2
                            spacing: Tokens.padding.medium

                            Row {
                                id: languageRow

                                width: parent.width
                                spacing: Tokens.spacing.small

                                Text {
                                    width: parent.width - languageButtons.width - Tokens.spacing.small
                                    height: languageButtons.height
                                    verticalAlignment: Text.AlignVCenter
                                    text: I18n.t("common.language")
                                    color: root.palette.colours.onSurfaceVariant
                                    font: Tokens.font.label.medium
                                    elide: Text.ElideRight
                                }

                                CsSegmentedButtons {
                                    id: languageButtons

                                    options: [
                                        { value: "ru", text: I18n.t("settings.languageRu") },
                                        { value: "en", text: I18n.t("settings.languageEn") }
                                    ]
                                    value: I18n.language
                                    onSelected: value => {
                                        I18n.setLanguage(value);
                                        root.settings.setLanguage(value);
                                    }
                                }
                            }

                            Rectangle {
                                width: parent.width
                                height: 1
                                color: root.palette.colours.outlineVariant
                            }

                            Row {
                                id: unitsRow

                                width: parent.width
                                spacing: Tokens.spacing.small

                                Text {
                                    width: parent.width - unitsButtons.width - Tokens.spacing.small
                                    height: unitsButtons.height
                                    verticalAlignment: Text.AlignVCenter
                                    text: I18n.t("common.units")
                                    color: root.palette.colours.onSurfaceVariant
                                    font: Tokens.font.label.medium
                                    elide: Text.ElideRight
                                }

                                CsSegmentedButtons {
                                    id: unitsButtons

                                    options: [
                                        { value: "system", text: I18n.t("settings.unitsSystem") },
                                        { value: "binary", text: I18n.t("settings.unitsBinary") },
                                        { value: "decimal", text: I18n.t("settings.unitsDecimal") }
                                    ]
                                    value: root.settings.units
                                    onSelected: value => root.settings.setUnits(value)
                                }
                            }
                        }
                    }
                }

                Column {
                    width: parent.width
                    spacing: Tokens.spacing.small

                    Text {
                        leftPadding: Tokens.padding.small
                        text: I18n.t("common.about")
                        color: root.palette.colours.onSurfaceVariant
                        font: Tokens.font.label.medium
                    }

                    Rectangle {
                        width: parent.width
                        height: aboutRow.implicitHeight + Tokens.padding.medium * 2
                        radius: Tokens.rounding.large
                        color: root.palette.layer(root.palette.colours.surfaceContainerHigh, 0)

                        Row {
                            id: aboutRow

                            x: Tokens.padding.medium
                            y: Tokens.padding.medium
                            width: parent.width - Tokens.padding.medium * 2
                            spacing: Tokens.spacing.small

                            Text {
                                width: parent.width - appVersionText.implicitWidth - Tokens.spacing.small
                                text: I18n.t("common.version")
                                color: root.palette.colours.onSurfaceVariant
                                font: Tokens.font.label.small
                                elide: Text.ElideRight
                            }

                            Text {
                                id: appVersionText
                                text: appVersion.version
                                color: root.palette.colours.onSurface
                                font: Tokens.font.body.small
                            }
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
                text: I18n.t("common.save")
                primary: true
                onClicked: root.apply()
            }

            CsButton {
                text: I18n.t("common.cancel")
                onClicked: root.open = false
            }
        }
    }
}
