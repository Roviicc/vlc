/*****************************************************************************
 * Copyright (C) 2021 VLC authors and VideoLAN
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
import QtQuick.Templates as T


import VLC.Widgets as Widgets
import VLC.Style
import VLC.Player
import VLC.Util

Widgets.IconToolButton {
    id: root

    // Proprerties

    readonly property var _parentItem: {
        if ((typeof rootPlayer !== 'undefined') && rootPlayer)
            return rootPlayer
        else if ((typeof g_mainDisplay !== 'undefined') && g_mainDisplay)
            return g_mainDisplay
        else
            return null // the page is being closed, or the toolbar editor
    }

    // Signals

    signal requestLockUnlockAutoHide(bool lock)
    signal menuOpened(var menu)

    // Settings

    text: VLCIcons.audiosub

    opened: menuLoader.item?.visible ?? false

    enabled: menuLoader.status === Loader.Ready

    description: qsTr("Languages and tracks")

    AccessibleCompat.id: "langButton"

    // Events

    property int _popupFocusReason: Qt.OtherFocusReason

    onClicked: {
        if (menuLoader.item.visible) {
            menuLoader.item.close()
        } else {
            _popupFocusReason = focusReason
            menuLoader.item.open()
        }
    }

    // Children

    Loader {
        id: menuLoader

        sourceComponent: TracksMenu {
            id: menu

            parent: root

            // popups inherit from their window, follow the button
            Theme.palette: root.Theme.palette

            readonly property rect _viewRect: (visible && root._parentItem)
                ? root.mapFromItem(root._parentItem,
                    Qt.rect(0, 0, root._parentItem.width, root._parentItem.positionSliderY))
                : Qt.rect(0, 0, 0, 0)

            maximumWidth: (root._parentItem?.width ?? 0) - VLCStyle.margin_xsmall * 2
            maximumHeight: (root._parentItem?.positionSliderY ?? 0) - VLCStyle.margin_xsmall

            // above the controls, next to the button
            x: Helpers.clamp(-VLCStyle.margin_xsmall,
                             _viewRect.x + VLCStyle.margin_xsmall,
                             _viewRect.x + _viewRect.width - width - VLCStyle.margin_xsmall)
            y: _viewRect.y + _viewRect.height - height
            z: 1

            focus: true
            closePolicy: T.Popup.CloseOnEscape | T.Popup.CloseOnPressOutsideParent

            onOpened: {
                root.requestLockUnlockAutoHide(true)
                root.menuOpened(menu)
            }

            onClosed: {
                root.requestLockUnlockAutoHide(false)
                Helpers.enforceFocus(root, root._popupFocusReason)
                root.menuOpened(null)
            }
        }
    }

    function forceUnlock() {
        if((menuLoader)&&(menuLoader.item))
            menuLoader.item.close()
    }
}
