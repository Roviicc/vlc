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
import QtQml.Models

import VLC.MainInterface
import VLC.Widgets as Widgets
import VLC.Util
import VLC.Style

T.ItemDelegate {
    id: root

    // Properties

    required property Item view

    property real pictureWidth: VLCStyle.colWidth(1)
    property real pictureHeight: pictureWidth
    property int titleTopMargin: VLCStyle.gridItemTitle_topMargin
    property int subtitleTopMargin: VLCStyle.gridItemSubtitle_topMargin
    property Item dragItem: null

    readonly property int selectedBorderWidth: VLCStyle.gridItemSelectedBorder

    property int _modifiersOnLastPress: Qt.NoModifier

    // When the play button was clicked, a double click must not play the item twice
    property real _playTime: 0

    function _justPlayed() {
        return (Date.now() - _playTime) <= Application.styleHints.mouseDoubleClickInterval
    }

    // if true, texts are horizontally centered, provided it can fit in pictureWidth
    property bool textAlignHCenter: false

    // if the item is selected
    property bool selected: false

    // if the file was moved or deleted
    property bool missing: false

    // Aliases

    property alias mediaCover: picture

    property alias image: picture.source
    property alias cacheImage: picture.cacheImage
    property alias fallbackImage: picture.fallbackImageSource

    property alias fillMode: picture.fillMode

    property alias title: titleLabel.text
    property alias subtitle: subtitleTxt.text
    property alias subtitleVisible: subtitleTxt.visible
    property alias playCoverShowPlay: picture.playCoverShowPlay
    property alias implicitPlayCoverShowPlay: picture.implicitPlayCoverShowPlay
    property alias playIconSize: picture.playIconSize
    property alias pictureRadius: picture.radius
    property alias effectiveRadius: picture.effectiveRadius
    property alias pictureOverlay: picture.imageOverlay

    // show the button of the context menu when the item is hovered
    property bool showMenuButton: true

    // a folder or a service: there is no play button, its icon stays readable
    property bool opensPage: false

    readonly property bool _keepIcon: opensPage && root.image.toString() === ""

    property alias artworkTextureProvider: picture.textureProvider

    // Signals

    signal playClicked
    signal addToPlaylistClicked
    signal itemClicked(int modifier, bool select)
    signal itemDoubleClicked(int modifier)
    signal contextMenuButtonClicked(Item menuParent, point globalMousePos)

    // Settings

    implicitWidth: layout.implicitWidth
    implicitHeight: layout.implicitHeight

    width: Math.round(implicitWidth)
    height: Math.round(implicitHeight)

    highlighted: (hovered || visualFocus)

    Accessible.role: Accessible.Cell
    Accessible.name: title
    Accessible.selected: root.selected
    Accessible.onPressAction: root.playClicked()

    Keys.onMenuPressed: root.contextMenuButtonClicked(picture, root.mapToGlobal(VLCStyle.isRtl ? root.width : 0, root.height))

    // the button would take it
    Keys.onSpacePressed: (event) => {
        event.accepted = MainCtx.sendPlaybackKey(event.key, event.modifiers)
    }

    Component.onCompleted: {
        // Qt Quick AbstractButton sets a cursor for itself, unset it so that if the view has
        // busy cursor, it is visible over the delegate:
        MainCtx.unsetCursor(this)
    }

    // States

    states: [
        State {
            name: "highlighted"
            when: highlighted

            PropertyChanges {
                scrim.opacity: 1.0
                picture.implicitPlayCoverShowPlay: true
            }
        }
    ]

    transitions: [
        Transition {
            from: ""
            to: "highlighted"
            // reversible: true // doesn't work

            SequentialAnimation {
                PropertyAction {
                    target: picture
                    property: "implicitPlayCoverShowPlay"
                }

                NumberAnimation {
                    properties: "opacity"
                    duration: VLCStyle.duration_short
                    easing.type: Easing.OutQuad
                }
            }
        },

        Transition {
            from: "highlighted"
            to: ""

            SequentialAnimation {
                PropertyAction {
                    target: picture
                    property: "implicitPlayCoverShowPlay"
                }

                NumberAnimation {
                    properties: "opacity"
                    duration: VLCStyle.duration_short
                    easing.type: Easing.OutQuad
                }
            }
        }
    ]

    // Childs

    Theme.colorSet: Theme.Item

    Theme.focused: root.visualFocus
    Theme.hovered: root.hovered

    DragHandler {
        id: dragHandler

        acceptedDevices: PointerDevice.AllDevices & ~(PointerDevice.TouchScreen)

        target: null

        onActiveChanged: {
            if (dragItem) {
                if (active && !selected) {
                    root.itemClicked(root._modifiersOnLastPress, true)
                }

                if (active)
                    dragItem.Drag.active = true
                else
                    dragItem.Drag.drop()
            }
        }
    }

    TapHandler {
        acceptedDevices: PointerDevice.AllDevices & ~(PointerDevice.TouchScreen)

        acceptedButtons: Qt.RightButton | Qt.LeftButton

        onSingleTapped: (eventPoint, button) => {
            initialAction()

            // FIXME: The signals are messed up in this item.
            //        Right click does not fire itemClicked?
            if (button === Qt.RightButton)
                contextMenuButtonClicked(picture, eventPoint.globalPosition);
            else
                root.itemClicked(point.modifiers, true);
        }

        onDoubleTapped: (eventPoint, button) => {
            if (button === Qt.LeftButton && !root._justPlayed())
                root.itemDoubleClicked(point.modifiers)
        }

        Component.onCompleted: {
            canceled.connect(initialAction)
        }

        function initialAction() {
            _modifiersOnLastPress = point.modifiers

            root.forceActiveFocus(Qt.MouseFocusReason)
        }
    }

    DelegateTouchTapHandler {
        delegate: root

        onSingleTapped: (eventPoint, button) => {
            // initial action is handled in `DelegateTouchTapHandler`
            root.itemClicked(Qt.NoModifier, false)
            root.itemDoubleClicked(Qt.NoModifier)
        }

        onDoubleTapped: (eventPoint, button) => {
            root.playClicked()
        }

        onContextMenuRequested: (index, globalPoint) => {
            root.contextMenuButtonClicked(picture ?? null, globalPoint)
        }
    }

    background: AnimatedBackground {
        width: root.width + (selectedBorderWidth * 2)
        height: root.height + (selectedBorderWidth * 2)

        x: - selectedBorderWidth
        y: - selectedBorderWidth

        enabled: root.Theme.initialized

        //don't show the backgroud unless selected
        color: root.selected ? root.Theme.bg.highlight : Qt.alpha(root.Theme.bg.highlight, 0.0)
        border.color: visualFocus ? root.Theme.visualFocus : Qt.alpha(root.Theme.visualFocus, 0.0)

        radius: Math.min(root.pictureRadius + selectedBorderWidth, VLCStyle.panel_radius)
    }

    contentItem: ColumnLayout {
        id: layout

        spacing: 0

        Widgets.MediaCover {
            id: picture

            implicitPlayCoverShowPlay: false
            radius: VLCStyle.gridCover_radius
            color: root.Theme.bg.secondary

            Layout.preferredWidth: root.width
            Layout.preferredHeight: (root.pictureHeight / root.pictureWidth) * root.width
            Layout.alignment: Qt.AlignCenter

            pictureWidth: root.pictureWidth
            pictureHeight: root.pictureHeight

            onPlayIconClicked: (point) => {
                if (root._justPlayed())
                    return
                root._playTime = Date.now()

                // emulate a mouse click before delivering the play signal as to select the item
                // this helps in updating the selection and restore of initial index in the parent views
                root.itemClicked(point.modifiers, true)
                root.playClicked()
            }

            Connections {
                target: root.GridView

                function onReused() {
                    picture.reinitialize()
                }
                function onPooled() {
                    picture.releaseResources()
                }
             }

            Loader {
                anchors.fill: parent

                active: root.missing

                sourceComponent: Widgets.MissingCover {
                    radius: picture.radius
                    iconSize: VLCStyle.icon_normal
                }
            }

            // only visible when the item is hovered or focused
            Item {
                id: scrim

                anchors.fill: parent

                // below the play button
                z: 1

                visible: opacity > 0
                opacity: 0

                Rectangle {
                    anchors.fill: parent

                    radius: picture.radius

                    color: root._keepIcon ? Qt.alpha(root.Theme.fg.primary, 0.08)
                                        : Qt.rgba(0, 0, 0, 0.4)
                }

                Widgets.IconToolButton {
                    id: menuButton

                    // keep it inside of the round pictures
                    readonly property real _margin: Math.max(VLCStyle.margin_xxsmall,
                                                             Math.round(Math.min(picture.radius, picture.width / 2) * 0.3))

                    anchors.top: parent.top
                    anchors.right: parent.right
                    anchors.margins: _margin

                    width: VLCStyle.bannerButton_width
                    height: VLCStyle.bannerButton_height

                    visible: root.showMenuButton

                    activeFocusOnTab: false
                    focusPolicy: Qt.NoFocus

                    text: VLCIcons.ellipsis
                    description: qsTr("Menu")

                    color: root._keepIcon ? root.Theme.fg.primary : "white"
                    backgroundColor: hovered ? Qt.alpha(color, 0.2) : "transparent"

                    onClicked: {
                        // the menu is about this item
                        if (!root.selected)
                            root.itemClicked(Qt.NoModifier, true)
                        root.contextMenuButtonClicked(picture, menuButton.mapToGlobal(VLCStyle.isRtl ? menuButton.width : 0, menuButton.height))
                    }
                }
            }
        }

        Widgets.ElidedText {
            id: titleTextRect

            label: titleLabel
            showFullText: root.visualFocus
            visible: root.title !== ""

            Layout.preferredWidth: Math.min(titleLabel.implicitWidth, root.width)
            Layout.preferredHeight: titleLabel.height
            Layout.topMargin: root.titleTopMargin
            Layout.alignment: root.textAlignHCenter ? Qt.AlignCenter : Qt.AlignLeft

            Widgets.ListLabel {
                id: titleLabel

                height: implicitHeight
                color: root.selected
                    ? root.Theme.fg.highlight
                    : root.Theme.fg.primary
            }
        }

        Widgets.MenuCaption {
            id: subtitleTxt

            visible: text !== ""
            text: root.subtitle
            elide: Text.ElideRight
            color: root.selected
                ? root.Theme.fg.highlight
                : root.Theme.fg.secondary

            Layout.preferredWidth: Math.min(root.width, implicitWidth)
            Layout.alignment: root.textAlignHCenter ? Qt.AlignCenter : Qt.AlignLeft
            Layout.topMargin: root.subtitleTopMargin

            T.ToolTip.delay: VLCStyle.delayToolTipAppear
            T.ToolTip.text: subtitleTxt.text
            T.ToolTip.visible: subtitleTxtMouseHandler.hovered

            HoverHandler {
                id: subtitleTxtMouseHandler
            }
        }

        // takes the height that is left when there is no subtitle, so that the title
        // stays close to the picture
        Item {
            Layout.fillHeight: true
        }
    }
}
