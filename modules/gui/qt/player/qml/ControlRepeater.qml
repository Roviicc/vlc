/*****************************************************************************
 * Copyright (C) 2023 VLC authors and VideoLAN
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
import VLC.PlayerControls as PC
import VLC.Style
import VLC.Widgets as Widgets

Repeater {
    id: repeater

    property int alignment: Qt.AlignVCenter

    // The controls are above a video, whatever its colors are
    property bool overVideo: false

    // Show the play button as the main action
    property bool prominentPlay: false

    // How much room is missing: controls that are less used are hidden from level 1 to 3
    property int compactLevel: 0

    // Space between the controls
    property real spacing: 0

    property real availableWidth: Number.MAX_VALUE
    property real availableHeight: Number.MAX_VALUE

    // Level from which a control is hidden, these can also be found in the menu of the player
    function _hidingLevel(id : int) : int {
        switch (id) {
        case PC.ControlListModel.RENDERER_BUTTON:
            return 1
        case PC.ControlListModel.PLAYBACK_SPEED_BUTTON:
        case PC.ControlListModel.BOOKMARK_BUTTON:
        case PC.ControlListModel.EXTENDED_BUTTON:
        case PC.ControlListModel.SKIP_BACK_BUTTON:
        case PC.ControlListModel.SKIP_FW_BUTTON:
        case PC.ControlListModel.RANDOM_BUTTON:
        case PC.ControlListModel.LOOP_BUTTON:
        case PC.ControlListModel.FULLSCREEN_BUTTON:
            return 3
        default:
            return 4
        }
    }

    // Incremented when a control is loaded, its size is not known before
    property int _loadedCount: 0

    function _requiredWidth(index : int) : real {
        _loadedCount // dependency

        let required = 0

        for (let i = 0; i <= index; ++i) {
            const control = repeater.itemAt(i)
            if (control && !control.hiddenWhenCompact)
                required += Math.max(0, control.Layout.minimumWidth) + (i < index ? repeater.spacing : 0)
        }

        // The menu gives access to what is hidden, so keep some room for it
        const last = repeater.itemAt(repeater.count - 1)
        if (last && last.isMenu && index < (repeater.count - 1))
            required += Math.max(0, last.Layout.minimumWidth) + repeater.spacing

        return required
    }

    signal requestLockUnlockAutoHide(bool lock)
    signal menuOpened(var menu)
    ///incomming signal to request all menu and popup to close
    signal forceUnlock()

    // NOTE: We apply the 'navigation chain' after adding the item.
    onItemAdded: (index, item) => {
        item.applyNavigation()
    }

    onItemRemoved: (index, item) => {
        // NOTE: We update the 'navigation chain' after removing the item.
        item.removeNavigation()

        item.recoverFocus(index)
    }

    delegate: Loader {
        id: loader

        // Settings

        source: targetSource

        readonly property url targetSource: PlayerControlbarControls.control(model.id).source

        onTargetSourceChanged: {
            source = targetSource
        }

        focus: (index === 0)

        readonly property bool hiddenWhenCompact: repeater.compactLevel >= repeater._hidingLevel(model.id)

        readonly property bool isMenu: (model.id === PC.ControlListModel.MENU_BUTTON)

        Layout.fillWidth: (item && item.Layout.minimumWidth > 0)
        Layout.minimumWidth: Layout.fillWidth ? item.Layout.minimumWidth : (item ? item.implicitWidth : -1)
        Layout.maximumWidth: Layout.fillWidth ? (item ? item.implicitWidth : -1) : -1

        Layout.minimumHeight: 0
        Layout.maximumHeight: Math.min((item && item.implicitHeight <= 0) ? Number.MAX_VALUE : item.implicitHeight, repeater.availableHeight)
        Layout.fillHeight: true

        Layout.alignment: repeater.alignment

        onStatusChanged: {
            if (status === Loader.Error) {
                const fallback = "qrc:///qt/qml/VLC/PlayerControls/Fallback.qml"
                console.assert(loader.source !== fallback)
                loader.setSource(fallback, { type: PC.Fallback.Broken })
            }
        }

        Binding on visible {
            delayed: true // this is important
            when: condition || loader.hiddenWhenCompact
            value: {
                if (loader.hiddenWhenCompact)
                    return false
                else if (condition)
                    return (loader.isMenu ? loader.Layout.minimumWidth
                                          : repeater._requiredWidth(index)) <= repeater.availableWidth
                else
                    return true;
            }

            property bool condition: false

            Binding on condition {
                delayed: true
                value: (loader.status === Loader.Ready) &&
                       (loader.Layout.minimumWidth > 0) &&
                       (repeater.availableWidth < Number.MAX_VALUE)
            }
        }

        // Events

        onActiveFocusChanged: {
            if (activeFocus && !item?.focus) {
                recoverFocus()
            }
        }

        onLoaded: {
            // control should not request focus if they are not enabled:
            item.focus = Qt.binding(function() { return item.enabled && item.visible })

            // navigation parent of control is always controlLayout
            // so it can be set here unlike leftItem and rightItem:
            item.Navigation.parentItem = repeater

            // make the icon buttons easy to reach
            if (item instanceof Widgets.IconToolButton)
                item.padding = Qt.binding(() => VLCStyle.margin_xsmall)

            if (item.overVideo !== undefined)
                item.overVideo = Qt.binding(() => repeater.overVideo)

            if (item.prominent !== undefined)
                item.prominent = Qt.binding(() => repeater.prominentPlay)

            if (item.compact !== undefined)
                item.compact = Qt.binding(() => repeater.compactLevel >= 2)

            ++repeater._loadedCount

            if (typeof item.activeFocusOnTab === "boolean")
                item.activeFocusOnTab = true

            item.visible = Qt.binding(function() { return loader.visible })

            if (item.requestLockUnlockAutoHide)
                item.requestLockUnlockAutoHide.connect(repeater.requestLockUnlockAutoHide)

            if (item.menuOpened)
                item.menuOpened.connect(repeater.menuOpened)

            if (item.forceUnlock)
                repeater.forceUnlock.connect(item.forceUnlock)

            //can't connect to enabledChanged in a Connections
            item.onEnabledChanged.connect(() => {
                if (loader.activeFocus && !item.enabled) // Loader has focus but item is not enabled
                    recoverFocus()
            })
        }

        // Connections

        Connections {
            target: item

            enabled: loader.status === Loader.Ready

            function onVisibleChanged() {
                if (loader.activeFocus && !item.visible)
                    recoverFocus()
            }
        }

        // Functions

        function applyNavigation() {
            if (item === null) return

            const itemLeft  = repeater.itemAt(index - 1)
            const itemRight = repeater.itemAt(index + 1)

            if (itemLeft) {
                const componentLeft = itemLeft.item

                if (componentLeft)
                {
                    item.Navigation.leftItem = componentLeft

                    componentLeft.Navigation.rightItem = item
                }
            }

            if (itemRight) {
                const componentRight = itemRight.item

                if (componentRight)
                {
                    item.Navigation.rightItem = componentRight

                    componentRight.Navigation.leftItem = item
                }
            }
        }

        function removeNavigation() {
            if (item === null) return

            const itemLeft = repeater.itemAt(index - 1)

            // NOTE: The current item was removed from the repeater so we test against the
            //       same index.
            const itemRight = repeater.itemAt(index)

            if (itemLeft) {
                if (itemRight) {
                    itemLeft.item.Navigation.rightItem = itemRight.item
                    itemRight.item.Navigation.leftItem = itemLeft.item
                }
                else
                    itemLeft.item.Navigation.rightItem = null
            }
            else if (itemRight) {
                itemRight.item.Navigation.leftItem = null
            }
        }

        function recoverFocus(_index) {
            if (item === null) return

            const controlLayout = repeater.Navigation.parentItem

            if (!controlLayout || !controlLayout.visible)
                return

            if (_index === undefined)
                _index = index

            for (let i = 1; i <= Math.max(_index, repeater.count - (_index + 1)); ++i) {
                 if (i <= _index) {
                     const leftItem = repeater.itemAt(_index - i)

                     if (_focusIfFocusable(leftItem))
                         return
                 }

                 if (_index + i <= repeater.count - 1) {
                     const rightItem = repeater.itemAt(_index + i)

                     if (_focusIfFocusable(rightItem))
                         return
                 }
            }

            // focus to other alignment if focusable control
            // in the same alignment is not found:
            if (!!controlLayout.Navigation.rightItem) {
                controlLayout.Navigation.defaultNavigationRight()
            } else if (!!controlLayout.Navigation.leftItem) {
                controlLayout.Navigation.defaultNavigationLeft()
            } else if (controlLayout.altFocusAction) {
                controlLayout.altFocusAction()
            }
        }

        // Private

        function _focusIfFocusable(_loader) {
            if (_loader?.item?.focus) {
                if (item.focusReason !== undefined)
                    _loader.item.forceActiveFocus(item.focusReason)
                else {
                    console.warn("focusReason is not available in %1!".arg(item))
                    _loader.item.forceActiveFocus()
                }
                return true
            } else {
                return false
            }
        }
    }
}
