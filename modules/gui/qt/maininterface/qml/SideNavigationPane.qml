/*****************************************************************************
 * Copyright (C) 2024 VLC authors and VideoLAN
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
import QtQuick.Window
import QtQml.Models

import VLC.Style
import VLC.Widgets as Widgets

import VLC.MainInterface
import VLC.Dialogs
import VLC.Util

T.Pane {
    id: root

    signal itemClicked(uri : var)

    signal hideRequested()

    // the user wants to see the results of the search
    signal resultsRequested(int reason)

    //whether the pane is displayed above the page
    property bool overlay: false

    property alias model: navigationModel

    property alias view: listView

    property alias search: searchField

    property alias hideButton: hideButton

    readonly property int minimumWidth: VLCStyle.navigationPaneWidth

    readonly property bool _showCSD: MainCtx.clientSideDecoration
                                     && !(MainCtx.intfMainWindow.visibility === Window.FullScreen)

    implicitWidth: Math.max(implicitBackgroundWidth + leftInset + rightInset,
                            implicitContentWidth + leftPadding + rightPadding)
    implicitHeight: Math.max(implicitBackgroundHeight + topInset + bottomInset,
                             implicitContentHeight + topPadding + bottomPadding)

    padding: VLCStyle.margin_xsmall

    Theme.colorSet: Theme.Window

    property alias loaderUpdateButton: loaderUpdateButton

    Accessible.name: qsTr("Sidebar")

    NavigationModel {
        id: navigationModel
        hasMedialib: MainCtx.mediaLibraryAvailable
    }

    function _updateCurrentIndex() {
        for (let i = 0; i < listView.count; ++i) {
            const uri = navigationModel.data(navigationModel.index(i, 0), NavigationModel.URI)

            if (uri && History.match(History.viewPath, uri)) {
                listView.currentIndex = i
                return
            }
        }
    }

    Connections {
        target: History

        // NOTE: handles cases where the path changes not by clicking in the sidebar
        function onViewPathChanged() {
            root._updateCurrentIndex()
        }
    }

    background: Rectangle {
        color: root.Theme.bg.primary

        radius: VLCStyle.panel_radius

        border.width: VLCStyle.border
        border.color: root.Theme.border

        Widgets.RoundedRectangleShadow {
            visible: root.overlay
            color: Qt.rgba(0, 0, 0, 0.24)
            blurRadius: VLCStyle.dp(24, VLCStyle.scale)
            yOffset: VLCStyle.dp(8, VLCStyle.scale)
        }

        // Don't let the page below react to the mouse
        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: undefined
            onWheel: (wheel) => { wheel.accepted = true }
        }
    }

    contentItem:  Item {
        id: contentItemId

        //don't use Layout as top item as items put as children of the Control
        //would be parented (and layouted) to the Layout
        ColumnLayout {
            anchors.fill: parent
            spacing: VLCStyle.margin_xsmall

            Item {
                id: nameRow

                Layout.fillWidth: true
                Layout.preferredHeight: VLCStyle.dp(44, VLCStyle.scale)

                Loader {
                    anchors.fill: parent

                    active: root._showCSD
                    sourceComponent: Widgets.CSDTitlebarTapNDrapHandler {}
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: VLCStyle.margin_xxsmall

                    spacing: VLCStyle.margin_xsmall

                    Widgets.BannerCone {
                        sourceSize: Qt.size(VLCStyle.icon_logo, VLCStyle.icon_logo)
                        color: root.Theme.accent
                    }

                    Widgets.LabelExt {
                        Layout.fillWidth: true

                        text: "VLC"

                        color: root.Theme.fg.primary

                        font.pixelSize: VLCStyle.fontSize_xlarge
                        font.weight: Font.Bold
                    }

                    Widgets.IconToolButton {
                        id: hideButton

                        Layout.preferredWidth: VLCStyle.bannerButton_width
                        Layout.preferredHeight: VLCStyle.bannerButton_height

                        text: VLCIcons.ic_fluent_panel_left_24_regular
                        description: qsTr("Sidebar")

                        AccessibleCompat.id: "sidebarHideButton"

                        Navigation.parentItem: root
                        Navigation.downItem: searchField.visible ? searchField : listView

                        onClicked: root.hideRequested()
                    }
                }
            }

            SideSearchField {
                id: searchField

                Layout.fillWidth: true
                Layout.bottomMargin: VLCStyle.margin_xsmall

                // there is nothing to search in without the media library
                visible: MainCtx.mediaLibraryAvailable

                Navigation.parentItem: root
                Navigation.upItem: hideButton
                Navigation.downItem: listView

                onResultsRequested: (reason) => root.resultsRequested(reason)
            }

            Widgets.ListViewExt {
                id: listView

                Layout.fillWidth: true
                Layout.fillHeight: true

                clip: !fadingEdge.implicitClipping && (height < contentHeight)
                focus: true

                spacing: VLCStyle.margin_xxsmall

                model: navigationModel

                Binding {
                    target: listView.T.ScrollBar.vertical
                    property: "policy"
                    when: listView.T.ScrollBar.vertical?.size > (1.0 - Number.EPSILON)
                    value: T.ScrollBar.AlwaysOff
                }

                Theme.colorSet: Theme.Window

                fadingEdge.backgroundColor: root.Theme.bg.primary

                Navigation.parentItem: root
                Navigation.upItem: searchField.visible ? searchField : hideButton
                Navigation.downItem: loaderUpdateButton

                onCountChanged: root._updateCurrentIndex()

                // enter or space on the current item
                onActionAtIndex: (index) => {
                    const uri = itemAtIndex(index)?.uri
                    if (uri)
                        root.itemClicked(uri)
                }

                section.property: "section"
                section.delegate: Widgets.LabelExt {
                    required property string section

                    width: ListView.view.width

                    // the main pages are not in a group
                    visible: section.length > 0
                    height: visible ? (topPadding + VLCStyle.dp(28, VLCStyle.scale) + bottomPadding) : 0

                    topPadding: VLCStyle.margin_small
                    bottomPadding: VLCStyle.margin_xxsmall
                    leftPadding: VLCStyle.margin_xsmall

                    text: section
                    elide: Text.ElideRight
                    verticalAlignment: Text.AlignVCenter

                    color: root.Theme.fg.secondary

                    font.pixelSize: VLCStyle.fontSize_small
                    font.weight: Font.DemiBold

                    Accessible.role: Accessible.Heading
                }

                delegate: SideNavigationDelegate {
                    id: delegate

                    required property string title
                    required property var uri
                    required property string icon_alias
                    required property string icon_selected
                    required property int index

                    width: ListView.view.width

                    iconTxt: icon_alias
                    iconCheckedTxt: icon_selected
                    text: title

                    checked: !!uri && History.match(History.viewPath, uri)

                    AccessibleCompat.id: {
                        switch (uri?.join("/")) {
                        case "home": return "homeNavBar"
                        case "video": return "videoNavBar"
                        case "playlists": return "playlistsNavBar"
                        case "network": return "browseNavBar"
                        case "music/artists": return "artistsNavBar"
                        case "music/albums": return "albumsNavBar"
                        case "music/tracks": return "tracksNavBar"
                        case "music/genres": return "genresNavBar"
                        case "discover/services": return "servicesNavBar"
                        case "discover/url": return "urlNavBar"
                        default: return ""
                        }
                    }

                    onClicked: {
                        listView.currentIndex = index
                        listView.forceActiveFocus(focusReason)
                        root.itemClicked(uri)
                    }
                }
            }

            Loader {
                id: loaderProgress

                Layout.fillWidth: true

                active: (MainCtx.mediaLibraryAvailable && MainCtx.mediaLibrary.idle === false)
                visible: active

                source: "qrc:///qt/qml/VLC/MediaLibrary/ScanProgressBar.qml"

                onLoaded: {
                    if (item.background)
                        item.background.visible = false

                    item.horizontalPadding = Qt.binding(() => VLCStyle.margin_xsmall)
                }
            }

            Loader {
                id: loaderUpdateButton

                // WARNING: Object name is used from C++ side to acknowledge the modern update pane is loaded,
                //          if C++ side does not get this acknowledgement, the old update dialog is shown as
                //          fallback.
                objectName: "updateButtonLoader"

                visible: active

                Layout.fillWidth: true

                readonly property bool updateModelIsAvailable: (typeof UpdateModel !== 'undefined')

                opacity: 0.0

                Behavior on opacity {
                    OpacityAnimator {
                        duration: VLCStyle.duration_short
                    }
                }

                active: updateModelIsAvailable && (shouldShow || opacity > 0.0)

                Binding {
                    target: MainCtx.navigationPanel
                    property: "badge"
                    when: loaderUpdateButton.shouldShow &&
                          !loaderUpdateButton.visible &&
                          !loaderUpdateButton.suppressed
                    value: {
                       if (!loaderUpdateButton.updateModelIsAvailable)
                           return SidePanelCtx.BadgeNone

                        switch (UpdateModel.updateStatus) {
                        case UpdateModel.NeedUpdate:
                            return SidePanelCtx.BadgePositive
                        case UpdateModel.CheckFailed:
                            return SidePanelCtx.BadgeNegative
                        default:
                            return SidePanelCtx.BadgeNeutral
                        }
                    }
                }

                readonly property bool shouldShow: {
                    if (!updateModelIsAvailable)
                        return false

                    if (DialogsProvider.updateDialogVisible)
                        return false
                        
                    if (UpdateModel.explicitCheck) {
                        return false // This button is only meant for non-explicit update checks (unlike update pane).
                    } else {
                        if (UpdateModel.updateStatus === UpdateModel.updateStatusOnAcknowledgment)
                            return false // already dismissed with the same status

                        switch (UpdateModel.updateStatus) {
                            case UpdateModel.NeedUpdate:
                            case UpdateModel.CheckFailed:
                                return true
                            default:
                                return false
                        }
                    }
                }

                onShouldShowChanged: {
                    if (shouldShow) {
                        opacity = 1.0
                        suppressed = false
                    }
                }

                property bool suppressed: false

                function dismiss(suppress /* : bool */ = false) {
                    // This could be also be an assertion:
                    if (updateModelIsAvailable) {
                        if (!suppress)
                            UpdateModel.updateStatusOnAcknowledgment = UpdateModel.updateStatus
                    }

                    if (suppress)
                        suppressed = true

                    opacity = 0.0
                }

                Navigation.parentItem: root
                Navigation.upItem: listView
                Navigation.downItem: preferenceButton

                sourceComponent: Widgets.ButtonExt {
                    id: updateButton

                    focus: true

                    radius: VLCStyle.button_radius

                    verticalPadding: VLCStyle.margin_xxsmall

                    horizontalPadding: VLCStyle.margin_xsmall

                    spacing: VLCStyle.margin_xsmall

                    iconSize: VLCStyle.icon_banner

                    font.pixelSize: VLCStyle.fontSize_large

                    text: {
                        switch (UpdateModel.updateStatus) {
                        case UpdateModel.NeedUpdate:
                            return qsTr("Update found!")
                        case UpdateModel.CheckFailed:
                            return qsTr("Update error!")
                        default:
                            return qsTr("N/A")
                        }
                    }

                    Navigation.parentItem: loaderUpdateButton

                    Keys.onCancelPressed: {
                        loaderUpdateButton.dismiss()
                    }

                    Keys.onEscapePressed: {
                        loaderUpdateButton.dismiss()
                    }

                    onClicked: {
                        loaderUpdateButton.dismiss(true)
                    }

                    background: Widgets.AnimatedBackground {
                        enabled: updateButton.Theme.initialized

                        color: {
                            switch (UpdateModel.updateStatus) {
                            case UpdateModel.NeedUpdate:
                                return updateButton.Theme.bg.positive
                            case UpdateModel.CheckFailed:
                                return updateButton.Theme.bg.negative
                            default:
                                return updateButton.Theme.bg.neutral
                            }
                        }

                        border.color: updateButton.visualFocus ? updateButton.colorFocus
                                                               : (updateButton.Theme.border.a > 0.0 ? updateButton.Theme.border
                                                                                                           : color)

                        radius: updateButton.radius

                        opacity: 0.8
                    }

                    contentItem: RowLayout {
                        spacing: updateButton.spacing

                        property alias label: contentText

                        Widgets.IconLabel {
                            Layout.fillHeight: true

                            font.pixelSize: updateButton.iconSize

                            text: VLCIcons.ic_fluent_arrow_sync_24_regular

                            color: updateButton.Theme.fg.primary
                        }

                        Widgets.LabelExt {
                            id: contentText

                            Layout.fillWidth: true
                            Layout.fillHeight: true

                            font: updateButton.font

                            visible: updateButton.showText

                            elide: Text.ElideRight

                            verticalAlignment: Text.AlignVCenter

                            text: updateButton.text

                            color: updateButton.Theme.fg.primary

                            Accessible.ignored: true
                        }

                        Widgets.IconToolButton {
                            id: closeButton

                            Layout.fillHeight: true
                            Layout.maximumHeight: width

                            implicitHeight: contentText.implicitHeight

                            description: qsTr("Dismiss the update button")
                            text: VLCIcons.close

                            visible: contentText.visible

                            // We handle escape key press in `updateButton`:
                            activeFocusOnTab: false

                            onClicked: {
                                loaderUpdateButton.dismiss()
                            }

                            // This blocks propagating hover to the root button (updateButton):
                            HoverHandler {
                                id: hoverHandler

                                Component.onCompleted: {
                                    // TODO: Directly set with Qt 6.3
                                    if (hoverHandler.blocking !== undefined)
                                        hoverHandler.blocking = true
                                }
                            }
                        }
                    }
                }
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.leftMargin: VLCStyle.margin_xsmall
                Layout.rightMargin: VLCStyle.margin_xsmall

                implicitHeight: VLCStyle.border

                color: root.Theme.border
            }

            SideNavigationDelegate {
                id: preferenceButton

                AccessibleCompat.id: "preferencesButton"

                Layout.fillWidth: true

                iconTxt: VLCIcons.ic_fluent_settings_24_regular
                text: qsTr("Preferences")

                checked: DialogsProvider.prefsDialogVisible

                onClicked: DialogsProvider.prefsDialog()

                //SideNavigationDelegate is an ItemDelegate and has NoFocus by default
                focusPolicy: Qt.StrongFocus

                Navigation.parentItem: root
                Navigation.upItem: loaderUpdateButton

                Keys.priority: Keys.AfterItem
                Keys.onPressed: (e) => Navigation.defaultKeyAction(e)
                Keys.onReleased: (e) => Navigation.defaultKeyReleaseAction(e)
            }
        }
    }
}
