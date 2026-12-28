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

import VLC.Dialogs
import VLC.MainInterface
import VLC.Style
import VLC.Util
import VLC.Widgets as Widgets

// What a page of the library displays when there is nothing to list
Widgets.EmptyState {
    id: root

    // the model that has nothing to give
    property var listModel: null

    property string emptyIcon: VLCIcons.ic_fluent_library_24_regular

    // the first line is the title
    property string emptyText: ""

    property bool canAddFolder: true

    // the page is not empty, it is only filtered
    readonly property bool filtered: !!(listModel?.searchPattern)

    readonly property var _lines: emptyText.split("\n")

    function clearFilter() {
        for (let item = root.parent; item; item = item.parent) {
            if (item.search instanceof SearchCtx) {
                item.search.askClear()
                return
            }
        }
    }

    function setCurrentItemFocus(reason) {
        // the button that has the focus in the page, if any
        Helpers.enforceFocus(root, reason)
    }

    iconTxt: filtered ? VLCIcons.ic_fluent_search_24_regular : emptyIcon
    text: filtered ? qsTr("No results") : _lines[0]
    hint: filtered ? "" : _lines.slice(1).join(" ")

    enabled: visible

    Keys.priority: Keys.AfterItem
    Keys.onPressed: (event) => root.Navigation.defaultKeyAction(event)

    Widgets.ButtonExt {
        id: clearButton

        visible: root.filtered
        focus: visible

        text: qsTr("Clear")

        onClicked: root.clearFilter()
    }

    Widgets.ActionButtonPrimary {
        id: addButton

        visible: !root.filtered && root.canAddFolder
        focus: visible

        iconTxt: VLCIcons.add
        text: qsTr("Add scanned folder")

        onClicked: DialogsProvider.addScannedFolder()
    }
}
