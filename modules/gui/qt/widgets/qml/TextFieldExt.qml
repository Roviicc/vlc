/*****************************************************************************
 * Copyright (C) 2022 VLC authors and VideoLAN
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

TextField {
    id: control

    Theme.colorSet: Theme.TextField

    Theme.focused: control.activeFocus
    Theme.hovered: control.hovered
    Theme.enabled: control.enabled

    selectedTextColor : Theme.fg.highlight
    selectionColor : Theme.bg.highlight
    color : Theme.fg.primary
    placeholderTextColor: Theme.fg.secondary

    font.pixelSize: VLCStyle.fontSize_normal

    verticalAlignment: Text.AlignVCenter

    property real radius: VLCStyle.button_radius

    // what is written can't be used, there is a message below the field
    property bool error: false

    background: Rectangle {
        implicitWidth: 200
        implicitHeight: VLCStyle.bannerButton_height
        border.width: control.activeFocus ? VLCStyle.focus_border : VLCStyle.border
        color: control.Theme.bg.primary
        border.color: (control.error && !control.activeFocus) ? control.Theme.fg.negative
                                                              : control.Theme.border
        border.pixelAligned: (radius < Number.EPSILON)
        radius: control.radius
    }

}
