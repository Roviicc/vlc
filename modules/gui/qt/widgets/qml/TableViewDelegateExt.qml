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
import QtQuick.Layouts

import VLC.MainInterface
import VLC.Player
import VLC.Widgets as Widgets
import VLC.Style
import VLC.Util

T.Control {
    id: delegate

    // Properties
    required property int index
    required property var rowModel
    required property var sortModel
    required property Widgets.DragItem dragItem

    required property var contextMenu

    readonly property bool selected: (selectionModel?.selectedIndexesFlat.includes(index) ?? false)

    readonly property bool topContainsDrag: dropAreaLayout.higherDropArea.containsDrag
    readonly property bool bottomContainsDrag: dropAreaLayout.lowerDropArea.containsDrag
    readonly property bool containsDrag: (topContainsDrag || bottomContainsDrag)

    // The item is the one that is played
    readonly property bool isCurrent: {
        const mrl = rowModel?.mrl
        if (!mrl || !Player.isStarted)
            return false
        return Qt.url(mrl).toString() === Player.url.toString()
    }

    // Where the buttons are shown, see `TableViewExt`
    property bool actionsBeforeLast: false
    property real actionsWidth: VLCStyle.contextButton_width
    property bool hasFavorite: false

    required property real fixedColumnWidth
    required property real weightedColumnWidth

    readonly property point dragPosition: mapFromItem(dropAreaLayout,
                                                      dropAreaLayout.dragPosition.x,
                                                      dropAreaLayout.dragPosition.y)

    readonly property ItemSelectionModel selectionModel: delegate.ListView.view.selectionModel

    // Optional, used to show the drop indicator
    property alias isDropAcceptable: dropAreaLayout.isDropAcceptable

    // Optional, but required to drop a drag
    property alias acceptDrop: dropAreaLayout.acceptDrop

    property int _modifiersOnLastPress: Qt.NoModifier

    // When the play button was clicked, a double click must not play the item twice
    property real playTime: 0

    readonly property int _defaultContextMenuRequestID: index

    property int _contextMenuRequestID: -1

    property Item artworkTextureProvider

    signal rightClick(Item menuParent, var menuModel, point globalMousePos)
    signal itemDoubleClicked(var index, var model)

    signal selectAndFocus(int modifiers, int focusReason)

    signal favoriteToggled()

    Connections {
        target: contextMenu

        function onVisibleChanged() {
            if (!contextMenu.visible) _contextMenuRequestID = -1
        }
    }

    property Component defaultDelegate: TableRowDelegate {
        id: defaultDelId
        Widgets.ElidedText {

            anchors.fill: parent

            label: text
            showFullText: defaultDelId.currentlyFocused

            Widgets.ListLabel {
                id: text

                anchors.verticalCenter: parent.verticalCenter

                width: parent.width

                horizontalAlignment: defaultDelId.colModel.hCenterText ? Text.AlignHCenter : Text.AlignLeft

                text: defaultDelId.rowModel[defaultDelId.colModel.criteria] ?? ""

                font.weight: Font.Normal

                color: delegate.isCurrent ? defaultDelId.Theme.accent
                                          : defaultDelId.Theme.fg.secondary
            }
        }
    }
    // Settings

    hoverEnabled: true

    ListView.delayRemove: dragHandler.active

    Component.onCompleted: {
        Keys.menuPressed.connect(contextButton.clicked)
    }

    // Childs

    Theme.colorSet: Theme.Item

    Theme.focused: delegate.visualFocus
    Theme.hovered: delegate.hovered

    DragHandler {
        id: dragHandler

        acceptedDevices: PointerDevice.AllDevices & ~(PointerDevice.TouchScreen)

        target: null

        onActiveChanged: {
            if (dragItem) {
                if (active) {
                    if (!selected) {
                        delegate.selectionModel.select(index, ItemSelectionModel.ClearAndSelect)
                    }

                    dragItem.Drag.active = true
                } else {
                    dragItem.Drag.drop()
                }
            }
        }
    }

    TapHandler {
        acceptedDevices: PointerDevice.AllDevices & ~(PointerDevice.TouchScreen)

        acceptedButtons: Qt.LeftButton | Qt.RightButton

        onSingleTapped: (eventPoint, button) => {
            initialAction()

            if (!(delegate.selected && button === Qt.RightButton)) {
                const view = delegate.ListView.view
                delegate.selectionModel.updateSelection(point.modifiers, view.currentIndex, index)
                view.currentIndex = index
            }

            if (button === Qt.RightButton)
                delegate.rightClick(delegate, delegate.rowModel, eventPoint.globalPosition)
        }

        onDoubleTapped: (point, button) => {
            if (button === Qt.LeftButton && (Date.now() - delegate.playTime) > Application.styleHints.mouseDoubleClickInterval)
                delegate.itemDoubleClicked(delegate.index, delegate.rowModel)
        }

        Component.onCompleted: {
            canceled.connect(initialAction)
        }

        function initialAction() {
            delegate.forceActiveFocus(Qt.MouseFocusReason)
        }
    }

    DelegateTouchTapHandler {
        delegate: delegate

        onSingleTapped: (eventPoint, button) => {
            // initial action is handled in `DelegateTouchTapHandler`
            delegate.itemDoubleClicked(delegate.index, delegate.rowModel)
        }

        onDoubleTapped: (eventPoint, button) => {
            MainCtx.playerView = true
        }

        onContextMenuRequested: (index, globalPoint) => {
            delegate.rightClick(delegate, delegate.rowModel, globalPoint)
        }
    }

    background: AnimatedBackground {
        animationDuration: VLCStyle.duration_short
        enabled: delegate.Theme.initialized
        radius: VLCStyle.button_radius

        color: {
            if (delegate.selected || delegate.isCurrent)
                return delegate.Theme.bg.highlight
            // one row out of two is slightly darker, it helps to follow the line
            if ((delegate.index % 2) && !delegate.hovered && !delegate.visualFocus)
                return delegate.Theme.bg.secondary
            return delegate.Theme.bg.primary
        }
        border.color: visualFocus ? delegate.Theme.visualFocus : Qt.alpha(delegate.Theme.visualFocus, 0.0)
    }

    contentItem: Row {
        id: contentItemRow

        spacing: VLCStyle.column_spacing

        Repeater {
            model: delegate.sortModel

            //manually load the component as Loader is unable to pass initial/required properties
            Item {
                id: loader
                required property var modelData
                required property int index
                property TableRowDelegate item: null

                readonly property real extraWidth: (delegate.actionsBeforeLast && index === delegate.sortModel.length - 1) ? delegate.actionsWidth : 0

                onItemChanged: {
                    if (item) {
                        // `TableViewDelegateExt` uses the last sub-delegate that declares property `artworkTextureProvider`:
                        if (item.artworkTextureProvider !== undefined) {
                            delegate.artworkTextureProvider = Qt.binding(() => loader.item?.artworkTextureProvider ?? null)
                        }
                    }
                }

                width: extraWidth + columnWidth

                readonly property real columnWidth: {
                    if (!!modelData.size)
                        return modelData.size * delegate.fixedColumnWidth
                    else if (!!modelData.weight)
                        return modelData.weight * delegate.weightedColumnWidth
                    else
                        return 0
                }
                height: parent.height

                Component.onCompleted: {
                    const del = modelData.model.colDelegate || delegate.defaultDelegate
                    // https://doc.qt.io/qt-6/qqmlincubator.html#details
                    const incubator = del.incubateObject(loader, {
                            rowModel: Qt.binding(() => delegate.rowModel),
                            colModel: Qt.binding(() => loader.modelData.model),
                            index: Qt.binding(() => delegate.index),
                            currentlyFocused: Qt.binding(() => delegate.visualFocus),
                            selected: Qt.binding(() => delegate.selected),
                            containsMouse: Qt.binding(() => delegate.hovered),
                            delegate: delegate,
                            x: Qt.binding(() => loader.LayoutMirroring.enabled ? 0 : loader.extraWidth),
                            width: Qt.binding(() => loader.columnWidth),
                            height: Qt.binding(() => loader.height),
                        }, 1 /* QQmlIncubator::AsynchronousIfNested */
                    )

                    // https://doc.qt.io/qt-6/qml-qtqml-component.html#incubateObject-method
                    if (incubator.status !== Component.Ready) {
                        incubator.onStatusChanged = function(status) {
                            if (status === Component.Ready) {
                                loader.item = incubator.object
                            }
                        }
                    } else {
                        loader.item = incubator.object
                    }
                }
                Component.onDestruction: {
                    item?.destroy()
                }
            }
        }
    }

    Row {
        id: actions

        // before the last column, or at the end of the row
        x: {
            let pos = delegate.width - delegate.rightPadding - width
            if (delegate.actionsBeforeLast) {
                const last = delegate.sortModel[delegate.sortModel.length - 1]
                pos -= (last.size ?? 0) * delegate.fixedColumnWidth
            }
            return delegate.LayoutMirroring.enabled ? (delegate.width - pos - width) : pos
        }

        anchors.verticalCenter: parent.verticalCenter

        width: delegate.actionsWidth
        layoutDirection: Qt.RightToLeft

        readonly property bool shown: delegate.hovered || delegate.visualFocus || _menuShown

        readonly property bool _menuShown: !!delegate.contextMenu
                                           && ((delegate.contextMenu.currentRequest ?? delegate._defaultContextMenuRequestID)
                                                    === delegate._contextMenuRequestID)
                                           && !!delegate.contextMenu.visible

        Widgets.IconToolButton {
            id: contextButton

            width: VLCStyle.contextButton_width
            height: width

            text: VLCIcons.ellipsis

            description: qsTr("Menu")

            visible: !!delegate.contextMenu
            opacity: actions.shown ? 1.0 : 0.0

            hoverEnabled: true

            onClicked: {
                if (!delegate.selected)
                    delegate.selectAndFocus(Qt.NoModifier, Qt.MouseFocusReason)

                const pos = contextButton.mapToGlobal(VLCStyle.margin_xsmall, contextButton.height / 2 + VLCStyle.fontHeight_normal)
                const selectionIndexes = delegate.ListView.view.selectionModel.selectedIndexes

                delegate._contextMenuRequestID
                        = delegate.contextMenu.tableView_popup(delegate.index, selectionIndexes, pos)
                            ?? delegate._defaultContextMenuRequestID
            }

            activeFocusOnTab: false
        }

        Widgets.IconToolButton {
            id: favoriteButton

            readonly property bool favorite: !!delegate.rowModel?.isFavorite

            width: VLCStyle.contextButton_width
            height: width

            visible: delegate.hasFavorite
            // the favorites always show it
            opacity: (actions.shown || favorite) ? 1.0 : 0.0

            text: favorite ? VLCIcons.heart_filled : VLCIcons.heart
            color: favorite ? Theme.accent : Theme.fg.primary

            description: favorite ? qsTr("Remove from favorites") : qsTr("Add to favorites")

            Accessible.checkable: true
            Accessible.checked: favorite

            onClicked: delegate.favoriteToggled()

            activeFocusOnTab: false
        }
    }

    Widgets.ListViewExt.VerticalDropAreaLayout {
        id: dropAreaLayout
        anchors.fill: parent

        index: delegate.index
        view: delegate.ListView.view
    }
}
