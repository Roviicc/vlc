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

import VLC.Style
import VLC.Widgets as Widgets

// Shown while a file is dragged above the video, tells what happens when it is dropped
Item {
    id: root

    // like the controls above the video
    Theme.palette: VLCStyle.darkPalette

    // the file can be added to the video, or replace it
    property bool canAddSubtitle: false

    // position of the pointer
    property point position

    readonly property bool addSubtitle: canAddSubtitle && !_inside(playPlace)

    function _inside(place: Item) : bool {
        const pos = place.mapFromItem(root, position)
        return place.contains(pos)
    }

    Rectangle {
        anchors.fill: parent

        color: Qt.rgba(0, 0, 0, 0.6)
    }

    GridLayout {
        anchors.fill: parent
        anchors.margins: VLCStyle.margin_xlarge

        columns: (root.width < VLCStyle.dp(700, VLCStyle.scale)) ? 1 : 2

        columnSpacing: VLCStyle.margin_large
        rowSpacing: VLCStyle.margin_large

        Place {
            visible: root.canAddSubtitle

            Layout.alignment: (parent.columns === 1) ? (Qt.AlignHCenter | Qt.AlignBottom)
                                                     : (Qt.AlignRight | Qt.AlignVCenter)

            iconTxt: VLCIcons.audiosub
            text: qsTr("Add as subtitle")

            highlighted: root.addSubtitle
        }

        Place {
            id: playPlace

            Layout.columnSpan: root.canAddSubtitle ? 1 : parent.columns
            Layout.alignment: {
                if (!root.canAddSubtitle)
                    return Qt.AlignCenter
                return (parent.columns === 1) ? (Qt.AlignHCenter | Qt.AlignTop)
                                              : (Qt.AlignLeft | Qt.AlignVCenter)
            }

            iconTxt: VLCIcons.play_filled
            text: qsTr("Play this file")

            highlighted: !root.addSubtitle
        }
    }

    component Place : Rectangle {
        id: place

        property alias iconTxt: icon.text
        property alias text: label.text

        property bool highlighted: false

        Theme.colorSet: Theme.Window
        Theme.focused: highlighted

        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.maximumWidth: VLCStyle.dp(440, VLCStyle.scale)
        Layout.maximumHeight: VLCStyle.dp(240, VLCStyle.scale)

        radius: VLCStyle.panel_radius

        color: Theme.bg.primary

        border.width: highlighted ? VLCStyle.focus_border : VLCStyle.border
        border.color: highlighted ? Theme.visualFocus : Theme.border

        Column {
            anchors.centerIn: parent

            width: parent.width - 2 * VLCStyle.margin_normal

            spacing: VLCStyle.margin_small

            Widgets.IconLabel {
                id: icon

                anchors.horizontalCenter: parent.horizontalCenter

                font.pixelSize: VLCStyle.icon_normal
                color: place.highlighted ? place.Theme.accent : place.Theme.fg.primary
            }

            Widgets.LabelExt {
                id: label

                width: parent.width

                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.Wrap

                font.pixelSize: VLCStyle.fontSize_xlarge
                font.weight: Font.Bold
                color: place.Theme.fg.primary
            }
        }
    }
}
