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
import QtQuick.Templates as T

import VLC.Style

// Shortens a text that does not fit, and tells it entirely in a tooltip
Item {
    id: root

    // the text to shorten, don't add horizontal anchors on it
    property Text label: undefined

    // displays the tooltip without the mouse, for the keyboard navigation
    property bool showFullText: false

    readonly property bool truncated: !!label && (label.width < label.implicitWidth)

    //Accessible
    Accessible.role: Accessible.StaticText
    Accessible.name: label.text

    onLabelChanged: {
        label.width = Qt.binding(() => Math.min(label.implicitWidth, root.width))
        label.x = Qt.binding(() => root.LayoutMirroring.enabled ? (root.width - label.width) : 0)
        label.elide = Text.ElideRight
        label.Accessible.ignored = true
    }

    // a text that is set after the tooltip was asked for is not shown, wait for it
    T.ToolTip.visible: visible && truncated && T.ToolTip.text.length > 0
                       && (hoverHandler.hovered || showFullText)
    T.ToolTip.text: label?.text ?? ""
    T.ToolTip.delay: VLCStyle.delayToolTipAppear
    // it must not hide the items around for long
    T.ToolTip.timeout: hoverHandler.hovered ? 0 : VLCStyle.duration_humanMoment

    HoverHandler {
        id: hoverHandler
    }
}
