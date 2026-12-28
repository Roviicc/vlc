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
import QtQuick.Window

import VLC.MainInterface
import VLC.Style
import VLC.Playlist
import VLC.Widgets as Widgets
import VLC.Menus as Menus
import VLC.Util

T.ToolBar {
    id: root

    Accessible.name: qsTr("Local top bar")
    AccessibleCompat.id: "localTopbar"

    // For now, used for d&d functionality
    // Not strictly necessary to set
    property Item plListView

    property bool _showCSD: MainCtx.clientSideDecoration
        && !(MainCtx.intfMainWindow.visibility === Window.FullScreen)

    //whether the sidebar takes place next to this bar. When it doesn't, the bar
    //shows the button that opens it and the logo
    property bool navigationVisible: false
    property alias playqueueVisible: playlistBtn.checked

    property alias navigationButton: navigationVisibilty

    signal toggleNavigationVisibility()
    signal togglePlayqueueVisibility()

    implicitHeight: Math.max(implicitBackgroundHeight + topInset + bottomInset,
                             implicitContentHeight + topPadding + bottomPadding)

    implicitWidth: Math.max(implicitBackgroundWidth + leftInset + rightInset,
                             implicitContentWidth + leftPadding + rightPadding + (_showCSD ? csdButtons.implicitWidth : 0))

    Theme.colorSet: Theme.View

    background: Rectangle {
        color: root.Theme.bg.primary
    }

    contentItem: Item {

        implicitHeight: VLCStyle.globalToolbar_height
        implicitWidth: navigationButtons.implicitWidth
                     + playqueueButtonsTop.implicitWidth
                     + VLCStyle.margin_xsmall * 3

        Item {
            id: navigationButtons

            implicitWidth: navigationButtonsRow.implicitWidth

            anchors {
                left: parent.left
                top: parent.top
                bottom: parent.bottom
                leftMargin: VLCStyle.margin_xsmall
            }

            Navigation.parentItem: root

            Row {
                id: navigationButtonsRow

                anchors.verticalCenter: parent.verticalCenter
                spacing: VLCStyle.margin_xxsmall

                Navigation.parentItem: root
                Navigation.rightItem: menubar.visible ? menubar : playqueueButtonsTop

                Widgets.IconToolButton {
                    id: navigationVisibilty

                    focus: true

                    visible: !root.navigationVisible

                    text: VLCIcons.ic_fluent_panel_left_24_regular
                    description: qsTr("Sidebar")

                    AccessibleCompat.id: "sidebarToggleButton"

                    font.pixelSize: VLCStyle.icon_toolbar
                    height: VLCStyle.bannerButton_height
                    width: VLCStyle.bannerButton_width

                    onClicked: root.toggleNavigationVisibility()

                    Rectangle {
                        id: badgeIndicator

                        parent: navigationVisibilty
                        z: 99

                        anchors.top: parent.top
                        anchors.right: parent.right
                        anchors.topMargin: VLCStyle.margin_xxxsmall
                        anchors.rightMargin: VLCStyle.margin_xxxsmall

                        color: "transparent"

                        readonly property int badgeType: MainCtx.navigationPanel.badge

                        onBadgeTypeChanged: {
                            switch (badgeType) {
                            case SidePanelCtx.BadgePositive:
                                badgeIndicator.color = Qt.binding(() => root.Theme.fg.positive)
                                break
                            case SidePanelCtx.BadgeNegative:
                                badgeIndicator.color = Qt.binding(() => root.Theme.fg.negative)
                                break
                            case SidePanelCtx.BadgeNeutral:
                                badgeIndicator.color = Qt.binding(() => root.Theme.fg.neutral)
                                break
                            default:
                                break
                            }
                        }

                        radius: (width / 2)

                        height: width
                        width: VLCStyle.dp(8, VLCStyle.scale)

                        visible: (opacity > 0.0)

                        opacity: (MainCtx.navigationPanel.badge !== SidePanelCtx.BadgeNone) ? 1.0 : 0.0

                        Behavior on opacity {
                            OpacityAnimator {
                                duration: VLCStyle.duration_short
                            }
                        }
                    }

                    Navigation.parentItem: navigationButtons
                    Navigation.rightItem: historyBack
                }

                Widgets.IconToolButton {
                    id: historyBack

                    font.pixelSize: VLCStyle.icon_toolbar
                    // there is nothing to go back to when the application starts
                    visible: !History.previousEmpty

                    text: VLCIcons.ic_fluent_arrow_left_24_regular
                    description: qsTr("Previous")

                    AccessibleCompat.id: "historyBackButton"

                    height: VLCStyle.bannerButton_height
                    width: VLCStyle.bannerButton_width

                    onClicked: History.previous()
                    enabled: visible

                    onVisibleChanged: {
                        if (!visible && historyBack.activeFocus)
                            playlistBtn.forceActiveFocus(Qt.OtherFocusReason)
                    }

                    Navigation.parentItem: navigationButtons
                    Navigation.leftItem: navigationVisibilty
                    Navigation.rightItem: playlistBtn
                }

                Widgets.BannerCone {
                    id: logo

                    anchors.verticalCenter: parent.verticalCenter

                    sourceSize: Qt.size(VLCStyle.icon_logo, VLCStyle.icon_logo)
                    color: root.Theme.accent

                    // the logo of the sidebar is not visible
                    visible: !root.navigationVisible && !VLCStyle.isScreenReallySmall
                }
            }
        }

        Menus.Menubar {
            id: menubar

            anchors {
                left: navigationButtons.right
                leftMargin: VLCStyle.margin_xsmall
                right: playqueueButtonsTop.left
                rightMargin: VLCStyle.margin_xsmall
                verticalCenter: parent.verticalCenter
            }

            visible: MainCtx.hasToolbarMenu
            enabled: visible

            AccessibleCompat.id: "menuTopbar"

            Navigation.parentItem: root
            Navigation.leftItem: navigationButtons
            Navigation.rightItem: playqueueButtonsTop
        }

        Item {
            id: playqueueButtonsTop

            implicitWidth: playqueueButtonsTopRow.implicitWidth

            anchors {
                right: parent.right
                top: parent.top
                bottom: parent.bottom
                //put the buttons below the CSD if we have enough space
                rightMargin: VLCStyle.margin_xsmall
                    + ((root._showCSD && root.topPadding < csdButtons.height)
                        ? Math.max(csdButtons.width - root.rightPadding, 0)
                        : 0)
            }

            Navigation.parentItem: root

            Row {
                id: playqueueButtonsTopRow

                anchors.verticalCenter: parent.verticalCenter
                spacing: VLCStyle.margin_xxsmall

                Navigation.parentItem: root
                Navigation.leftItem: menubar.visible ? menubar : navigationButtons

                PlaylistPane.PlaylistToggleButton {
                    id: playlistBtn

                    plListView: root.plListView

                    Navigation.parentItem: playqueueButtonsTop
                    Navigation.rightItem: menuBtn
                    Navigation.leftItem: historyBack

                    onClicked:  root.togglePlayqueueVisibility()
                }

                Widgets.IconToolButton {
                    id: menuBtn

                    visible: !MainCtx.hasToolbarMenu
                    font.pixelSize: VLCStyle.icon_toolbar
                    text: VLCIcons.ic_fluent_more_vertical_24_regular
                    description: qsTr("Menu")
                    width: VLCStyle.bannerButton_width
                    height: VLCStyle.bannerButton_height
                    checked: contextMenu.shown

                    Navigation.parentItem: playqueueButtonsTop
                    Navigation.leftItem: playlistBtn

                    onClicked: contextMenu.popup(this.mapToGlobal(0, height))

                    Menus.QmlGlobalMenu {
                        id: contextMenu
                        ctx: MainCtx
                    }
                }
            }
        }

        Loader {
            z: -1

            anchors.fill: parent
            active: root._showCSD
            sourceComponent: Widgets.CSDTitlebarTapNDrapHandler {
            }
        }
    }

    Loader {
        id: csdButtons

        //csd button are
        parent:  root
        anchors {
            right: parent.right
            top: parent.top
        }

        height: VLCStyle.globalToolbar_height
        active: root._showCSD
        source: VLCStyle.palette.hasCSDImage
                  ? "qrc:///qt/qml/VLC/Widgets/CSDThemeButtonSet.qml"
                  : "qrc:///qt/qml/VLC/Widgets/CSDWindowButtonSet.qml"
    }
}
