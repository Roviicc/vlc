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
import QtQuick.Layouts


import VLC.Util
import VLC.Widgets as Widgets
import VLC.MainInterface
import VLC.Style
import VLC.Network

Widgets.PageExt {

    id: root

    title: model.name

    property alias model: loader.model
    property var headerPath: model.path ?? []

    // first item of the breadcrumb
    property string homeText: ""

    property var contextMenu

    readonly property var currentIndex: loader.currentItem?.currentIndex ?? -1

    signal browse(var tree, int reason)
    signal homeButtonClicked(int reason)

    isSearchable: loader.isSearchable

    breadcrumb: [{ text: homeText }].concat(headerPath.map(node => ({ text: node.display, tree: node.tree })))

    onBreadcrumbSelected: (index, reason) => {
        if (index === 0)
            root.homeButtonClicked(reason)
        else
            root.browse(breadcrumb[index].tree, reason)
    }

    headerAction: (root.model.canBeIndexed ?? false) ? indexComponent : null

    function setCurrentItemFocus(reason) {
        loader.setCurrentItemFocus(reason)
    }

    Component {
        id: indexComponent

        Widgets.ButtonExt {
            AccessibleCompat.id: "browseIndexButton"

            Theme.colorSet: root.model.indexed ? Theme.ButtonStandard : Theme.ButtonAccent

            iconTxt: root.model.indexed ? VLCIcons.medialibrary_remove : VLCIcons.medialibrary_add

            text: root.model.indexed ? qsTr("Remove from Media Library")
                                     : qsTr("Add to Media Library")

            showText: !VLCStyle.isScreenSmall

            onClicked: root.model.indexed = !root.model.indexed
        }
    }

    contentItem: MainViewLoader {
        id: loader

        isSearchable: true

        sortModel: [
            { text: qsTr("Alphabetic"), criteria: "name"},
            { text: qsTr("Url"), criteria: "mrl" },
            { text: qsTr("File size"), criteria: "fileSizeRaw64" },
            { text: qsTr("File modified"), criteria: "fileModified" }
        ]

        grid: gridComponent
        list: tableComponent

        emptyLabel: emptyLabelComponent
        slowLabel: slowLabelComponent

        Navigation.cancelAction: function() {
            History.previous(Qt.BacktabFocusReason)
        }

        function playSelected() {
            model.addAndPlay(loader.selectionModel.selectedIndexes)
        }

        function playAt(index) {
            model.addAndPlay(index)
        }

        function _actionAtIndex(index) {
            if ( loader.selectionModel.selectedIndexes.length > 1 ) {
                playSelected()
            } else {
                const data = model.getDataAt(index)
                if (data.type === NetworkMediaModel.TYPE_DIRECTORY
                        || data.type === NetworkMediaModel.TYPE_NODE
                        || data.type === NetworkMediaModel.TYPE_PLAYLIST)  {
                    browse(data.tree, Qt.TabFocusReason)
                } else {
                    playAt(index)
                }
            }
        }

        Widgets.DragItem {
            id: networkDragItem

            indexes: loader.selectionModel.selectedIndexes

            defaultText:  qsTr("Unknown Share")

            coverProvider: function(index, data) {
                const fallbackImage = SVGColorImage.colorize(data.artworkFallback)
                    .background(Theme.bg.secondary)
                    .color1(Theme.fg.primary)
                    .accent(Theme.accent)
                    .uri()

                return {
                    artwork: data.artwork,
                    fallback: fallbackImage,
                    // FIXME: `call(null, index)` is to prevent the following warning in list view mode
                    //        where the view is a C++ type:
                    //         > Calling C++ methods with 'this' objects different from the one they
                    //         > were retrieved from is broken, due to historical reasons. The original
                    //         > object is used as 'this' object. You can allow the given 'this' object
                    //         > to be used by setting 'pragma NativeMethodBehavior: AcceptThisObject'
                    textureProvider: root.currentItem?.itemAtIndex.call(null, index)?.artworkTextureProvider ?? null
                }
            }

            onRequestData: (indexes, resolve, reject) => {
                resolve(
                    indexes.map(x => model.getDataAt(x.row))
                )
            }

            onRequestInputItems: (indexes, data, resolve, reject) => {
                model.getItemsForIndexes(indexes, resolve)
            }
        }

        Component{
            id: gridComponent

            Widgets.ExpandGridItemView {
                id: gridView

                focus: true

                basePictureWidth: VLCStyle.gridCover_network_width
                basePictureHeight: VLCStyle.gridCover_network_height
                subtitleHeight: 0

                maxNbItemPerRow: 12

                selectionModel: loader.selectionModel
                model: root.model

                displayMarginBeginning: root.displayMarginBeginning
                displayMarginEnd: root.displayMarginEnd

                delegate: NetworkGridItem {
                    id: delegateGrid

                    width: gridView.cellWidth;
                    height: gridView.cellHeight;

                    pictureWidth: gridView.maxPictureWidth
                    pictureHeight: gridView.maxPictureHeight

                    subtitle: ""
                    dragItem: networkDragItem

                    onPlayClicked: playAt(index)
                    onItemClicked : (modifier, select) => {
                        gridView.leftClickOnItem(modifier, index, select)
                    }

                    onItemDoubleClicked: {
                        if (model.type === NetworkMediaModel.TYPE_NODE
                                || model.type === NetworkMediaModel.TYPE_DIRECTORY
                                || model.type === NetworkMediaModel.TYPE_PLAYLIST)
                            browse(model.tree, Qt.MouseFocusReason)
                        else
                            playAt(index)
                    }

                    onContextMenuButtonClicked: (_, globalMousePos) => {
                        gridView.rightClickOnItem(index)
                        contextMenu.popup(loader.selectionModel.selectedIndexes, globalMousePos)
                    }
                }

                onActionAtIndex: (index) => { _actionAtIndex(index) }

                Navigation.parentItem: root
                Navigation.upItem: root.header
            }
        }

        Component{
            id: tableComponent

            Widgets.TableViewExt {
                id: tableView

                property Component thumbnailColumn: NetworkThumbnailItem {
                    onPlayClicked: index => playAt(index)
                }

                property var _modelSmall: [{
                    weight: 1,

                    model: ({
                        criteria: "name",

                        title: "name",

                        subCriterias: [ "mrl" ],

                        text: qsTr("Name"),

                        headerDelegate: tableColumns.titleHeaderDelegate,
                        colDelegate: thumbnailColumn
                    })
                }]

                property var _modelMedium: [{
                    weight: 1,

                    model: {
                        criteria: "name",

                        title: "name",

                        text: qsTr("Name"),

                        headerDelegate: tableColumns.titleHeaderDelegate,
                        colDelegate: thumbnailColumn
                    }
                }, {
                    weight: 1,

                    model: {
                        criteria: "mrl",

                        text: qsTr("Url"),

                        showContextButton: true
                    }
                }, {
                    size: 0.5,

                    model: {
                        criteria: "duration",

                        text: qsTr("Duration"),

                        showContextButton: true,
                        headerDelegate: tableColumns.timeHeaderDelegate,
                        colDelegate: tableColumns.timeColDelegate
                    }
                }]

                displayMarginBeginning: root.displayMarginBeginning
                displayMarginEnd: root.displayMarginEnd
                fadingEdge.enableBeginningFade: root.enableBeginningFade
                fadingEdge.enableEndFade: root.enableEndFade

                dragItem: networkDragItem

                sortModel: (_availableRowWidth < VLCStyle.colWidth(4)) ? _modelSmall
                                                                       : _modelMedium

                model: root.model

                selectionModel: loader.selectionModel
                focus: true

                Navigation.parentItem: root
                Navigation.upItem: root.header

                rowHeight: VLCStyle.tableCoverRow_height

                rowContextMenu: root.contextMenu

                onActionForSelection: (selection) => _actionAtIndex(selection[0].row)
                onItemDoubleClicked: (index, model) => _actionAtIndex(index)

                onRightClick: (_,_,globalMousePos) => {
                    root.contextMenu.popup(loader.selectionModel.selectedIndexes, globalMousePos)
                }

                Widgets.TableColumns {
                    id: tableColumns

                    titleCover_width: VLCStyle.listAlbumCover_width
                    titleCover_height: VLCStyle.listAlbumCover_height
                }
            }
        }

        Component {
            id: emptyLabelComponent

            Widgets.EmptyPage {
                id: emptyPage

                listModel: root.model

                canAddFolder: false

                emptyIcon: {
                    switch (root.model.error) {
                    case NetworkMediaModel.ERROR_PERMISSION:
                        return VLCIcons.ic_fluent_lock_closed_24_regular
                    case NetworkMediaModel.ERROR_NOT_FOUND:
                    case NetworkMediaModel.ERROR_UNREACHABLE:
                        return VLCIcons.ic_fluent_plug_disconnected_24_regular
                    default:
                        return VLCIcons.ic_fluent_folder_24_regular
                    }
                }

                emptyText: {
                    switch (root.model.error) {
                    case NetworkMediaModel.ERROR_PERMISSION:
                        return qsTr("You don't have permission to open this folder.")
                    case NetworkMediaModel.ERROR_NOT_FOUND:
                    case NetworkMediaModel.ERROR_UNREACHABLE:
                        return qsTr("VLC can't reach this folder.\nCheck that the device is on and connected.")
                    default:
                        return qsTr("Nothing to see here, go back.")
                    }
                }

                Navigation.parentItem: root
                Navigation.upItem: root.header

                Widgets.ButtonExt {
                    visible: !emptyPage.filtered && !History.previousEmpty
                    focus: visible && !retryButton.visible

                    iconTxt: VLCIcons.ic_fluent_arrow_left_24_regular
                    text: qsTr("Back")

                    onClicked: History.previous(focusReason)
                }

                Widgets.ActionButtonPrimary {
                    id: retryButton

                    // trying again doesn't give the permission
                    visible: !emptyPage.filtered
                             && (root.model.error === NetworkMediaModel.ERROR_UNREACHABLE
                                 || root.model.error === NetworkMediaModel.ERROR_NOT_FOUND)
                    focus: visible

                    iconTxt: VLCIcons.ic_fluent_arrow_sync_24_regular
                    text: qsTr("Try again")

                    onClicked: root.model.retry()
                }
            }
        }

        Component {
            id: slowLabelComponent

            Widgets.EmptyState {
                iconTxt: VLCIcons.ic_fluent_hourglass_24_regular
                text: qsTr("This folder is taking a long time.")

                Navigation.parentItem: root
                Navigation.upItem: root.header

                Widgets.ButtonExt {
                    focus: true
                    enabled: !History.previousEmpty

                    text: qsTr("Cancel")

                    onClicked: History.previous(focusReason)
                }
            }
        }
    }
}
