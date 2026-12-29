/*****************************************************************************
 * Copyright (C) 2021 VLC authors and VideoLAN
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
import VLC.Player
import VLC.Widgets
import VLC.Util

PopupIconToolButton {
    id: root

    readonly property var _parentItem: {
        if ((typeof rootPlayer !== 'undefined') && rootPlayer)
            return rootPlayer
        else if ((typeof g_mainDisplay !== 'undefined') && g_mainDisplay)
            return g_mainDisplay
        else
            return null // the page is being closed, or the toolbar editor
    }

    // The speed is shown instead of the icon when it is not the normal one
    readonly property bool _showRate: !paintOnly && Math.abs(Player.rate - 1.0) >= 0.01

    popup.width: Math.min(VLCStyle.dp(360, VLCStyle.scale), (_parentItem?.width ?? 0) - VLCStyle.margin_xsmall * 2)

    // above the controls, next to the button
    popup.x: -VLCStyle.margin_xsmall
    popup.y: (popup.visible && root._parentItem) ? (root.mapFromItem(root._parentItem, 0, root._parentItem.positionSliderY).y - popup.height)
                           : 0

    text: VLCIcons.speed

    description: qsTr("Playback Speed")

    AccessibleCompat.id: "playbackSpeedButton"

    popup.contentItem: PlaybackSpeed {
        id: playbackSpeed

        Navigation.parentItem: root

        // NOTE: Mapping the right direction because the down action triggers the ComboBox.
        Navigation.rightItem: root

        onRadioButtonClicked: {
            root.popup.close()
        }
    }

    Connections {
        target: root.popup

        property int openingFocusReason: Qt.OtherFocusReason

        function onAboutToShow() {
            openingFocusReason = root.focusReason
        }

        function onOpened() {
            Helpers.enforceFocus(playbackSpeed.slider, openingFocusReason)
        }
    }

    contentItem: Item {
        implicitHeight: icon.implicitHeight
        implicitWidth: icon.implicitWidth

        IconLabel {
            id: icon

            anchors.fill: parent

            visible: !root._showRate

            text: root.text

            font: root.font

            color: root.color
        }

        Text {
            anchors.centerIn: parent

            visible: root._showRate

            font.pixelSize: VLCStyle.fontSize_small
            font.weight: Font.DemiBold

            text: qsTr("%1x").arg(+Player.rate.toFixed(2))

            color: root.color
        }
    }

    Item {
        anchors.fill: parent

        z: -1

        WheelToVLCConverter {
            id: wheelToVLC

            function handle(steps: int) {
                let func
                if (steps > 0)
                    func = root.popup.contentItem.slider.increase
                else
                    func = root.popup.contentItem.slider.decrease

                for (let i = 0; i < Math.abs(steps); ++i)
                    func()
            }

            Component.onCompleted: {
                wheelUpDown.connect(wheelToVLC.handle)
                wheelLeftRight.connect(wheelToVLC.handle)
            }
        }

        WheelHandler {
            orientation: Qt.Vertical | Qt.Horizontal

            acceptedDevices: PointerDevice.AllDevices

            onWheel: (wheel) => {
                if (!root.popup.contentItem || !root.popup.contentItem.slider) {
                    wheel.accepted = false
                    return
                }

                // NOTE: Uncomment below to support (not only handle) high precision adjustment:
                // if ((Math.abs(wheel.pixelDelta.x) % 120 > 0) || (Math.abs(wheel.pixelDelta.y) % 120 > 0)) {
                //     let delta = 0
                //     if (Math.abs(wheel.pixelDelta.x) > Math.abs(wheel.pixelDelta.y))
                //         delta = wheel.pixelDelta.x
                //     else
                //         delta = wheel.pixelDelta.y

                //     if (wheel.inverted)
                //         delta = -delta

                //     root.popup.contentItem.slider.value += 0.01 * delta
                // } else
                {
                    wheelToVLC.qmlWheelEvent(wheel)
                }

                wheel.accepted = true
            }
        }

        TapHandler {
            acceptedButtons: Qt.RightButton

            enabled: root.popup.contentItem && root.popup.contentItem.slider

            gesturePolicy: TapHandler.ReleaseWithinBounds

            onTapped: (eventPoint, button) => {
                root.popup.contentItem.slider.value = 0
            }
        }
    }
}
