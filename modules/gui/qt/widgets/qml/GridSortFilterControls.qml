import QtQuick

import VLC.MainInterface
import VLC.Style
import VLC.Util
import VLC.Menus

NavigableRow {
    id: root

    spacing: VLCStyle.margin_xxsmall
    enabled: gridListBtn.visible || sortControl.visible || searchBox.visible

    property SortMenu sortMenu: null
    required property SortCtx sort
    required property SearchCtx search


    SearchBox {
        id: searchBox

        //TODO: initialise visible value with MainCtx
        visible: root.search.available
        height: VLCStyle.bannerButton_height
        buttonWidth: VLCStyle.bannerButton_width

        // it filters the page, the sidebar searches everywhere
        toggleButton.text: VLCIcons.ic_fluent_filter_24_regular

        Binding {
            target: root.search
            property: "pattern"
            value: searchBox.searchPattern
        }

        Connections {
            target: root.search
            function onAskShow() {
                searchBox.expandAndFocus()
            }

            function onAskClear() {
                // the text is cleared when the field is closed
                searchBox.retract()
            }
        }
    }

    SortControl {
        id: sortControl

        visible: root.sort.available
        enabled: visible
        width: VLCStyle.bannerButton_width
        height: VLCStyle.bannerButton_height
        font.pixelSize: VLCStyle.icon_banner
        description: qsTr("Sort")

        model: root.sort.model

        menu: root.sortMenu

        sortKey:  root.sort.criteria
        sortOrder: root.sort.order

        onSortSelected: (key) => {
            root.sort.criteria = key
        }
        onSortOrderSelected: (type) => {
            root.sort.order = type
        }
    }

    GridListSwitch {
        id: gridListBtn

        visible: MainCtx.hasGridListMode
        enabled: visible

        gridView: MainCtx.gridView

        onSelected: (gridView) => { MainCtx.gridView = gridView }
    }
}
