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
import QtQuick.Templates as T
import QtQuick.Layouts
import QtQuick.Window

import VLC.MainInterface
import VLC.Style
import VLC.PlayerControls
import VLC.Playlist
import VLC.Widgets as Widgets
import VLC.Menus as Menus
import VLC.Util

FocusScope {
    id: root

    // Properties

    // For now, used for d&d functionality
    // Not strictly necessary to set
    property Item plListView

    property int topMargin: 0
    property int sideMargin: 0

    property string title

    property bool showCSD: false
    property bool showToolbar: false
    property bool pinControls: false

    // The controls are above a video, whatever its colors are
    property bool overVideo: false

    property bool playlistVisible: false

    // The back button, the title and the buttons on the right
    readonly property bool _showControls: !pinControls || !showToolbar

    readonly property bool _small: width < VLCStyle.dp(560, VLCStyle.scale)

    // Space around the controls
    readonly property int _margin: {
        if (pinControls)
            return 0
        if (overVideo && !_small)
            return VLCStyle.margin_normal
        return VLCStyle.margin_xsmall
    }

    readonly property int _controlsHeight: overVideo ? VLCStyle.dp(44, VLCStyle.scale)
                                                     : VLCStyle.dp(40, VLCStyle.scale)

    // The first line is for the classic menu
    readonly property int _toolbarHeight: showToolbar ? Math.max(menubar.implicitHeight, VLCStyle.dp(32, VLCStyle.scale))
                                                      : 0

    // Height from the top of the window to the end of the controls
    readonly property int reservedHeight: topMargin
                                          + _toolbarHeight
                                          + (_showControls ? (_margin + _controlsHeight) : 0)

    // Signals

    signal togglePlaylistVisibility()
    signal requestLockUnlockAutoHide(bool lock)
    signal backRequested()

    ///incomming signal to request all menu and popup to close
    signal forceUnlock()

    // Settings

    implicitHeight: reservedHeight

    Theme.colorSet: Theme.Window

    Accessible.role: Accessible.ToolBar
    Accessible.name: qsTr("Player topbar")
    AccessibleCompat.id: "playerTopBar"

    // Children

    component Pill: Rectangle {
        radius: height / 2

        color: VLCStyle.playerPanelColor

        visible: root.overVideo

        // Don't let the video react to the mouse there
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.RightButton
            hoverEnabled: true
            cursorShape: undefined
        }
    }

    //drag and dbl click the titlebar in CSD mode
    Loader {
        id: tapNDrag

        anchors.fill: parent
        active: root.showCSD
        source: "qrc:///qt/qml/VLC/Widgets/CSDTitlebarTapNDrapHandler.qml"

        Connections {
            target: tapNDrag.item
            enabled: tapNDrag.status === Loader.Ready
            function onCsdMenuVisibleChanged() {
                root.requestLockUnlockAutoHide(tapNDrag.item.csdMenuVisible)
            }
        }
    }

    // Classic menu

    Rectangle {
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right

        height: root.topMargin + root._toolbarHeight

        // the menu has to be readable above the video
        visible: root.showToolbar && root.overVideo

        color: VLCStyle.playerPanelColor
    }

    Menus.Menubar {
        id: menubar

        anchors.left: parent.left
        anchors.leftMargin: root.sideMargin
        anchors.right: csdDecorations.active ? csdDecorations.left : parent.right

        y: root.topMargin + (root._toolbarHeight - height) / 2

        height: implicitHeight

        visible: root.showToolbar
        enabled: root.showToolbar

        onHoveredChanged: root.requestLockUnlockAutoHide(hovered)
        onMenuOpenedChanged: root.requestLockUnlockAutoHide(menuOpened)
    }

    // Back button and title

    Item {
        id: leftGroup

        readonly property int _padding: root.overVideo ? VLCStyle.margin_xxsmall : 0

        anchors.left: parent.left
        anchors.leftMargin: root.sideMargin + (root.pinControls ? VLCStyle.margin_xsmall : root._margin)

        y: root.topMargin + root._toolbarHeight + root._margin

        width: backBtn.width + _padding * 2
               + (titleText.visible ? (titleText.width + VLCStyle.margin_small) : 0)
        height: root._controlsHeight

        visible: root._showControls

        Pill {
            anchors.fill: parent
        }

        Widgets.IconToolButton {
            id: backBtn

            anchors.verticalCenter: parent.verticalCenter
            anchors.left: parent.left
            anchors.leftMargin: leftGroup._padding

            width: VLCStyle.bannerButton_width
            height: VLCStyle.bannerButton_height

            objectName: "IconToolButton"
            font.pixelSize: VLCStyle.icon_banner
            text: VLCIcons.back
            description: qsTr("Back")

            overVideo: root.overVideo

            AccessibleCompat.id: "topBarBackButton"

            focus: true

            Navigation.parentItem: root
            Navigation.rightItem: playlistButton
            onClicked: root.backRequested()

            onHoveredChanged: root.requestLockUnlockAutoHide(hovered)
        }

        Widgets.MenuLabel {
            id: titleText

            readonly property int _maximumWidth: {
                const space = VLCStyle.isRtl ? (leftGroup.x + leftGroup.width - rightGroup.x - rightGroup.width)
                                             : (rightGroup.x - leftGroup.x)
                const limit = space - leftGroup._padding - backBtn.width
                              - VLCStyle.margin_small - VLCStyle.margin_normal

                return Math.max(0, Math.min(limit, root.width / 2))
            }

            anchors.left: backBtn.right
            anchors.leftMargin: VLCStyle.margin_xxsmall
            anchors.verticalCenter: parent.verticalCenter

            width: Math.min(implicitWidth, _maximumWidth)

            // the title of a music is shown below its cover
            visible: root.overVideo && !root._small && text.length > 0

            text: root.title
            color: root.Theme.fg.primary
        }
    }

    // Title when the controls are around the video

    Widgets.MenuLabel {
        id: centerTitleText

        readonly property Item _leftItem: VLCStyle.isRtl ? rightGroup : leftGroup
        readonly property Item _rightItem: VLCStyle.isRtl ? leftGroup : rightGroup
        readonly property real _leftLimit: _leftItem.x + _leftItem.width + VLCStyle.margin_small
        readonly property real _rightLimit: _rightItem.x - VLCStyle.margin_small

        // in the center of the window if there is enough room
        x: Math.max(_leftLimit, Math.min((root.width - width) / 2, _rightLimit - width))
        y: leftGroup.y

        width: Math.max(0, Math.min(implicitWidth, _rightLimit - _leftLimit))
        height: leftGroup.height

        visible: root.pinControls && root._showControls && !root.overVideo

        verticalAlignment: Text.AlignVCenter

        text: root.title
        color: root.Theme.fg.primary
    }

    // Play Queue, menu, and buttons of the window

    Item {
        id: rightGroup

        readonly property int _padding: root.overVideo ? VLCStyle.margin_xxsmall : 0

        // The buttons of the window are on the first line when there is a classic menu
        readonly property bool _hasCSD: root.showCSD && !root.showToolbar

        anchors.right: parent.right
        anchors.rightMargin: root.sideMargin + ((root.pinControls && !_hasCSD) ? VLCStyle.margin_xsmall : root._margin)

        y: leftGroup.y

        width: buttonsRow.width + _padding * 2
               + (_hasCSD ? (csdDecorations.width + VLCStyle.margin_xxsmall) : 0)
        height: root._controlsHeight

        visible: root._showControls

        Pill {
            anchors.fill: parent
        }

        Row {
            id: buttonsRow

            anchors.left: parent.left
            anchors.leftMargin: rightGroup._padding
            anchors.verticalCenter: parent.verticalCenter

            spacing: VLCStyle.margin_xxsmall

            PlaylistPane.PlaylistToggleButton {
                id: playlistButton

                objectName: ControlListModel.PLAYLIST_BUTTON
                font.pixelSize: VLCStyle.icon_banner
                text: VLCIcons.playlist
                description: qsTr("Play Queue")

                AccessibleCompat.id: "topBarPlayqueueButton"

                width: VLCStyle.bannerButton_width
                height: VLCStyle.bannerButton_height

                overVideo: root.overVideo
                opened: root.playlistVisible

                plListView: root.plListView

                Navigation.parentItem: root
                Navigation.leftItem: backBtn
                Navigation.rightItem: menuSelector.visible ? menuSelector : null

                onClicked: root.togglePlaylistVisibility()

                Accessible.onToggleAction: root.togglePlaylistVisibility()

                onHoveredChanged: root.requestLockUnlockAutoHide(hovered)
            }

            Widgets.IconToolButton {
                id: menuSelector

                visible: !root.showToolbar
                enabled: visible
                font.pixelSize: VLCStyle.icon_banner

                width: VLCStyle.bannerButton_width
                height: VLCStyle.bannerButton_height

                text: VLCIcons.more
                description: qsTr("Menu")

                AccessibleCompat.id: "topBarMenuButton"

                overVideo: root.overVideo
                opened: contextMenu.shown

                Navigation.parentItem: root
                Navigation.leftItem: playlistButton

                onClicked: contextMenu.popup(this.mapToGlobal(VLCStyle.isRtl ? width : 0, height))

                onHoveredChanged: root.requestLockUnlockAutoHide(hovered)

                Menus.QmlGlobalMenu {
                    id: contextMenu

                    ctx: MainCtx

                    onAboutToShow: root.requestLockUnlockAutoHide(true)
                    onAboutToHide: root.requestLockUnlockAutoHide(false)
                }

                Connections {
                    target: root

                    function onForceUnlock() {
                        contextMenu.close()
                    }
                }
            }
        }
    }

    Loader {
        id: csdDecorations

        x: {
            if (!rightGroup._hasCSD)
                return VLCStyle.isRtl ? 0 : (root.width - width)
            return rightGroup.x + (VLCStyle.isRtl ? rightGroup._padding
                                                  : (rightGroup.width - rightGroup._padding - width))
        }
        y: rightGroup._hasCSD ? (rightGroup.y + (rightGroup.height - height) / 2)
                              : (root.showToolbar ? 0 : rightGroup.y)

        focus: false

        height: {
            if (root.showToolbar)
                return root.topMargin + root._toolbarHeight
            return root.overVideo ? VLCStyle.bannerButton_height : root._controlsHeight
        }

        active: root.showCSD
        enabled: root.showCSD
        visible: root.showCSD
        source:  VLCStyle.palette.hasCSDImage
            ? "qrc:///qt/qml/VLC/Widgets/CSDThemeButtonSet.qml"
            : "qrc:///qt/qml/VLC/Widgets/CSDWindowButtonSet.qml"

        Binding {
            target: csdDecorations.item
            property: "radius"
            // the buttons are round like the other ones
            when: !!csdDecorations.item && !VLCStyle.palette.hasCSDImage
            value: root.overVideo ? VLCStyle.bannerButton_height / 2 : 0
        }

        Connections {
            target: csdDecorations.item
            enabled: csdDecorations.status === Loader.Ready
            function onButtonHoveredChanged() { root.requestLockUnlockAutoHide(csdDecorations.item.buttonHovered) }
        }
    }
}
