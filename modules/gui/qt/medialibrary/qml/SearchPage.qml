/*****************************************************************************
 * Copyright (C) 2026 VLC authors and VideoLAN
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

import VLC.MediaLibrary

import VLC.MainInterface
import VLC.Widgets as Widgets
import VLC.Util
import VLC.Style

// First results of each kind for the search done from the sidebar
Widgets.PageExt {
    id: root

    property string pattern: ""

    readonly property var _rows: [videosRow, tracksRow, albumsRow, artistsRow, playlistsRow]

    readonly property bool _loading: _rows.some((row) => row.model.loading)

    title: qsTr("Results for \"%1\"").arg(root.pattern)

    hasGridListMode: false
    isSearchable: false
    sortModel: null

    signal seeAllButtonClicked(string name, int reason)

    function positionContentAtBeginning() {
        flickable.contentY = 0
    }

    function setCurrentItemFocus(reason) {
        const row = _rows.find((row) => row.visible)
        if (row)
            row.setCurrentItemFocus(reason)
        else
            root.forceActiveFocus(reason)
    }

    function _show(row) {
        const view = row.currentItem
        // FIXME: `ExpandGridView` does not have `currentItem`.
        const item = view?.currentItem ?? view?._getItem?.(row.currentIndex) ?? view ?? row
        Helpers.positionFlickableToContainItem(flickable, item)
    }

    contentItem: Flickable {
        id: flickable

        contentWidth: width
        contentHeight: rows.implicitHeight

        flickableDirection: Flickable.AutoFlickIfNeeded

        boundsBehavior: Flickable.StopAtBounds

        bottomMargin: VLCStyle.margin_large

        T.ScrollBar.vertical: Widgets.ScrollBarExt {}

        property Component implicitFlickableScrollHandler: DefaultFlickableScrollHandler { }

        // JS ownership:
        property FlickableScrollHandler scrollHandler: implicitFlickableScrollHandler.createObject(null, { target: flickable })

        onContentHeightChanged: returnToBounds()

        Widgets.NavigableCol {
            id: rows

            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right

            spacing: 0

            focus: true

            Navigation.parentItem: root
            Navigation.upItem: root.header

            Widgets.ViewHeader {
                visible: videosRow.visible
                text: qsTr("Videos")
                view: videosRow
                seeAllButton.visible: videosRow.model.maximumCount > videosRow.model.count

                onSeeAllButtonClicked: (reason) => root.seeAllButtonClicked("videos", reason)
            }

            VideoAll {
                id: videosRow

                anchors.left: parent.left
                anchors.right: parent.right

                height: currentItem?.contentHeight ?? implicitHeight

                visible: model.count > 0

                gridOnly: true
                emptyLabel: null

                headerPositioning: ListView.InlineHeader
                interactive: false
                reuseItems: false

                model: MLVideoModel {
                    ml: MediaLib

                    searchPattern: root.pattern

                    limit: Math.max(videosRow.currentItem?.nbItemPerRow ?? 1, 1)
                }

                contextMenu: MLContextMenu {
                    model: videosRow.model

                    showPlayAsAudioAction: true
                }

                Navigation.parentItem: rows

                onActiveFocusChanged: if (activeFocus) root._show(this)
                onCurrentIndexChanged: if (activeFocus) root._show(this)
            }

            Widgets.ViewHeader {
                topPadding: VLCStyle.margin_xlarge

                visible: tracksRow.visible
                text: qsTr("Tracks")
                view: tracksRow
                seeAllButton.visible: tracksRow.model.maximumCount > tracksRow.model.count

                onSeeAllButtonClicked: (reason) => root.seeAllButtonClicked("tracks", reason)
            }

            MusicTrackListDisplay {
                id: tracksRow

                anchors.left: parent.left
                anchors.right: parent.right

                height: contentHeight

                visible: model.count > 0

                headerPositioning: ListView.InlineHeader
                section.property: ""
                sortingFromHeader: false
                interactive: false
                fadingEdge.enableBeginningFade: false
                fadingEdge.enableEndFade: false

                searchPattern: root.pattern

                Binding {
                    target: tracksRow.model
                    property: "limit"
                    value: 5
                }

                Navigation.parentItem: rows

                onActiveFocusChanged: if (activeFocus) root._show(this)
                onCurrentIndexChanged: if (activeFocus) root._show(this)
            }

            Widgets.ViewHeader {
                topPadding: VLCStyle.margin_xlarge

                visible: albumsRow.visible
                text: qsTr("Albums")
                view: albumsRow
                seeAllButton.visible: albumsRow.model.maximumCount > albumsRow.model.count

                onSeeAllButtonClicked: (reason) => root.seeAllButtonClicked("albums", reason)
            }

            MusicAlbums {
                id: albumsRow

                anchors.left: parent.left
                anchors.right: parent.right

                height: currentItem?.contentHeight ?? implicitHeight

                visible: model.count > 0

                gridOnly: true
                emptyLabel: null

                searchPattern: root.pattern

                Binding {
                    target: albumsRow.model
                    property: "limit"
                    value: Math.max(albumsRow.currentItem?.nbItemPerRow ?? 1, 1)
                }

                Binding {
                    target: albumsRow.currentItem
                    property: "interactive"
                    value: false
                }

                Navigation.parentItem: rows

                onActiveFocusChanged: if (activeFocus) root._show(this)
                onCurrentIndexChanged: if (activeFocus) root._show(this)
            }

            Widgets.ViewHeader {
                topPadding: VLCStyle.margin_xlarge

                visible: artistsRow.visible
                text: qsTr("Artists")
                view: artistsRow
                seeAllButton.visible: artistsRow.model.maximumCount > artistsRow.model.count

                onSeeAllButtonClicked: (reason) => root.seeAllButtonClicked("artists", reason)
            }

            MusicAllArtists {
                id: artistsRow

                anchors.left: parent.left
                anchors.right: parent.right

                height: currentItem?.contentHeight ?? implicitHeight

                visible: model.count > 0

                gridOnly: true
                emptyLabel: null

                searchPattern: root.pattern

                Binding {
                    target: artistsRow.model
                    property: "limit"
                    value: Math.max(artistsRow.currentItem?.nbItemPerRow ?? 1, 1)
                }

                Binding {
                    target: artistsRow.currentItem
                    property: "interactive"
                    value: false
                }

                onArtistAlbumViewRequested: (id, reason) => {
                    History.push(["music", "artists", "albums"], { artistId: id }, reason)
                }

                Navigation.parentItem: rows

                onActiveFocusChanged: if (activeFocus) root._show(this)
                onCurrentIndexChanged: if (activeFocus) root._show(this)
            }

            Widgets.ViewHeader {
                topPadding: VLCStyle.margin_xlarge

                visible: playlistsRow.visible
                text: qsTr("Playlists")
                view: playlistsRow
                seeAllButton.visible: playlistsRow.model.maximumCount > playlistsRow.model.count

                onSeeAllButtonClicked: (reason) => root.seeAllButtonClicked("playlists", reason)
            }

            PlaylistMediaList {
                id: playlistsRow

                anchors.left: parent.left
                anchors.right: parent.right

                height: currentItem?.contentHeight ?? implicitHeight

                visible: model.count > 0

                gridOnly: true
                emptyLabel: null

                searchPattern: root.pattern

                Binding {
                    target: playlistsRow.model
                    property: "limit"
                    value: Math.max(playlistsRow.currentItem?.nbItemPerRow ?? 1, 1)
                }

                Binding {
                    target: playlistsRow.currentItem
                    property: "interactive"
                    value: false
                }

                showAll: true

                onShowList: (model, reason) => {
                    History.push(["playlists", "list"], { parentId: model.id, title: model.name }, reason)
                }

                Navigation.parentItem: rows

                onActiveFocusChanged: if (activeFocus) root._show(this)
                onCurrentIndexChanged: if (activeFocus) root._show(this)
            }
        }

        Widgets.LoadingShapes {
            parent: flickable

            anchors.fill: parent

            view: videosRow.currentItem
            loading: root._loading && !root._rows.some((row) => row.visible)
        }

        Widgets.EmptyState {
            parent: flickable

            anchors.centerIn: parent
            width: Math.min(implicitWidth, parent.width - 2 * VLCStyle.margin_normal)

            visible: !root._loading && !root._rows.some((row) => row.visible)

            iconTxt: VLCIcons.search
            text: qsTr("No results")
        }
    }
}
