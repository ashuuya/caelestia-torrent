// SPDX-License-Identifier: GPL-3.0-or-later
//
// Adds magnet links, http(s) URLs or a .torrent file.

import QtQuick
import Caelestia.Config
import "extern/caelestia-palette" as CaelestiaPalette

CsDialog {
    id: root

    required property var engine

    signal fileRequested()

    title: "Добавить торрент"

    function submit() {
        const value = input.text.trim();
        if (value === "")
            return;
        root.engine.addUrls(value);
        input.text = "";
        root.open = false;
    }

    Column {
        width: parent.width
        spacing: Tokens.spacing.small

        Rectangle {
            width: parent.width
            height: Tokens.font.body.medium.pointSize * 6
            radius: Tokens.rounding.medium
            color: root.palette.layer(root.palette.colours.surfaceContainer, 1)
            border.width: input.activeFocus ? 2 : 1
            border.color: input.activeFocus ? root.palette.colours.primary : root.palette.layer(root.palette.colours.outlineVariant, 1)

            TextEdit {
                id: input

                anchors.fill: parent
                anchors.margins: Tokens.padding.medium
                color: root.palette.colours.onSurface
                selectionColor: root.palette.colours.primary
                selectedTextColor: root.palette.colours.onPrimary
                font: Tokens.font.body.medium
                wrapMode: TextEdit.Wrap
                clip: true
                textFormat: TextEdit.PlainText
                onTextChanged: hint.visible = text === ""
            }

            Text {
                id: hint
                anchors.fill: parent
                anchors.margins: Tokens.padding.medium
                text: "magnet:… или https://… — по одной ссылке в строке"
                color: root.palette.colours.onSurfaceVariant
                font: Tokens.font.body.medium
                wrapMode: Text.Wrap
            }
        }

        Row {
            width: parent.width
            spacing: Tokens.spacing.small

            CsButton {
                text: "Добавить"
                icon: "add"
                primary: true
                onClicked: root.submit()
            }

            CsButton {
                text: "Файл .torrent"
                icon: "folder_open"
                tonal: true
                onClicked: root.fileRequested()
            }
        }
    }
}
