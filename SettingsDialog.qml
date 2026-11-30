// SPDX-License-Identifier: GPL-3.0-or-later
//
// Download directory and global speed limits.

import QtQuick
import Caelestia.Config
import "extern/caelestia-palette" as CaelestiaPalette

CsDialog {
    id: root

    required property var settings
    required property var engine

    title: "Настройки"

    property string dirText: ""
    property string downloadText: ""
    property string uploadText: ""

    function openWith() {
        root.dirText = root.settings.savePath;
        root.downloadText = String(Math.round(root.settings.downloadLimit / 1024));
        root.uploadText = String(Math.round(root.settings.uploadLimit / 1024));
        root.open = true;
    }

    function apply() {
        const path = dirField.text.trim();
        if (path !== "")
            root.settings.setSavePath(path);
        const down = Math.max(0, Math.round(Number(downloadField.text) || 0)) * 1024;
        const up = Math.max(0, Math.round(Number(uploadField.text) || 0)) * 1024;
        root.settings.setLimits(down, up);
        root.engine.setSavePath(root.settings.savePath);
        root.engine.setLimits(root.settings.downloadLimit, root.settings.uploadLimit);
        root.open = false;
    }

    Column {
        width: parent.width
        spacing: Tokens.spacing.small

        Text {
            text: "Каталог загрузок"
            color: root.palette.colours.onSurfaceVariant
            font: Tokens.font.label.medium
        }

        CsTextField {
            id: dirField
            width: parent.width
            text: root.dirText
            placeholder: "/home/…/Downloads"
        }

        Text {
            topPadding: Tokens.spacing.medium
            text: "Лимит скачивания, KiB/s (0 — без лимита)"
            color: root.palette.colours.onSurfaceVariant
            font: Tokens.font.label.medium
        }

        CsTextField {
            id: downloadField
            width: parent.width
            text: root.downloadText
            placeholder: "0"
        }

        Text {
            topPadding: Tokens.spacing.medium
            text: "Лимит раздачи, KiB/s (0 — без лимита)"
            color: root.palette.colours.onSurfaceVariant
            font: Tokens.font.label.medium
        }

        CsTextField {
            id: uploadField
            width: parent.width
            text: root.uploadText
            placeholder: "0"
        }

        Row {
            topPadding: Tokens.spacing.medium
            spacing: Tokens.spacing.small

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
