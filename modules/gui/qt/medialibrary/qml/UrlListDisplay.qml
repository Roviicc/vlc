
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
import QtQml.Models

import VLC.MediaLibrary

import VLC.Util
import VLC.Widgets as Widgets
import VLC.Style


Widgets.TableViewExt {
    id: listView_id

    readonly property bool isSearchable: false

    property alias searchPattern: urlModel.searchPattern
    property alias sortOrder: urlModel.sortOrder
    property alias sortCriteria: urlModel.sortCriteria

    readonly property real _tileSize: VLCStyle.listAlbumCover_height

    property Component urlHeaderDelegate: Widgets.TableHeaderDelegate {
        id: urlHeader

        Widgets.TableHeaderLabel {
            anchors.fill: parent
            // above the text of the rows
            anchors.leftMargin: listView_id._tileSize + VLCStyle.margin_small

            text: urlHeader.colModel.text ?? ""
        }
    }

    property Component urlDelegate: Widgets.TableRowDelegate {
        id: urlRow

        readonly property bool _isCurrent: urlRow.delegate?.isCurrent ?? false

        Rectangle {
            id: urlTile

            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter

            width: listView_id._tileSize
            height: width

            radius: VLCStyle.trackListAlbumCover_radius

            color: urlRow.Theme.bg.secondary

            Widgets.IconLabel {
                anchors.centerIn: parent

                text: VLCIcons.link
                font.pixelSize: VLCStyle.icon_toolbar
                color: urlRow.Theme.fg.secondary
            }

            Widgets.CoverOverlay {
                anchors.fill: parent

                radius: parent.radius

                delegate: urlRow.delegate
                isCurrent: urlRow._isCurrent
                showPlay: urlRow.containsMouse || urlRow.currentlyFocused

                onPlayClicked: MediaLib.addAndPlay(urlRow.rowModel.id)
            }
        }

        Widgets.ListLabel {
            anchors.left: urlTile.right
            anchors.leftMargin: VLCStyle.margin_small
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter

            text: urlRow.rowModel?.url ?? ""
            color: urlRow._isCurrent ? urlRow.Theme.accent
                                     : urlRow.Theme.fg.primary
        }
    }

    visible: urlModel.count > 0
    model: urlModel

    sortModel: [{
        weight: 1,

        model: {
            criteria: "url",

            text: qsTr("Url"),

            isSortable: false,

            headerDelegate: urlHeaderDelegate,
            colDelegate: urlDelegate
        }
    }, {
        size: 1,

        model: {
            criteria: "last_played_date",

            text: qsTr("Last played date"),

            isSortable: false,

            showContextButton: true
        }
    }]

    rowHeight: VLCStyle.tableCoverRow_height

    rowContextMenu: contextMenu

    onActionForSelection: (selection) => model.addAndPlay( selection )
    onItemDoubleClicked: (index, model) => MediaLib.addAndPlay(model.id)

    onRightClick: (_,_,globalMousePos) => {
        contextMenu.popup(selectionModel.selectedIndexes, globalMousePos)
    }

    MLUrlModel {
        id: urlModel
        ml: MediaLib
    }

    MLContextMenu {
        id: contextMenu

        model: urlModel
    }

}
