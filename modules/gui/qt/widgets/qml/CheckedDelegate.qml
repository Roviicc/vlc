
/*****************************************************************************
 * Copyright (C) 2020 VLC authors and VideoLAN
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

import VLC.Widgets as Widgets
import VLC.Style

T.ItemDelegate {
    id: control

    // Shown instead of the check mark
    property string iconTxt: ""

    // Settings

    implicitWidth: Math.max(implicitBackgroundWidth + leftInset + rightInset,
                            implicitContentWidth + leftPadding + rightPadding)
    implicitHeight: VLCStyle.dp(36, VLCStyle.scale)

    leftPadding: VLCStyle.margin_xsmall
    rightPadding: VLCStyle.margin_xsmall

    checkable: true

    font.pixelSize: VLCStyle.fontSize_large

    // Childs

    Theme.colorSet: Theme.Item

    Theme.focused: control.activeFocus
    Theme.hovered: control.hovered
    Theme.pressed: control.pressed
    Theme.enabled: control.enabled

    background: Widgets.AnimatedBackground {
        enabled: control.Theme.initialized

        radius: VLCStyle.button_radius

        color: (control.checked || control.hovered || control.down) ? control.Theme.bg.highlight
                                                                    : Qt.alpha(control.Theme.bg.highlight, 0.0)
        border.color: control.visualFocus ? control.Theme.visualFocus : Qt.alpha(control.Theme.visualFocus, 0.0)
    }

    contentItem: RowLayout {
        spacing: VLCStyle.margin_xsmall

        Widgets.IconLabel {
            // don't hide it, it would move the text when the control is unchecked
            opacity: (control.checked || control.iconTxt) ? 1.0 : 0.0

            Layout.preferredWidth: VLCStyle.icon_toolbar

            horizontalAlignment: Text.AlignHCenter

            text: control.checked ? VLCIcons.check : (control.iconTxt || VLCIcons.check)

            color: control.checked ? control.Theme.accent : control.Theme.fg.primary

            font.pixelSize: VLCStyle.icon_toolbar
        }

        Widgets.MenuLabel {
            Layout.fillWidth: true

            verticalAlignment: Text.AlignVCenter

            text: control.text

            font.pixelSize: control.font.pixelSize
            font.weight: Font.Normal

            color: control.checked ? control.Theme.accent : control.Theme.fg.primary
        }
    }
}
