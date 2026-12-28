/*****************************************************************************
 * Copyright (C) 2026 VLC authors and VideoLAN
 *
 * This program is free software; you can redistribute it and/or modify
 * it under the terms of the GNU General Public License as published by
 * the Free Software Foundation; either version 2 of the License, or
 * ( at your option ) any later version.
 *
 * This program is distributed in the hope that it will be useful,
 * but WITHOUT ANY WARRANTY; without even the implied warranty of
 * MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. See the
 * GNU General Public License for more details.
 *
 * You should have received a copy of the GNU General Public License
 * along with this program; if not, write to the Free Software
 * Foundation, Inc., 51 Franklin Street, Fifth Floor, Boston MA 02110-1301, USA.
 *****************************************************************************/
import QtQuick
import QtQuick.Layouts

import VLC.MainInterface
import VLC.Style
import VLC.Util
import VLC.Widgets as Widgets

// Explains why a page is empty and what can be done about it
FocusScope {
    id: root

    property alias iconTxt: icon.text
    property alias text: title.text
    property alias hint: hint.text

    // the buttons
    default property alias actions: actionsRow.data

    implicitWidth: Math.max(title.implicitWidth, actionsRow.implicitWidth, VLCStyle.dp(320, VLCStyle.scale))
    implicitHeight: column.implicitHeight

    Theme.colorSet: Theme.View

    ColumnLayout {
        id: column

        anchors.fill: parent

        spacing: 0

        Rectangle {
            Layout.alignment: Qt.AlignHCenter
            Layout.bottomMargin: VLCStyle.margin_normal

            implicitWidth: VLCStyle.dp(64, VLCStyle.scale)
            implicitHeight: implicitWidth
            radius: width / 2

            color: root.Theme.bg.highlight

            Widgets.IconLabel {
                id: icon

                anchors.centerIn: parent

                color: root.Theme.fg.highlight
                font.pixelSize: VLCStyle.icon_normal
            }
        }

        Widgets.LabelExt {
            id: title

            Layout.fillWidth: true

            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap

            color: root.Theme.fg.primary
            font.pixelSize: VLCStyle.fontSize_xlarge
            font.weight: Font.Bold

            Accessible.role: Accessible.Heading
        }

        Widgets.LabelExt {
            id: hint

            Layout.fillWidth: true
            Layout.topMargin: VLCStyle.margin_xxsmall

            visible: text.length > 0

            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap

            color: root.Theme.fg.secondary
            font.pixelSize: VLCStyle.fontSize_large
        }

        Row {
            id: actionsRow

            Layout.alignment: Qt.AlignHCenter
            Layout.topMargin: VLCStyle.margin_normal

            visible: children.length > 0

            spacing: VLCStyle.margin_xsmall

            Component.onCompleted: {
                // left and right go from one button to the other
                for (let i = 0; i < children.length; ++i) {
                    children[i].Navigation.parentItem = root
                    if (i > 0)
                        children[i].Navigation.leftItem = children[i - 1]
                    if (i < children.length - 1)
                        children[i].Navigation.rightItem = children[i + 1]
                }
            }
        }
    }
}
