/*****************************************************************************
 * Copyright (C) 2025 VLC authors and VideoLAN
 * Copyright (C) 2017 The Qt Company Ltd.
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
import VLC.Widgets

// Based on Qt Quick Basic Style:
T.CheckBox {
    id: control

    implicitWidth: Math.max(implicitBackgroundWidth + leftInset + rightInset,
                            implicitContentWidth + leftPadding + rightPadding)
    implicitHeight: Math.max(implicitBackgroundHeight + topInset + bottomInset,
                             implicitContentHeight + topPadding + bottomPadding,
                             implicitIndicatorHeight + topPadding + bottomPadding)

    padding: VLCStyle.margin_xxsmall
    spacing: VLCStyle.margin_xsmall

    Keys.priority: Keys.AfterItem
    Keys.onPressed: (event) => Navigation.defaultKeyAction(event)

    Theme.colorSet: Theme.ButtonStandard

    Theme.focused: control.visualFocus
    Theme.hovered: control.hovered
    Theme.enabled: control.enabled
    Theme.pressed: control.down

    // keep in sync with CheckDelegate.qml (shared CheckIndicator.qml was removed for performance reasons)
    indicator: Rectangle {
        id: indicator

        readonly property bool _filled: control.checkState !== Qt.Unchecked

        implicitWidth: VLCStyle.dp(20, VLCStyle.scale)
        implicitHeight: implicitWidth

        x: control.text ? (control.mirrored ? control.width - width - control.rightPadding : control.leftPadding) : control.leftPadding + (control.availableWidth - width) / 2
        y: control.topPadding + (control.availableHeight - height) / 2

        radius: VLCStyle.dp(4, VLCStyle.scale)

        // the colors of a main button
        Theme.colorSet: Theme.ButtonAccent
        Theme.hovered: control.hovered
        Theme.enabled: control.enabled
        Theme.pressed: control.down

        color: _filled ? indicator.Theme.bg.primary : "transparent"

        border.width: control.visualFocus ? VLCStyle.focus_border
                                          : (_filled ? 0 : VLCStyle.border)
        border.color: control.visualFocus ? control.Theme.visualFocus : control.Theme.fg.secondary
        border.pixelAligned: (radius < Number.EPSILON)

        Rectangle {
            anchors.centerIn: parent

            width: parent.width / 2
            height: VLCStyle.dp(2, VLCStyle.scale)

            color: indicator.Theme.fg.primary

            visible: (control.checkState === Qt.PartiallyChecked)
        }

        IconLabel {
            anchors.centerIn: parent

            font.pixelSize: VLCStyle.dp(16, VLCStyle.scale)

            color: indicator.Theme.fg.primary

            text: VLCIcons.check

            visible: (control.checkState === Qt.Checked)
        }
    }

    contentItem: ListLabel {
        leftPadding: control.indicator && !control.mirrored ? control.indicator.width + control.spacing : 0
        rightPadding: control.indicator && control.mirrored ? control.indicator.width + control.spacing : 0

        text: control.text
        color: control.Theme.fg.primary
    }
}
