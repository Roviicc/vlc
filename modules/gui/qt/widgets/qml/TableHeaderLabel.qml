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

import VLC.Style
import VLC.Widgets as Widgets

// Label of a column with its sort order
Item {
    id: headerLabel

    property alias text: label.text
    property alias horizontalAlignment: label.horizontalAlignment
    property bool sorted: false
    property int sortOrder: Qt.AscendingOrder

    implicitWidth: label.implicitWidth + (sorted ? (sortIcon.width + sortIcon.anchors.leftMargin) : 0)
    implicitHeight: label.implicitHeight

    Widgets.MenuCaption {
        id: label

        anchors.verticalCenter: parent.verticalCenter

        width: Math.min(implicitWidth, parent.width - (sortIcon.visible ? sortIcon.width + VLCStyle.margin_xxsmall : 0))

        x: {
            if (horizontalAlignment === Text.AlignHCenter)
                return (parent.width - width) / 2
            return headerLabel.LayoutMirroring.enabled ? (parent.width - width) : 0
        }

        font.weight: Font.DemiBold

        color: headerLabel.sorted ? headerLabel.Theme.fg.primary : headerLabel.Theme.fg.secondary

        Accessible.ignored: true
    }

    Widgets.IconLabel {
        id: sortIcon

        anchors.left: label.right
        anchors.leftMargin: VLCStyle.margin_xxsmall
        anchors.verticalCenter: parent.verticalCenter

        visible: headerLabel.sorted

        text: (headerLabel.sortOrder === Qt.AscendingOrder) ? VLCIcons.expand_inverted
                                                            : VLCIcons.expand
        font.pixelSize: VLCStyle.fontSize_small
        color: headerLabel.Theme.fg.primary
    }
}
