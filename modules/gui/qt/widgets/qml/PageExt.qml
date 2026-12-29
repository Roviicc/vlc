/*****************************************************************************
 * Copyright (C) 2025 VLC authors and VideoLAN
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

import VLC.MainInterface
import VLC.Style
import VLC.Menus
import VLC.Util

T.Page {
    id: root

    //path of the current page loader
    property var pagePrefix: []

    // Same as contentItem. The creation of contentItem is deferred, and there is
    // no signal when it finishes: a binding to contentItem may keep the value null
    property Item _content: null

    //indicates whether the subview support grid/list mode
    property bool hasGridListMode: _content?.hasGridListMode ?? false

    property bool isSearchable: _content?.isSearchable ?? false

    property var sortModel: _content?.sortModel ?? null

    // the order of the page until the user picks one
    property string defaultSortCriteria: ""
    property int defaultSortOrder: Qt.AscendingOrder

    //button displayed at the end of the header
    property Component headerAction: null

    //the way to this page, see Breadcrumb
    property var breadcrumb: []

    //text displayed under the title
    property string subtitle: ""

    signal breadcrumbSelected(int index, int reason)

    //property is *not* readOnly, a PageLoader may define a localMenuDelegate common for its subviews (music, video)
    property SortMenu sortMenu: null

    property int displayMarginBeginning: 0
    property int displayMarginEnd: 0

    property bool enableBeginningFade: true
    property bool enableEndFade: true

    // item to go back to when the page is loaded from the history
    property int initialIndex: -1

    readonly property SearchCtx search: _searchCtx
    readonly property SortCtx sort: _sortCtx

    SearchCtx {
        id: _searchCtx
        available: root.isSearchable
    }

    SortCtx {
        id: _sortCtx

        readonly property string _sortCriteriaKey: ["sortCriteria", ...root.pagePrefix].join("/")
        readonly property string _sortOrderKey:  ["sortOrder", ...root.pagePrefix].join("/")

        available: Helpers.isArray(root.sortModel) && (root.sortModel).length > 0
        model: root.sortModel

        //save & restore setting of the page
        Component.onCompleted: {
            const criteria = MainCtx.settingValue(_sortCriteriaKey, undefined)
            if (!criteria) {
                // the user has never sorted this page, the order that was saved is
                // the default one of a previous version
                _sortCtx.criteria = root.defaultSortCriteria
                _sortCtx.order = root.defaultSortOrder
                return
            }

            _sortCtx.criteria = criteria

            const order = MainCtx.settingValue(_sortOrderKey, undefined)
            if (order !== undefined)
                _sortCtx.order = parseInt(order)
        }

        Component.onDestruction: {
            MainCtx.setSettingValue(_sortCriteriaKey, _sortCtx.criteria)
            MainCtx.setSettingValue(_sortOrderKey, _sortCtx.order)
        }
    }

    Binding {
        target: MainCtx
        property: "hasGridListMode";
        value: root.hasGridListMode
    }

    onContentItemChanged: _setContent()

    function _setContent() {
        _content = contentItem
        if (!contentItem)
            return
        contentItem.Navigation.parentItem = root
        contentItem.Navigation.upItem = root.header
    }

    Component.onCompleted: {
        _setContent()

        if (initialIndex >= 0 && contentItem && contentItem.initialIndex !== undefined)
            contentItem.initialIndex = initialIndex
    }

    function positionContentAtBeginning() {
        contentItem?.positionContentAtBeginning?.()
    }

    implicitWidth: Math.max(implicitBackgroundWidth + leftInset + rightInset,
                            implicitContentWidth + leftPadding + rightPadding)
    implicitHeight: Math.max(implicitBackgroundHeight + topInset + bottomInset,
                             implicitContentHeight + topPadding + bottomPadding
                             + (implicitHeaderHeight > 0 ? implicitHeaderHeight + spacing : 0)
                             + (implicitFooterHeight > 0 ? implicitFooterHeight + spacing : 0))

    header: DefaultPageHeader {
        text: root.title
        action: root.headerAction

        subtitle: root.subtitle
        breadcrumb: root.breadcrumb

        onBreadcrumbSelected: (index, reason) => root.breadcrumbSelected(index, reason)

        leftPadding: VLCStyle.dynamicAppMargins(width) + VLCStyle.layout_left_margin + root.leftPadding
        rightPadding: VLCStyle.dynamicAppMargins(width) + VLCStyle.layout_right_margin + root.rightPadding

        sortMenu: root.sortMenu

        search: _searchCtx
        sort: _sortCtx

        Navigation.parentItem: root
        Navigation.downAction: function() {
            if (typeof root.setCurrentItemFocus === "function")
                root.setCurrentItemFocus(Qt.TabFocusReason)
            else if (typeof root.contentItem?.setCurrentItemFocus === "function")
             root.contentItem.setCurrentItemFocus(Qt.TabFocusReason)
            else if (root.contentItem)
                root.contentItem.forceActiveFocus(Qt.TabFocusReason)
        }
    }

    component DefaultPageHeader: T.ToolBar {
        id: defaultPageHeader

        // Properties
        property alias text: label.text

        property alias sortMenu: gridSortFilter.sortMenu

        property alias search: gridSortFilter.search
        property alias sort: gridSortFilter.sort

        property alias action: actionLoader.sourceComponent

        property alias subtitle: subtitleLabel.text
        property alias breadcrumb: breadcrumbItem.path

        signal breadcrumbSelected(int index, int reason)

        position: T.ToolBar.Header

        topPadding: VLCStyle.pageTitle_top_padding
        bottomPadding: VLCStyle.margin_normal

        // FIXME: `GridItem`'s background extends beyond its
        //        bounding rect, violating the hypothetical
        //        clip test (see 7e6b23db).
        bottomInset: (MainCtx.hasGridListMode && MainCtx.gridView) ? VLCStyle.gridItemSelectedBorder : undefined

        // Settings

        implicitWidth: Math.max(implicitBackgroundWidth + leftInset + rightInset,
                                implicitContentWidth + leftPadding + rightPadding)
        implicitHeight: Math.max(implicitBackgroundHeight + topInset + bottomInset,
                                 implicitContentHeight + topPadding + bottomPadding)

        Navigation.navigable: breadcrumbItem.visible || gridSortFilter.enabled || (actionLoader.item?.enabled ?? false)

        // Children

        Theme.colorSet: Theme.View

        background: Rectangle {
            color: defaultPageHeader.Theme.bg.primary
        }

        ColumnLayout {
            anchors.fill: parent

            spacing: 0

            Breadcrumb {
                id: breadcrumbItem

                Layout.fillWidth: true

                visible: path.length > 1

                focus: visible && !gridSortFilter.enabled && !(actionLoader.item?.enabled ?? false)

                onItemSelected: (index, reason) => defaultPageHeader.breadcrumbSelected(index, reason)

                Navigation.parentItem: defaultPageHeader
                Navigation.downAction: function() {
                    if (gridSortFilter.enabled)
                        gridSortFilter.forceActiveFocus(Qt.TabFocusReason)
                    else if (actionLoader.item?.enabled)
                        actionLoader.item.forceActiveFocus(Qt.TabFocusReason)
                    else
                        defaultPageHeader.Navigation.defaultNavigationDown()
                }
            }

            GridLayout {
                id: row

                // the controls go under a title that does not fit next to them
                readonly property bool _wrap: (width < VLCStyle.dp(440, VLCStyle.scale))
                                              && (width < (label.implicitWidth
                                                           + gridSortFilter.implicitWidth
                                                           + (actionLoader.visible ? actionLoader.implicitWidth : 0)
                                                           + columnSpacing * 2))

                Layout.fillWidth: true
                Layout.fillHeight: true

                columns: 3
                columnSpacing: VLCStyle.margin_small
                rowSpacing: VLCStyle.margin_xsmall

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    Layout.columnSpan: row._wrap ? 3 : 1

                    spacing: 0

                    SubtitleLabel {
                        id: label

                        Layout.fillWidth: true

                        font.pixelSize: VLCStyle.fontSize_pageTitle

                        Accessible.role: Accessible.Heading

                        color: defaultPageHeader.Theme.fg.primary
                    }

                    CaptionLabel {
                        id: subtitleLabel

                        Layout.fillWidth: true

                        visible: text.length > 0

                        font.pixelSize: VLCStyle.fontSize_normal

                        color: defaultPageHeader.Theme.fg.secondary
                    }
                }

                GridSortFilterControls {
                    id: gridSortFilter

                    Layout.alignment: Qt.AlignVCenter

                    focus: true
                    sort: _sortCtx
                    search: _searchCtx
                    Navigation.parentItem: defaultPageHeader
                    Navigation.rightItem: actionLoader.item
                    Navigation.upItem: breadcrumbItem.visible ? breadcrumbItem : null
                }

                Loader {
                    id: actionLoader

                    // an action that is not available doesn't take any room
                    visible: status === Loader.Ready && (item.available ?? true)

                    Layout.alignment: Qt.AlignRight | Qt.AlignVCenter

                    onLoaded: {
                        item.Navigation.parentItem = defaultPageHeader
                        item.Navigation.leftItem = gridSortFilter
                        item.Navigation.upItem = Qt.binding(() => breadcrumbItem.visible ? breadcrumbItem : null)
                    }
                }
            }
        }
    }
}
