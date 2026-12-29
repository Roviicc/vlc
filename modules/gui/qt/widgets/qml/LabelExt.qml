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
import VLC.Style

T.Label {
    // follows the direction of the page, not the one of the text
    horizontalAlignment: Text.AlignLeft

    // a text with several lines is wider than its label too, there it depends on what is cut
    T.ToolTip.visible: (elide !== Text.ElideNone)
                       && (wrapMode === Text.NoWrap ? (width < implicitWidth) : truncated)
                       && hoverHandler.hovered
    T.ToolTip.delay: VLCStyle.delayToolTipAppear
    T.ToolTip.text: text

    property alias hovered: hoverHandler.hovered

    HoverHandler {
        id: hoverHandler
    }
}
