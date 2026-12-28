/*****************************************************************************
 * Copyright (C) 2019 VLC authors and VideoLAN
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


import VLC.Style
import VLC.Widgets as Widgets

Widgets.BannerTabButton {
    id: root

    showCurrentIndicator: false

    horizontalPadding: VLCStyle.margin_normal

    background: Widgets.AnimatedBackground {
        id: pill

        Theme.colorSet: Theme.ButtonStandard

        enabled: root.Theme.initialized

        animationDuration: VLCStyle.duration_short

        radius: height / 2

        color: root.selected ? pill.Theme.bg.primary : "transparent"
        border.color: root.visualFocus ? root.Theme.visualFocus : Qt.alpha(root.Theme.visualFocus, 0.0)
        border.width: VLCStyle.focus_border
    }

    signal dropEnterred()

    DropArea {
        anchors.fill: parent

        onEntered: (drag) => {
            root.dropEnterred()
        }
    }
}
