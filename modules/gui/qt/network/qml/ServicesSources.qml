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
import QtQuick.Layouts


import VLC.Widgets as Widgets
import VLC.Util
import VLC.MainInterface
import VLC.Style
import VLC.Network
import VLC.Dialogs
import VLC.Menus

Widgets.PageExt {
    id: root

    title: qsTr("Services")

    headerAction: Component {
        Widgets.ActionButtonPrimary {
            iconTxt: VLCIcons.add
            text: qsTr("Add a service")

            showText: !VLCStyle.isScreenSmall

            onClicked: root.browseServiceManage(focusReason)
        }
    }

    signal browseServiceManage(int reason)
    signal browseSourceRoot(string sourceName, int reason)

    hasGridListMode: false
    isSearchable: true

    function positionContentAtBeginning() {
        grid.positionViewAtBeginningAnimated()
    }

    contentItem: Widgets.ExpandGridItemView {
        //settings
        id: grid

        focus: true

        basePictureWidth: VLCStyle.gridCover_network_width
        basePictureHeight: VLCStyle.gridCover_network_height
        subtitleHeight: 0

        model: sourcesModel

        delegate: Widgets.GridItem {
            property var model: ({})
            property int index: -1
            readonly property bool is_podcast: model.name && model.name.startsWith("podcast")

            width: grid.cellWidth;
            height: grid.cellHeight;

            pictureWidth: grid.maxPictureWidth
            pictureHeight: grid.maxPictureHeight

            title: model.long_name ?? ""
            subtitle: ""
            playCoverShowPlay: false
            opensPage: true

            mediaCover.color: Theme.bg.highlight
            mediaCover.fallbackFillMode: Image.PreserveAspectFit
            readonly property bool _isIcon: /^qrc:.*svg$/.test(model.artwork?.toString() ?? "")

            image: _isIcon ? "" : (model.artwork ?? "")

            fallbackImage: {
                return SVGColorImage.colorize(_isIcon ? model.artwork : "qrc:///sd/directory.svg")
                    .color1(this.Theme.fg.primary)
                    .accent(this.Theme.accent)
                    .uri()
            }

            onItemDoubleClicked: {
                root.browseSourceRoot(model.name, Qt.TabFocusReason)
            }

            showMenuButton: is_podcast

            onItemClicked : (modifier, select) => {
                if (select)
                    grid.selectionModel.updateSelection(modifier, grid.currentIndex, index)
                grid.currentIndex = index
                grid.setCurrentItemFocus(Qt.MouseFocusReason)
            }

            onContextMenuButtonClicked: (menuParent, globalMousePos) => {
                if (is_podcast) {
                    serviceContextMenu.popup(globalMousePos, [qsTr("Configure...")])
                }
            }
        }

        onActionAtIndex: (index) => {
            browseSourceRoot(sourcesModel.getDataAt(index).name, Qt.TabFocusReason)
        }

        Navigation.cancelAction: function() {
            History.previous(Qt.BacktabFocusReason)
        }

        Widgets.LoadingShapes {
            anchors.fill: parent

            view: grid
            loading: sourcesModel.loading && sourcesModel.count === 0
        }

        Widgets.EmptyPage {
            anchors.centerIn: parent
            width: Math.min(implicitWidth, parent.width - 2 * VLCStyle.margin_normal)

            visible: !sourcesModel.loading && sourcesModel.count === 0
            focus: visible

            listModel: sourcesModel

            // the button of the page adds a service
            canAddFolder: false

            emptyIcon: VLCIcons.service
            emptyText: qsTr("No services yet")

            Navigation.parentItem: root
            Navigation.upItem: root.header
        }

        NetworkSourcesModel {
            id: sourcesModel

            ctx: MainCtx

            searchPattern: root.search.pattern
            sortOrder: root.sort.order
            sortCriteria: root.sort.criteria
        }
    }

    StringListMenu {
        id: serviceContextMenu

        ctx: MainCtx

        onSelected: (index, modelData) => {
            if (index === 0) {
                DialogsProvider.podcastConfigureDialog()
            }
        }
    }
}
