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
import QtQuick.Layouts
import QtQuick.Templates as T

import VLC.MainInterface
import VLC.Menus
import VLC.Style
import VLC.Util

// The way to the current page, the last item is the current page.
T.Control {
    id: root

    // [{ text: string, ... }]
    property var path: []

    signal itemSelected(int index, int reason)

    // the pages between the first one and the current one move to a menu, from the
    // left, when there is not enough room for them
    readonly property int _hiddenCount: {
        const last = path.length - 1
        if (last < 2)
            return 0

        let available = availableWidth - _itemWidth(0) - Math.min(_itemWidth(last), availableWidth / 2)

        let index = last - 1
        for (; index > 0; --index) {
            available -= _itemWidth(index)

            // the button of the menu needs some room too
            if (available < (index > 1 ? VLCStyle.icon_normal * 2 : 0))
                break
        }

        return index
    }

    function _itemWidth(index) {
        return fontMetrics.advanceWidth(path[index].text) + VLCStyle.margin_xxsmall * 4 + VLCStyle.icon_tableHeader
    }

    function _focusableItems() {
        const items = []
        for (let i = 0; i < repeater.count - 1; ++i) {
            const item = repeater.itemAt(i)
            if (!item)
                continue
            if (item.button.visible)
                items.push(item.button)
            if (item.menuButton.visible)
                items.push(item.menuButton)
        }
        return items
    }

    function _move(offset) {
        const items = _focusableItems()
        const index = items.findIndex(item => item.activeFocus) + offset
        if (index < 0 || index >= items.length)
            return false

        items[index].forceActiveFocus(offset > 0 ? Qt.TabFocusReason : Qt.BacktabFocusReason)
        return true
    }

    implicitWidth: row.implicitWidth
    implicitHeight: VLCStyle.dp(28, VLCStyle.scale)

    font.pixelSize: VLCStyle.fontSize_normal

    // align the text of the first button with the title
    leftInset: -VLCStyle.margin_xxsmall
    leftPadding: -VLCStyle.margin_xxsmall

    Accessible.role: Accessible.Grouping
    Accessible.name: qsTr("Address bar")

    Navigation.navigable: visible && path.length > 1

    onActiveFocusChanged: {
        if (activeFocus && !_focusableItems().some(item => item.activeFocus))
            _focusableItems()[0]?.forceActiveFocus(focusReason)
    }

    Keys.priority: Keys.AfterItem
    Keys.onPressed: (event) => {
        const forward = root.LayoutMirroring.enabled ? KeyHelper.matchLeft(event) : KeyHelper.matchRight(event)
        const backward = root.LayoutMirroring.enabled ? KeyHelper.matchRight(event) : KeyHelper.matchLeft(event)

        if ((backward && _move(-1)) || (forward && _move(1))) {
            event.accepted = true
            return
        }

        Navigation.defaultKeyAction(event)
    }

    Theme.colorSet: Theme.View

    FontMetrics {
        id: fontMetrics
        font: root.font
    }

    StringListMenu {
        id: menu

        ctx: MainCtx

        onSelected: (index) => root.itemSelected(index + 1, Qt.TabFocusReason)
    }

    component Separator: IconLabel {
        text: VLCIcons.chevron_right
        font.pixelSize: VLCStyle.icon_tableHeader
        color: root.Theme.fg.secondary
        verticalAlignment: Text.AlignVCenter

        Accessible.ignored: true
    }

    contentItem: RowLayout {
        id: row

        spacing: 0

        Repeater {
            id: repeater

            model: root.path

            delegate: RowLayout {
                id: item

                required property int index
                required property var modelData

                readonly property bool isLast: (index === repeater.count - 1)

                readonly property alias button: _button
                readonly property alias menuButton: _menuButton

                visible: isLast || index === 0 || index > root._hiddenCount

                spacing: 0

                Layout.fillWidth: isLast
                Layout.minimumWidth: 0

                TextToolButton {
                    id: _button

                    visible: !item.isLast

                    text: item.modelData.text

                    Theme.colorSet: Theme.View

                    contentItem: T.Label {
                        text: _button.text
                        font: _button.font
                        color: _button.hovered ? root.Theme.fg.primary : root.Theme.fg.secondary
                        verticalAlignment: Text.AlignVCenter
                        elide: Text.ElideMiddle

                        //button text is already exposed
                        Accessible.ignored: true
                    }

                    Layout.maximumWidth: root.width / 2

                    onClicked: root.itemSelected(item.index, focusReason)
                }

                Separator {
                    visible: !item.isLast
                }

                IconToolButton {
                    id: _menuButton

                    visible: item.index === 0 && root._hiddenCount > 0

                    Layout.preferredWidth: VLCStyle.icon_normal
                    Layout.preferredHeight: VLCStyle.icon_normal

                    text: VLCIcons.ellipsis
                    description: qsTr("Menu")

                    font.pixelSize: VLCStyle.icon_toolbar

                    onClicked: {
                        const names = root.path.slice(1, 1 + root._hiddenCount).map(entry => entry.text)
                        menu.popup(mapToGlobal(VLCStyle.isRtl ? width : 0, height + VLCStyle.margin_xxsmall), names)
                    }
                }

                Separator {
                    visible: _menuButton.visible
                }

                ListLabel {
                    visible: item.isLast

                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    leftPadding: VLCStyle.margin_xxsmall

                    text: item.isLast ? item.modelData.text : ""
                    font.pixelSize: root.font.pixelSize

                    color: root.Theme.fg.primary
                }
            }
        }
    }
}
