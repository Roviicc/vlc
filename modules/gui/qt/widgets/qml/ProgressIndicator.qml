/*****************************************************************************
 * Copyright (C) 2024 VLC authors and VideoLAN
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
import QtQuick.Controls.Basic

import VLC.Style

Control {
    id: root

    padding: VLCStyle.margin_xsmall
    font.pixelSize: VLCStyle.fontSize_normal

    hoverEnabled: false

    required property string text

    Theme.colorSet: Theme.Window

    background: PopupCard {
        radius: VLCStyle.button_radius
    }

    contentItem: Row {
        spacing: VLCStyle.margin_xsmall

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: root.text
            font: root.font

            color: root.Theme.fg.primary

            visible: (text.length > 0)
        }

        BusyIndicatorExt {
            running: root.visible

            color: root.Theme.fg.secondary

            anchors.verticalCenter: parent.verticalCenter
        }
    }
}
