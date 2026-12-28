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

import VLC.MediaLibrary

import VLC.MainInterface
import VLC.Widgets as Widgets
import VLC.Util

// Results of the search done from the sidebar, `MainCtx.search` holds what is searched
Widgets.PageLoader {
    id: root

    // initial property given by the history
    property string pattern: ""

    property int displayMarginBeginning: 0
    property int displayMarginEnd: 0

    property bool enableBeginningFade: true
    property bool enableEndFade: true

    pageModel: [{
        name: "all",
        default: true,
        component: allComponent
    }, {
        name: "videos",
        component: videosComponent
    }, {
        name: "tracks",
        component: tracksComponent
    }, {
        name: "albums",
        component: albumsComponent
    }, {
        name: "artists",
        component: artistsComponent
    }, {
        name: "playlists",
        component: playlistsComponent
    }]

    Accessible.role: Accessible.Client
    Accessible.name: qsTr("Search")
    AccessibleCompat.id: "searchDisplay"

    Component {
        id: allComponent

        SearchPage {
            focus: true

            Binding on pattern {
                value: MainCtx.search.pattern
            }

            onSeeAllButtonClicked: (name, reason) => {
                History.push([...root.pagePrefix, name], { pattern: MainCtx.search.pattern }, reason)
            }
        }
    }

    Component {
        id: videosComponent

        Widgets.PageExt {
            id: videosPage

            property string pattern: ""

            title: qsTr("Videos")

            isSearchable: false

            contentItem: VideoAll {
                id: videosView

                focus: true

                model: MLVideoModel {
                    ml: MediaLib

                    searchPattern: MainCtx.search.pattern
                    sortCriteria: videosPage.sort.criteria
                    sortOrder: videosPage.sort.order
                }

                sectionProperty: model.sortCriteria === "title" ? "title_first_symbol" : ""

                contextMenu: MLContextMenu {
                    model: videosView.model

                    showPlayAsAudioAction: true
                }

                displayMarginBeginning: root.displayMarginBeginning
                displayMarginEnd: root.displayMarginEnd

                enableBeginningFade: root.enableBeginningFade
                enableEndFade: root.enableEndFade
            }
        }
    }

    Component {
        id: albumsComponent

        Widgets.PageExt {
            id: albumsPage

            property string pattern: ""

            title: qsTr("Albums")

            isSearchable: false

            contentItem: MusicAlbums {
                id: albumsView

                focus: true

                searchPattern: MainCtx.search.pattern
                sortCriteria: albumsPage.sort.criteria
                sortOrder: albumsPage.sort.order

                displayMarginBeginning: root.displayMarginBeginning
                displayMarginEnd: root.displayMarginEnd

                enableBeginningFade: root.enableBeginningFade
                enableEndFade: root.enableEndFade
            }
        }
    }

    Component {
        id: artistsComponent

        Widgets.PageExt {
            id: artistsPage

            property string pattern: ""

            title: qsTr("Artists")

            isSearchable: false

            contentItem: MusicAllArtists {
                id: artistsView

                focus: true

                searchPattern: MainCtx.search.pattern
                sortCriteria: artistsPage.sort.criteria
                sortOrder: artistsPage.sort.order

                onArtistAlbumViewRequested: (id, reason) => {
                    History.push(["music", "artists", "albums"], { artistId: id }, reason)
                }

                displayMarginBeginning: root.displayMarginBeginning
                displayMarginEnd: root.displayMarginEnd

                enableBeginningFade: root.enableBeginningFade
                enableEndFade: root.enableEndFade
            }
        }
    }

    Component {
        id: playlistsComponent

        Widgets.PageExt {
            id: playlistsPage

            property string pattern: ""

            title: qsTr("Playlists")

            isSearchable: false

            contentItem: PlaylistMediaList {
                id: playlistsView

                focus: true

                showAll: true

                searchPattern: MainCtx.search.pattern
                sortCriteria: playlistsPage.sort.criteria
                sortOrder: playlistsPage.sort.order

                onShowList: (model, reason) => {
                    History.push(["playlists", "list"], { parentId: model.id, title: model.name }, reason)
                }

                displayMarginBeginning: root.displayMarginBeginning
                displayMarginEnd: root.displayMarginEnd

                enableBeginningFade: root.enableBeginningFade
                enableEndFade: root.enableEndFade
            }
        }
    }

    Component {
        id: tracksComponent

        Widgets.PageExt {
            id: tracksPage

            property string pattern: ""

            title: qsTr("Tracks")

            hasGridListMode: false
            isSearchable: false

            contentItem: MusicTrackListDisplay {
                focus: true

                searchPattern: MainCtx.search.pattern

                displayMarginBeginning: root.displayMarginBeginning
                displayMarginEnd: root.displayMarginEnd

                fadingEdge.enableBeginningFade: root.enableBeginningFade
                fadingEdge.enableEndFade: root.enableEndFade
            }
        }
    }
}
