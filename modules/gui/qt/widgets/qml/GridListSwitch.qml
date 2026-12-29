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

import VLC.MainInterface
import VLC.Style
import VLC.Widgets as Widgets

// Selects between the grid and the list, both choices are always visible
T.AbstractButton {
    id: control

    property bool gridView: true

    // the user picked the view
    signal selected(bool gridView)

    readonly property real _padding: VLCStyle.dp(2, VLCStyle.scale)

    implicitWidth: implicitContentWidth + leftPadding + rightPadding
    implicitHeight: implicitContentHeight + topPadding + bottomPadding

    padding: _padding

    text: qsTr("List/Grid")

    Accessible.name: text
    Accessible.onPressAction: control.selected(!control.gridView)

    T.ToolTip.visible: (hovered || visualFocus)
    T.ToolTip.delay: VLCStyle.delayToolTipAppear
    T.ToolTip.text: text

    Keys.priority: Keys.AfterItem
    Keys.onPressed: (event) => Navigation.defaultKeyAction(event)

    // the buttons only know the space bar
    Keys.onReturnPressed: (event) => { if (!event.isAutoRepeat) control.click() }
    Keys.onEnterPressed: (event) => { if (!event.isAutoRepeat) control.click() }

    onClicked: control.selected(!control.gridView)

    Theme.colorSet: Theme.ButtonStandard
    Theme.focused: control.visualFocus
    Theme.enabled: control.enabled

    background: Rectangle {
        radius: height / 2

        color: control.Theme.bg.primary

        // the focus ring is around the switch
        Rectangle {
            anchors.fill: parent
            anchors.margins: -border.width * 2

            visible: control.visualFocus

            radius: height / 2
            color: "transparent"
            border.width: VLCStyle.focus_border
            border.color: control.Theme.visualFocus
        }
    }

    contentItem: Item {
        implicitWidth: segments.implicitWidth
        implicitHeight: segments.implicitHeight

        Rectangle {
            id: selection

            width: VLCStyle.bannerButton_width
            height: parent.height

            x: (control.gridView !== control.mirrored) ? 0 : width
            radius: height / 2

            color: viewTheme.Theme.palette?.isDark ? hoveredTheme.Theme.bg.primary
                                                   : viewTheme.Theme.bg.primary

            Behavior on x {
                NumberAnimation {
                    duration: VLCStyle.duration_short
                    easing.type: Easing.InOutCubic
                }
            }
        }

        Row {
            id: segments

            Segment {
                text: VLCIcons.grid
                current: control.gridView
            }

            Segment {
                text: VLCIcons.list
                current: !control.gridView
            }
        }
    }

    // colors of the page, for the selection
    Item {
        id: viewTheme

        visible: false
        Theme.colorSet: Theme.View
    }

    Item {
        id: hoveredTheme

        visible: false
        Theme.colorSet: Theme.ButtonStandard
        Theme.hovered: true
    }

    component Segment: Widgets.IconLabel {
        property bool current: false

        width: VLCStyle.bannerButton_width
        height: VLCStyle.bannerButton_height - 2 * control._padding

        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter

        font.pixelSize: VLCStyle.icon_banner

        color: current ? viewTheme.Theme.fg.primary
                       : viewTheme.Theme.fg.secondary
    }
}
