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
import QtQuick.Layouts

import VLC.MainInterface
import VLC.Player
import VLC.Style
import VLC.Widgets as Widgets
import VLC.Util

ColumnLayout {
    id: root

    property alias slider: slider

    signal radioButtonClicked(T.AbstractButton button)

    // Private

    // NOTE: 0.96 and 1.04 are useful for video enthusiasts.
    property var _values: [ 0.25, 0.5, 0.75, 0.96, 1.0, 1.04, 1.25, 1.5, 1.75, 2 ]

    property bool _update: true

    property real _value: 1.0

    property real _minimum: 0.25
    property real _maximum: 4.0

    property real _threshold: 0.03

    // Settings

    spacing: VLCStyle.margin_small

    // Events

    Component.onCompleted: _updateValue(Player.rate)

    // Function

    function _updateValue(value) {
        _update = false

        _applySlider(value)

        _update = true
    }

    function _applySlider(value) {
        value = 17 * Math.log(value) / Math.log(2)

        if (value <= 1.0)
            slider.value = Math.max(slider.from, value)
        else
            slider.value = Math.min(value, slider.to)
    }

    function sliderToSpeed(value) {
        return Math.pow(2, value / 17)
    }

    function _applyPlayer(value) {
        if (_update === false)
            return

        value = sliderToSpeed(value)

        if (!slider.fineAdjustment) {
            for (let i = 0; i < _values.length; i++) {
                const clamp = _values[i]

                if (_testClamp(value, clamp)) {
                    value = clamp

                    break
                }
            }
        }

        _update = false

        Player.rate = value

        _update = true
    }

    function _testClamp(value, target) {
        return (Math.abs(value - target) < _threshold)
    }

    // Connections

    Connections {
        target: Player

        function onRateChanged() {
            _updateValue(Player.rate)
        }
    }

    // Children

    Theme.colorSet: Theme.Window

    RowLayout {
        Layout.fillWidth: true

        spacing: VLCStyle.margin_xsmall

        Widgets.MenuLabel {
            id: label

            Layout.fillWidth: true

            text: qsTr("Playback Speed")

            AccessibleCompat.id: "playbackSpeedLabel"

            font.weight: Font.Medium

            color: root.Theme.fg.primary
        }

        Widgets.SubtitleLabel {
            text: qsTr("%1x").arg(+Player.rate.toFixed(2))

            font.pixelSize: VLCStyle.dp(17, VLCStyle.scale)

            color: root.Theme.accent
        }
    }

    Widgets.SliderExt {
        id: slider

        Layout.fillWidth: true

        handleAlwaysVisible: true

        // NOTE: These values come from the VLC 3.x implementation.
        from: -34
        to: 34

        stepSize: 1

        wheelEnabled: true

        toolTipTextProvider: function (value) {
            return sliderToSpeed(value).toFixed(2)
        }

        toolTipFollowsMouse: true

        Accessible.name: qsTr("Playback speed")
        AccessibleCompat.id: "playbackSpeedSlider"

        Navigation.parentItem: root
        Navigation.downItem: radioButtonRepeater.count > 0 ? radioButtonRepeater.itemAt(0) : null

        Keys.priority: Keys.AfterItem
        Keys.onPressed: (event) => Navigation.defaultKeyAction(event)

        onValueChanged: root._applyPlayer(value)

        // Keep the last drag modifiers until the slider applies its release position.
        property bool fineAdjustment: false
        onPressedChanged: if (!pressed) fineAdjustment = false

        PointHandler {
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            acceptedButtons: Qt.LeftButton

            onPointChanged: {
                if (point.pressedButtons & Qt.LeftButton)
                    slider.fineAdjustment = point.modifiers === Qt.ShiftModifier
            }
        }

        PointHandler {
            acceptedDevices: PointerDevice.TouchScreen

            onPointChanged: {
                slider.fineAdjustment = point.modifiers === Qt.ShiftModifier
            }
        }

        Rectangle {
            id: tickmark

            parent: slider.background
            x: parent.width * .5
            width: VLCStyle.dp(1, VLCStyle.scale)
            height: parent.height
            visible: root.sliderToSpeed(slider.value) !== 1
            color: {
                return root.sliderToSpeed(slider.value) > 1 ? slider.Theme.fg.negative : slider.Theme.fg.primary
            }
        }
    }

    RowLayout {
        Layout.fillWidth: true
        Layout.topMargin: -VLCStyle.margin_xsmall

        Widgets.CaptionLabel {
            Layout.fillWidth: true

            text: qsTr("0.25")

            color: root.Theme.fg.secondary
        }

        Widgets.CaptionLabel {
            text: qsTr("4.00")

            color: root.Theme.fg.secondary
        }
    }

    Widgets.CaptionLabel {
        Layout.fillWidth: true

        text: qsTr("Presets:")

        font.weight: Font.Medium

        color: root.Theme.fg.secondary
    }

    Flow {
        id: presets

        Layout.fillWidth: true
        Layout.topMargin: -VLCStyle.margin_xsmall

        spacing: VLCStyle.margin_xxsmall

        T.ButtonGroup {
            id: buttonGroup

            onClicked: function(button /* : AbstractButton */) {
                Player.rate = button.modelData
                root.radioButtonClicked(button)
            }
        }

        Repeater {
            id: radioButtonRepeater

            model: root._values

            delegate: Widgets.ButtonExt {
                id: preset

                required property double modelData
                required property int index

                text: modelData

                checkable: true

                Binding on checked { value: Math.abs(Player.rate - preset.modelData) < 0.01 } // need some generous epsilon here

                horizontalPadding: VLCStyle.margin_small

                // the short ones are round
                width: Math.max(implicitWidth, height)

                // only the current speed stands out
                Theme.colorSet: checked ? Theme.ButtonAccent : Theme.ToolButton

                T.ButtonGroup.group: buttonGroup

                Accessible.role: Accessible.RadioButton

                Navigation.parentItem: root
                Navigation.leftItem: (index > 0) ? radioButtonRepeater.itemAt(index - 1) : null
                Navigation.rightItem: radioButtonRepeater.itemAt(index + 1)
                Navigation.upItem: slider
                Navigation.downItem: normalSpeed
            }
        }
    }

    Widgets.ButtonExt {
        id: normalSpeed

        text: qsTr("Normal Speed")

        onClicked: Player.rate = 1.0

        Navigation.parentItem: root
        Navigation.upItem: radioButtonRepeater.count > 0 ? radioButtonRepeater.itemAt(0) : slider
    }
}
