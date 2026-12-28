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

T.BusyIndicator {
    id: control

    property color color

    implicitWidth: VLCStyle.icon_normal
    implicitHeight: VLCStyle.icon_normal

    running: false

    contentItem: IconLabel {
        text: VLCIcons.ic_fluent_spinner_ios_20_regular

        font.pixelSize: Math.min(control.availableWidth, control.availableHeight)

        color: control.color

        opacity: control.running ? 1.0 : 0.0

        Behavior on opacity {
            NumberAnimation { duration: VLCStyle.duration_short }
        }

        RotationAnimator on rotation {
            running: control.running && control.visible

            loops: Animation.Infinite

            from: 0
            to: 360

            // slow enough not to be a distraction when the animations are reduced
            duration: VLCStyle.reducedMotion ? 6000 : 1000
        }
    }

    property int delay: VLCStyle.duration_humanMoment
    property bool runningDelayed: false
    onRunningDelayedChanged: {
        if (runningDelayed) {
            controlDelay.start()
        } else {
            controlDelay.stop()
            control.running = false
        }
    }

    Timer {
        id: controlDelay
        interval: control.delay
        running: false
        repeat: false
        onTriggered: control.running = true
    }
}
