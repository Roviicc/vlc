/*****************************************************************************
 * Copyright (C) 2020 VLC authors and VideoLAN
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

import VLC.MainInterface
import VLC.Widgets as Widgets
import VLC.Util
import VLC.Style

Widgets.PageExt {
    id: root

    title: qsTr("Home")

    hasGridListMode: false
    isSearchable: false
    sortModel: null

    Accessible.role: Accessible.Client
    Accessible.name: qsTr("Home View")

    function setCurrentItemFocus(reason) {
        emptyState.forceActiveFocus(reason)
    }

    contentItem: FocusScope {
        Widgets.EmptyState {
            id: emptyState

            anchors.centerIn: parent
            width: Math.min(implicitWidth, parent.width - 2 * VLCStyle.margin_normal)

            focus: true

            iconTxt: VLCIcons.ic_fluent_folder_open_24_regular
            text: qsTr("Open File")
            hint: qsTr("The media library is off, so VLC only plays what you open.")

            Navigation.parentItem: root

            OpenFileSplitButton {
                focus: true
            }
        }
    }
}
