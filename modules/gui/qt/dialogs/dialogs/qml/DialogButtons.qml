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
import VLC.Widgets as Widgets

// The buttons at the end of a dialog, on several lines when there is no room
FocusScope {
    id: root

    default property alias buttons: flow.data

    implicitWidth: {
        let size = 0
        let count = 0
        for (const button of flow.children) {
            if (!button.visible)
                continue
            size += button.implicitWidth
            ++count
        }
        return size + Math.max(0, count - 1) * flow.spacing
    }

    implicitHeight: flow.implicitHeight

    Flow {
        id: flow

        anchors.right: parent.right

        width: Math.min(root.implicitWidth, root.width)

        spacing: VLCStyle.margin_xsmall
    }
}
