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

import VLC.MainInterface
import VLC.Widgets as Widgets
import VLC.Style
import VLC.Util

T.ToolButton {
    id: control

    // Properties

    property bool paintOnly: false

    required property string description

    property color color: (control.checked) ? Theme.accent : Theme.fg.primary

    // The button is above a video, whatever its colors are
    property bool overVideo: false

    // What the button opens is shown
    property bool opened: false

    property color backgroundColor: {
        if (overVideo)
            return Qt.rgba(1, 1, 1, (opened || down) ? 0.3 : 0.2)
        return opened ? Theme.bg.secondary : Theme.bg.primary
    }

    readonly property bool _showBackground: !flat || (enabled && (hovered || down || opened))

    // round, or fully rounded when the button is not square
    property real radius: Math.min(width, height) / 2

    // Settings

    flat: true

    padding: 0

    enabled: !paintOnly

    implicitWidth: Math.max(implicitBackgroundWidth + leftInset + rightInset,
                            implicitContentWidth + leftPadding + rightPadding)
    implicitHeight: Math.max(implicitBackgroundHeight + topInset + bottomInset,
                             implicitContentHeight + topPadding + bottomPadding)

    baselineOffset: contentItem.y + contentItem.baselineOffset

    font.pixelSize: VLCStyle.icon_toolbar
    font.family: VLCIcons.fontFamily

    // Keys

    // when the button doesn't look selected, Space is for the player and not for the button
    Keys.priority: control.visualFocus ? Keys.AfterItem : Keys.BeforeItem

    Keys.onSpacePressed: (event) => {
        event.accepted = !control.visualFocus && MainCtx.sendPlaybackKey(event.key, event.modifiers)
    }

    Keys.onPressed: (event) => Navigation.defaultKeyAction(event)

    // the buttons only know the space bar
    Keys.onReturnPressed: (event) => { if (!event.isAutoRepeat) control.click() }
    Keys.onEnterPressed: (event) => { if (!event.isAutoRepeat) control.click() }

    // Accessible

    Accessible.onPressAction: control.clicked()

    Accessible.name: description

    // Tooltip

    T.ToolTip.visible: (hovered || visualFocus) && !opened

    T.ToolTip.delay: VLCStyle.delayToolTipAppear

    T.ToolTip.text: description

    // Events

    Component.onCompleted: console.assert(text !== "", "text is empty")

    // Children

    Theme.colorSet: Theme.ToolButton
    Theme.enabled: control.paintOnly || control.enabled
    Theme.focused: control.visualFocus
    Theme.hovered: control.hovered
    Theme.pressed: control.down

    background: Widgets.AnimatedBackground {
        implicitWidth: control.font.pixelSize
        implicitHeight: control.font.pixelSize

        enabled: control.Theme.initialized

        color: control._showBackground
               ? control.backgroundColor : Qt.alpha(control.backgroundColor, 0.0)

        border.color: {
            if (control.visualFocus)
                return control.Theme.visualFocus
            if (control._showBackground && !control.overVideo)
                return control.Theme.border
            return Qt.alpha(control.Theme.border, 0.0)
        }

        radius: control.radius
    }

    contentItem: Widgets.IconLabel {
        text: control.text

        color: control.color

        DelayedBehavior on color {
            delayedEnabled: control.Theme.initialized

            ColorAnimation {
                duration: VLCStyle.duration_long
            }
        }

        font: control.font
    }
}
