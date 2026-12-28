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
import QtQuick.Layouts
import QtQuick.Templates as T

import VLC.Player
import VLC.Style
import VLC.Util
import VLC.Widgets as Widgets

// Tells that the picture stopped because more data is needed
T.Control {
    id: root

    readonly property bool _buffering: Player.isStarted
                                       && Player.playingState !== Player.PLAYING_STATE_PAUSED
                                       && Player.buffering < 1

    visible: false

    implicitWidth: implicitContentWidth + leftPadding + rightPadding
    implicitHeight: implicitContentHeight + topPadding + bottomPadding

    padding: VLCStyle.margin_small
    leftPadding: VLCStyle.margin_normal
    rightPadding: VLCStyle.margin_normal

    Accessible.role: Accessible.StatusBar
    Accessible.name: qsTr("Buffering")

    AccessibleCompat.id: "bufferingIndicator"

    Theme.colorSet: Theme.Window

    on_BufferingChanged: if (!_buffering) visible = false

    Timer {
        // most media don't need that long
        interval: 1000
        running: root._buffering
        onTriggered: root.visible = true
    }

    background: Widgets.PopupCard {
        radius: height / 2
    }

    contentItem: RowLayout {
        spacing: VLCStyle.margin_xsmall

        Widgets.BusyIndicatorExt {
            implicitWidth: VLCStyle.icon_small
            implicitHeight: VLCStyle.icon_small

            running: root.visible
            color: root.Theme.fg.primary
        }

        Widgets.ListLabel {
            text: qsTr("Buffering")
            color: root.Theme.fg.primary
        }
    }
}
