/*****************************************************************************
 * Copyright (C) 2021 VLC authors and VideoLAN
 *
 * Authors: Benjamin Arnaud <bunjee@omega.gg>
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
import QtQml.Models

import VLC.MainInterface
import VLC.MediaLibrary

import VLC.Widgets as Widgets
import VLC.Util
import VLC.Style
import VLC.Dialogs
import VLC.Menus

Widgets.PageExt {
    id: root

    property bool isMusic: true

    // NOTE: This is used to determine which media(s) shall be displayed.
    property alias parentId: model.parentId
    property alias searchPattern: model.searchPattern
    property alias sortOrder: model.sortOrder
    property alias sortCriteria: model.sortCriteria

    property int initialIndex: 0
    readonly property int currentIndex: view.currentIndex
    property alias model: model
    property alias dragItem: dragItem

    property string _placeHolder: root.isMusic ? VLCStyle.noArtAlbumCover : VLCStyle.noArtVideoCover

    // the data of the playlist, as given by MLPlaylistListModel
    property var _playlist: null

    breadcrumb: [{ text: qsTr("Playlists") }, { text: title }]

    subtitle: {
        const count = model.count
        if (model.loading && count === 0)
            return "" // not known yet

        const tracks = qsTr("%1 Track", "%1 Tracks", count).arg(count)
        // the duration is the one of all the tracks, not when some are filtered or just removed
        return (count > 0 && _playlist?.count === count) ? (tracks + ", " + _playlist.duration.formatHMS()) : tracks
    }

    onBreadcrumbSelected: (_, reason) => _showPlaylists(reason)

    headerAction: Component {
        Widgets.NavigableRow {
            spacing: VLCStyle.margin_xsmall

            Widgets.IconToolButton {
                width: VLCStyle.bannerButton_width
                height: VLCStyle.bannerButton_height

                text: VLCIcons.ellipsis
                description: qsTr("Menu")

                font.pixelSize: VLCStyle.icon_toolbar

                onClicked: {
                    const position = mapToGlobal(VLCStyle.isRtl ? width : 0, height + VLCStyle.margin_xxsmall)

                    playlistListModel.getIndexFromId(root.parentId).then((row) => {
                        playlistMenu.popup([playlistListModel.index(row, 0)], position)
                    })
                }
            }

            Widgets.ButtonExt {
                enabled: root.model.count > 0

                iconTxt: VLCIcons.enqueue
                text: qsTr("Enqueue")

                showText: !VLCStyle.isScreenSmall

                onClicked: MediaLib.addToPlaylist(root.parentId)
            }

            Widgets.ActionButtonPrimary {
                enabled: root.model.count > 0

                iconTxt: VLCIcons.play_filled
                text: qsTr("Play")

                showText: !VLCStyle.isScreenSmall

                onClicked: MediaLib.addAndPlay(root.parentId)
            }
        }
    }

    hasGridListMode: false
    isSearchable: true

    // Events

    onModelChanged: resetFocus()

    onParentIdChanged: Qt.callLater(_updatePlaylist)

    onInitialIndexChanged: resetFocus()


    function setCurrentItemFocus(reason) { view.setCurrentItemFocus(reason); }

    function resetFocus() {
        const count = model.count

        if (count === 0 || initialIndex === -1) return

        var index

        if (initialIndex < count)
            index = initialIndex
        else
            index = 0

        view.selectionModel.select(model.index(index, 0), ItemSelectionModel.ClearAndSelect);

        view.positionViewAtIndex(index, ItemView.Contain)

        view.setCurrentItem(index)
    }

    function _showPlaylists(reason) {
        History.push(["playlists"], reason)
    }

    function _updatePlaylist() {
        playlistListModel.getDataById(root.parentId).then((playlist) => {
            root._playlist = playlist
            root.title = playlist.name
        }).catch(() => {})
    }

    function _deletePlaylist() {
        playlistListModel.deletePlaylists([root.parentId])
        _showPlaylists(Qt.OtherFocusReason)
    }

    function onDelete()
    {
        const indexes = view.selectionModel.selectedIndexes;

        if (indexes.length === 0)
            return;

        model.remove(indexes);
    }


    // only used for the details and for the menu of the playlist
    MLPlaylistListModel {
        id: playlistListModel

        ml: MediaLib

        onDataChanged: Qt.callLater(root._updatePlaylist)
        onModelReset: Qt.callLater(root._updatePlaylist)
    }

    PlaylistListContextMenu {
        id: playlistMenu

        model: playlistListModel
        ctx: MainCtx

        onRequestDeleteSelectedPlaylists: root._deletePlaylist()
    }

    contentItem: FocusScope {

        MLPlaylistModel {
            id: model

            ml: MediaLib

            onCountChanged: {
                // NOTE: We need to cancel the Drag item manually when resetting. Should this be called
                //       from 'onModelReset' only ?
                dragItem.Drag.cancel();

                Qt.callLater(root._updatePlaylist)

                if (count === 0 || view.selectionModel.hasSelection)
                    return;

                resetFocus();
            }

            function onBusynessChanged() {
                if (transactionPending || loading)
                    MainCtx.setCursor(root, Qt.BusyCursor)
                else
                    MainCtx.unsetCursor(root)

                if (transactionPending) {
                    visibilityTimer.start()
                } else {
                    visibilityTimer.stop()
                    progressIndicator.visible = false
                }
            }
        }

        Component.onCompleted: {
            model.transactionPendingChanged.connect(model.onBusynessChanged)
            model.loadingChanged.connect(model.onBusynessChanged)
            model.onBusynessChanged()
        }

        Widgets.ProgressIndicator {
            id: progressIndicator
            anchors.bottom: parent.bottom
            anchors.right: parent.right
            anchors.margins: VLCStyle.margin_small

            visible: false

            z: 99

            text: qsTr("Processing...")

            Timer {
                id: visibilityTimer

                interval: VLCStyle.duration_humanMoment

                onTriggered: progressIndicator.visible = true
            }
        }

        MLDragItem {
            id: dragItem

            view: view

            indexes: indexesFlat ? view.selectionModel.selectedIndexesFlat
                                 : view.selectionModel.selectedIndexes
            indexesFlat: !!view.selectionModel.selectedIndexesFlat

            coverRole: "thumbnail"

            defaultCover: root._placeHolder
        }


        PlaylistMediaContextMenu {
            id: contextMenu

            model: root.model
            ctx: MainCtx

           function tableView_popup(index, selectedIndexes, globalPos) {
               popup(selectedIndexes, globalPos)
           }
        }

        PlaylistMedia
        {
            id: view

            // Settings

            anchors.fill: parent

            focus: (model.count !== 0)

            model: root.model

            dragItem: root.dragItem

            rowContextMenu: contextMenu

            isMusic: root.isMusic

            displayMarginBeginning: root.displayMarginBeginning
            displayMarginEnd: root.displayMarginEnd
            fadingEdge.enableBeginningFade: root.enableBeginningFade
            fadingEdge.enableEndFade: root.enableEndFade

            Navigation.parentItem: root

            Navigation.upItem: root.header

            Navigation.cancelAction: function () {
                if (view.currentIndex <= 0) {
                    root.Navigation.defaultNavigationCancel()
                } else {
                    positionViewAtIndex(0, ItemView.Contain)

                    setCurrentItem(0)
                }
            }

            // Events

            onRightClick: (_,_,globalMousePos) => {
                contextMenu.popup(selectionModel.selectedRows(), globalMousePos)
            }

            // Keys

            Keys.onDeletePressed: onDelete()
        }

        Widgets.LoadingShapes {
            anchors.fill: parent
            z: 1

            view: view
            loading: model.loading && model.count === 0
        }

        Widgets.EmptyPage {
            listModel: model
            emptyIcon: VLCIcons.playlist

            anchors.centerIn: parent

            visible: !model.loading && (model.count <= 0)

            focus: visible

            canAddFolder: false

            emptyText: qsTr("No media found") + "\n" + qsTr("Drag media here to add it.")

            Navigation.parentItem: root
        }
    }
}
