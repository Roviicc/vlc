/*****************************************************************************
 * Copyright (C) 2024 VLC authors and VideoLAN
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
import VLC.Widgets as Widgets
import VLC.Style
import VLC.Util

T.ItemDelegate {
    id: control

    // Properties

    property string iconTxt: ""

    // icon displayed when the page is the current one
    property string iconCheckedTxt: iconTxt

    property real radius: VLCStyle.button_radius

    // Settings

    implicitWidth: Math.max(implicitBackgroundWidth + leftInset + rightInset,
                            implicitContentWidth + leftPadding + rightPadding)
    implicitHeight: Math.max(implicitBackgroundHeight + topInset + bottomInset,
                             implicitContentHeight + topPadding + bottomPadding)

    padding: VLCStyle.margin_xsmall
    spacing: VLCStyle.margin_xsmall

    font.pixelSize: VLCStyle.fontSize_large
    font.weight: control.checked ? Font.Medium : Font.Normal

    // Accessible

    Accessible.onPressAction: control.clicked()

    // Tooltip

    T.ToolTip.visible: (T.ToolTip.text && label.truncated && (hovered || visualFocus))

    T.ToolTip.delay: VLCStyle.delayToolTipAppear

    T.ToolTip.text: text

    // Childs

    Theme.colorSet: Theme.TabButton

    Theme.focused: control.visualFocus
    Theme.hovered: control.hovered
    Theme.pressed: control.down
    Theme.enabled: control.enabled

    background: Widgets.AnimatedBackground {
        enabled: control.Theme.initialized

        implicitHeight: VLCStyle.buttonHeightNavigationPane

        color: control.checked ? control.Theme.bg.secondary : control.Theme.bg.primary
        border.color: control.visualFocus ? control.Theme.visualFocus
                                          : Qt.alpha(control.Theme.visualFocus, 0.0)

        radius: control.radius
    }

    // the button would take it
    Keys.onSpacePressed: (event) => {
        event.accepted = MainCtx.sendPlaybackKey(event.key, event.modifiers)
    }

    contentItem: RowLayout {
        spacing: control.spacing

        Widgets.IconLabel {
            id: iconLabel

            Layout.preferredWidth: VLCStyle.icon_toolbar

            visible: text.length > 0

            text: control.checked ? control.iconCheckedTxt : control.iconTxt

            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter

            color: label.color

            font.pixelSize: VLCStyle.icon_toolbar
        }

        T.Label {
            id: label

            Layout.fillWidth: true
            Layout.fillHeight: true

            text: control.text

            // follows the direction of the page, not the one of the text
            horizontalAlignment: Text.AlignLeft
            verticalAlignment: Text.AlignVCenter

            color: control.checked ? control.Theme.fg.secondary : control.Theme.fg.primary

            elide: Text.ElideRight

            font: control.font

            textFormat: Text.PlainText

            //button text is already exposed
            Accessible.ignored: true
        }
    }
}
