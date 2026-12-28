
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
import QtQuick.Templates as T
import QtQuick.Layouts
import QtQml.Models

import VLC.MainInterface
import VLC.Style
import VLC.Player
import VLC.Widgets as Widgets
import VLC.Util
import VLC.Dialogs

Flickable {
    id: root

    //FIXME make TrackMenuController a proper type (see TrackMenu)
    required property QtObject trackMenuController

    // Space for this page, longer lists scroll
    property real maximumHeight: Number.MAX_VALUE

    readonly property int preferredWidth: VLCStyle.dp(728, VLCStyle.scale)

    // The columns are below each other when there is not enough width
    readonly property bool _stacked: width < VLCStyle.dp(480, VLCStyle.scale)

    readonly property real _maximumListHeight: _stacked ? Number.MAX_VALUE
                                                        : Math.max(maximumHeight - VLCStyle.dp(208, VLCStyle.scale),
                                                                   VLCStyle.dp(112, VLCStyle.scale))

    implicitHeight: contentHeight

    contentWidth: width
    contentHeight: grid.implicitHeight

    boundsBehavior: Flickable.StopAtBounds

    clip: contentHeight > height

    focus: true

    T.ScrollBar.vertical: Widgets.ScrollBarExt { }


    readonly property Item _focusedItem: Window.activeFocusItem

    // Keep the item with the focus visible
    on_FocusedItemChanged: {
        if (contentHeight <= height)
            return

        let ancestor = _focusedItem
        while (ancestor && ancestor !== contentItem)
            ancestor = ancestor.parent

        if (!ancestor)
            return

        const y = _focusedItem.mapToItem(contentItem, 0, 0).y

        if (y < contentY)
            contentY = y
        else if (y + _focusedItem.height > contentY + height)
            contentY = y + _focusedItem.height - height
    }

    Theme.colorSet: Theme.Window

    GridLayout {
        id: grid

        width: root.width

        columns: root._stacked ? 1 : 3

        columnSpacing: VLCStyle.margin_normal
        rowSpacing: VLCStyle.margin_normal

        TrackColumn {
            id: subtitleColumn

            focus: true

            title: qsTr("Subtitle")
            tracksModel: Player.subtitleTracks
            emptyText: qsTr("No subtitle track in this file")

            Navigation.parentItem: root
            Navigation.rightItem: root._stacked ? null : audioColumn
            Navigation.downItem: root._stacked ? audioColumn : null

            TrackAction {
                iconTxt: VLCIcons.ic_fluent_folder_open_24_regular
                text: qsTr("Open file")
                onClicked: DialogsProvider.loadSubtitlesFile()
            }

            TrackAction {
                iconTxt: VLCIcons.ic_fluent_timer_24_regular
                text: qsTr("Synchronize")
                onClicked: root.trackMenuController.requestSubtitlePage()
            }

            TrackAction {
                iconTxt: VLCIcons.search
                text: qsTr("Search online")
                onClicked: Player.openVLsub()
            }

            TrackAction {
                id: multiSelect

                iconTxt: VLCIcons.ic_fluent_multiselect_ltr_24_regular
                text: qsTr("Select multiple")

                checkable: true

                Binding on checked { value: Player.subtitleTracks.multiSelect }

                onToggled: Player.subtitleTracks.multiSelect = checked
            }
        }

        TrackColumn {
            id: audioColumn

            title: qsTr("Audio")
            tracksModel: Player.audioTracks

            Navigation.parentItem: root
            Navigation.leftItem: root._stacked ? null : subtitleColumn
            Navigation.rightItem: root._stacked ? null : videoColumn
            Navigation.upItem: root._stacked ? subtitleColumn : null
            Navigation.downItem: root._stacked ? videoColumn : null

            TrackAction {
                iconTxt: VLCIcons.ic_fluent_folder_open_24_regular
                text: qsTr("Open file")
                onClicked: DialogsProvider.loadAudioFile()
            }

            TrackAction {
                iconTxt: VLCIcons.ic_fluent_timer_24_regular
                text: qsTr("Synchronize")
                onClicked: root.trackMenuController.requestAudioPage()
            }
        }

        TrackColumn {
            id: videoColumn

            title: qsTr("Video Tracks")
            tracksModel: Player.videoTracks

            Navigation.parentItem: root
            Navigation.leftItem: root._stacked ? null : audioColumn
            Navigation.upItem: root._stacked ? audioColumn : null

            TrackAction {
                iconTxt: VLCIcons.ic_fluent_folder_open_24_regular
                text: qsTr("Open file")
                onClicked: DialogsProvider.loadVideoFile()
            }
        }
    }

    component TrackAction: Widgets.CheckedDelegate {
        width: parent?.width ?? implicitWidth

        checkable: false

        Accessible.role: Accessible.MenuItem

        Keys.priority: Keys.AfterItem
        Keys.onPressed: (event) => Navigation.defaultKeyAction(event)
    }

    component TrackColumn: FocusScope {
        id: column

        required property string title
        required property var tracksModel

        // displayed when there is no track
        property string emptyText: ""

        default property alias actions: actionsColumn.contentData

        implicitWidth: columnLayout.implicitWidth
        implicitHeight: columnLayout.implicitHeight

        Layout.fillWidth: true
        // same width for all the columns
        Layout.preferredWidth: 1
        Layout.alignment: Qt.AlignTop

        Accessible.role: Accessible.Pane
        Accessible.name: column.title

        ColumnLayout {
            id: columnLayout

            anchors.left: parent.left
            anchors.right: parent.right

            spacing: 0

            Widgets.CaptionLabel {
                Layout.fillWidth: true
                Layout.preferredHeight: VLCStyle.dp(32, VLCStyle.scale)
                Layout.leftMargin: VLCStyle.margin_xsmall

                verticalAlignment: Text.AlignVCenter

                text: column.title

                font.weight: Font.Medium

                color: root.Theme.fg.secondary
            }

            Widgets.ListViewExt {
                id: tracksList

                Layout.fillWidth: true
                Layout.preferredHeight: Math.min(contentHeight, root._maximumListHeight)

                visible: count > 0

                focus: count > 0

                model: column.tracksModel

                spacing: VLCStyle.margin_xxsmall

                interactive: contentHeight > height
                clip: !fadingEdge.implicitClipping && interactive

                fadingEdge.backgroundColor: root.Theme.bg.secondary

                Accessible.role: Accessible.List
                Accessible.name: qsTr("Track list")

                Navigation.parentItem: column
                Navigation.downItem: actionsColumn

                Keys.priority: Keys.AfterItem
                Keys.onPressed: (event) => Navigation.defaultKeyAction(event)

                delegate: Widgets.CheckedDelegate {
                    readonly property bool isModelChecked: model.checked

                    focus: true
                    text: model.display
                    width: tracksList.width

                    onIsModelCheckedChanged: {
                        if (model.checked !== checked)
                            checked = model.checked
                    }

                    onCheckedChanged: {
                        if (model.checked !== checked)
                            model.checked = checked
                    }

                    onClicked: {
                        tracksList.currentIndex = index
                        tracksList.setCurrentItemFocus(Qt.MouseFocusReason)
                    }

                    Navigation.parentItem: tracksList
                }
            }

            Widgets.MenuLabel {
                id: emptyLabel

                Layout.fillWidth: true
                Layout.minimumHeight: VLCStyle.dp(32, VLCStyle.scale)
                Layout.leftMargin: VLCStyle.margin_xsmall
                Layout.rightMargin: VLCStyle.margin_xsmall

                visible: !tracksList.visible && text.length > 0

                verticalAlignment: Text.AlignVCenter
                wrapMode: Text.Wrap

                text: column.emptyText

                font.weight: Font.Normal

                color: root.Theme.fg.secondary
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.topMargin: VLCStyle.margin_xsmall
                Layout.bottomMargin: VLCStyle.margin_xsmall

                implicitHeight: VLCStyle.border

                visible: tracksList.visible || emptyLabel.visible

                color: root.Theme.border
            }

            Widgets.NavigableCol {
                id: actionsColumn

                Layout.fillWidth: true

                focus: !tracksList.focus

                spacing: VLCStyle.margin_xxsmall

                Navigation.parentItem: column
                Navigation.upItem: tracksList.visible ? tracksList : null
            }
        }
    }
}
