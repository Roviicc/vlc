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

import VLC.MainInterface
import VLC.Player
import VLC.Style
import VLC.Widgets as Widgets

// Shown over the small covers of the lists: tells what is played, or plays the item
Rectangle {
    id: root

    // the item is the one that is played
    property bool isCurrent: false

    // show the play button, the pointer is over the item
    property bool showPlay: false

    readonly property string _status: {
        if (!isCurrent)
            return ""
        if (Player.playingState === Player.PLAYING_STATE_PLAYING)
            return VLCIcons.volume_high
        if (Player.playingState === Player.PLAYING_STATE_PAUSED)
            return VLCIcons.pause_filled
        return ""
    }

    readonly property bool _playVisible: showPlay && _status.length === 0

    // Optional, the row that must ignore the double click which starts with this button
    property TableViewDelegateExt delegate: null

    signal playClicked()

    visible: _playVisible || _status.length > 0

    color: Qt.rgba(0, 0, 0, 0.6)

    Widgets.IconLabel {
        anchors.centerIn: parent

        color: "white"

        font.pixelSize: VLCStyle.icon_toolbar

        text: root._playVisible ? VLCIcons.play_filled : root._status
    }

    MouseArea {
        anchors.fill: parent

        enabled: root._playVisible

        // don't select the item
        onClicked: {
            if (root.delegate)
                root.delegate.playTime = Date.now()
            root.playClicked()
        }

        // without it, a double click would play the item twice
        onDoubleClicked: { }
    }
}
