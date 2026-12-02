// SPDX-License-Identifier: GPL-3.0-or-later
//
// Settings: download directory and global speed limits. Limits use stops from
// 5 KiB/s to 100 MiB/s with an exponential step between them.

import QtQuick
import QtQuick.Dialogs
import Caelestia.Config
import "extern/caelestia-palette" as CaelestiaPalette
import "js/Format.js" as Format

CsDialog {
    id: root

    required property var settings
    required property var engine

    title: "Настройки"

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
        root.open = true;
    }

    function limitLabel(kib) {
        return kib <= 0 ? "Без лимита" : Format.speed(Math.round(kib * 1024));
    }

    // The value bubble shows bare numbers, the unit lives under the slider.
    function limitNumber(kib) {
        const mib = kib / 1024;
        return mib === Math.round(mib) ? String(mib) : mib.toFixed(1);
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

    // The directory is picked in the system folder dialog, never typed by hand.
    function chooseFolder() {
        folderPicker.open();
    }

    FolderDialog {
        id: folderPicker

        title: "Каталог загрузок"
        currentFolder: "file://" + (root.dirText || root.settings.savePath)
        onAccepted: root.dirText = decodeURIComponent(selectedFolder.toString().replace("file://", ""))
    }

    Column {
        width: parent.width
        spacing: Tokens.spacing.extraLarge

        Row {
            width: parent.width
            spacing: Tokens.spacing.small

            CsTextField {
                id: dirField
                width: parent.width - browseButton.width - Tokens.spacing.small
                text: root.dirText
                placeholder: "Каталог загрузок"
                readOnly: true
            }

            CsButton {
                id: browseButton
                height: dirField.height
                text: "Обзор"
                onClicked: root.chooseFolder()
            }
        }

        Column {
            width: parent.width
            spacing: Tokens.spacing.small

            Text {
                text: "Лимит скачивания"
                color: root.palette.colours.onSurfaceVariant
                font: Tokens.font.label.medium
            }

            Item {
                width: parent.width
                height: sliderdownload.height

                CsSlider {
                    id: sliderdownload
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    stops: root.limitStops
                    value: root.downloadValue
                    valueText: root.limitNumber(root.downloadValue)
                    onMoved: (value) => root.downloadValue = value
                }
            }

            Text {
                text: root.limitLabel(root.downloadValue)
                color: root.palette.colours.onSurface
                font: Tokens.font.label.medium
            }
        }

        Column {
            width: parent.width
            spacing: Tokens.spacing.small

            Text {
                text: "Лимит раздачи"
                color: root.palette.colours.onSurfaceVariant
                font: Tokens.font.label.medium
            }

            Item {
                width: parent.width
                height: sliderUpload.height

                CsSlider {
                    id: sliderUpload
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    stops: root.limitStops
                    value: root.uploadValue
                    valueText: root.limitNumber(root.uploadValue)
                    onMoved: (value) => root.uploadValue = value
                }
            }

            Text {
                text: root.limitLabel(root.uploadValue)
                color: root.palette.colours.onSurface
                font: Tokens.font.label.medium
            }
        }

        Text {
            text: `Caelestia Torrent ${appVersion.version}`
            color: root.palette.colours.onSurfaceVariant
            font: Tokens.font.label.small
        }

        Row {
            width: parent.width
            spacing: Tokens.spacing.small
            layoutDirection: Qt.RightToLeft

            CsButton {
                text: "Сохранить"
                primary: true
                onClicked: root.apply()
            }

            CsButton {
                text: "Отмена"
                onClicked: root.open = false
            }
        }
    }
}
