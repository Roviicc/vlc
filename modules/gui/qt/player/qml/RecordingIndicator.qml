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

import VLC.MainInterface
import VLC.Player
import VLC.Style
import VLC.Util
import VLC.Widgets as Widgets

// Shown as long as the media is recorded, even when the controls are hidden
T.Control {
    id: root

    property date _start: new Date()

    property int _seconds: 0

    function _elapsedText() : string {
        const minutes = Math.floor(_seconds / 60)
        const pad = (value) => String(value).padStart(2, "0")
        if (minutes >= 60)
            return "%1:%2:%3".arg(Math.floor(minutes / 60)).arg(pad(minutes % 60)).arg(pad(_seconds % 60))
        return "%1:%2".arg(pad(minutes)).arg(pad(_seconds % 60))
    }

    visible: Player.recording

    implicitWidth: implicitContentWidth + leftPadding + rightPadding
    implicitHeight: implicitContentHeight + topPadding + bottomPadding

    padding: VLCStyle.margin_xsmall
    leftPadding: VLCStyle.margin_normal

    Accessible.role: Accessible.StatusBar
    Accessible.name: qsTr("Record")

    AccessibleCompat.id: "recordingIndicator"

    Theme.colorSet: Theme.Window

    onVisibleChanged: {
        if (visible) {
            _start = new Date()
            _seconds = 0
        }
    }

    Timer {
        interval: 1000
        repeat: true
        running: root.visible

        // the interval is not exact, so measure
        onTriggered: root._seconds = Math.round((Date.now() - root._start.getTime()) / 1000)
    }

    background: Widgets.PopupCard {
        radius: height / 2
    }

    contentItem: RowLayout {
        spacing: VLCStyle.margin_xsmall

        Rectangle {
            implicitWidth: VLCStyle.margin_small
            implicitHeight: VLCStyle.margin_small

            radius: width / 2

            color: "#fb2c36"
        }

        Widgets.ListLabel {
            text: qsTr("Record")
            color: root.Theme.fg.primary
        }

        Widgets.ListLabel {
            text: root._elapsedText()
            color: root.Theme.fg.secondary
            font.weight: Font.Normal

            // the digits don't have the same width, don't move the button each second
            Layout.preferredWidth: Math.max(implicitWidth, VLCStyle.dp(44, VLCStyle.scale))
        }

        Widgets.ButtonExt {
            text: qsTr("Stop")
            iconTxt: VLCIcons.stop

            AccessibleCompat.id: "stopRecordingButton"

            onClicked: Player.recording = false
        }
    }
}
