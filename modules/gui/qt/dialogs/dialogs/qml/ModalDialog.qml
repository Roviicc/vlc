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
import QtQuick.Controls.Basic
import QtQuick.Templates as T
import QtQuick.Layouts

import VLC.MainInterface
import VLC.Widgets as Widgets
import VLC.Util
import VLC.Style

Dialog {
    id: control

    property Item rootWindow: null

    focus: true
    modal: true

    anchors.centerIn: T.Overlay.overlay

    // shown in front of the title when the answer matters
    property bool warning: false

    property int preferredWidth: VLCStyle.dp(480, VLCStyle.scale)

    padding: VLCStyle.margin_large
    topPadding: VLCStyle.margin_xsmall
    margins: VLCStyle.margin_normal

    width: Math.min(preferredWidth,
                    Math.max(0, (T.Overlay.overlay?.width ?? preferredWidth) - leftMargin - rightMargin))

    implicitHeight: (header && header.visible ? header.implicitHeight + spacing : 0)
                    + (footer && footer.visible ? footer.implicitHeight + spacing : 0)
                    + (contentHeight > 0 ? contentHeight + topPadding + bottomPadding : 0)

    closePolicy: Popup.CloseOnEscape

    Theme.palette: VLCStyle.palette
    Theme.colorSet: Theme.Window

    T.Overlay.modal: Rectangle {
        color: Qt.rgba(0, 0, 0, (VLCStyle.palette?.isDark ?? false) ? 0.6 : 0.4)

        Behavior on opacity {
            NumberAnimation { duration: VLCStyle.duration_short }
        }
    }

    background: Rectangle {
        color: control.Theme.bg.secondary

        radius: VLCStyle.panel_radius

        border.width: VLCStyle.border
        border.color: control.Theme.border

        Widgets.RoundedRectangleShadow {
            yOffset: VLCStyle.dp(24, VLCStyle.scale)
            blurRadius: VLCStyle.dp(64, VLCStyle.scale)

            color: Qt.rgba(0, 0, 0, 0.24)
        }
    }

    header: ColumnLayout {
        visible: control.title.length > 0 || control.warning

        spacing: VLCStyle.margin_xsmall

        Widgets.IconLabel {
            Layout.topMargin: VLCStyle.margin_large
            Layout.leftMargin: VLCStyle.margin_large
            Layout.bottomMargin: titleLabel.visible ? -VLCStyle.margin_normal : 0

            visible: control.warning

            text: VLCIcons.warning

            color: control.Theme.fg.neutral

            font.pixelSize: VLCStyle.icon_normal
        }

        T.Label {
            id: titleLabel

            Layout.fillWidth: true
            Layout.topMargin: VLCStyle.margin_large
            Layout.leftMargin: VLCStyle.margin_large
            Layout.rightMargin: VLCStyle.margin_large

            visible: text.length > 0

            text: control.title
            textFormat: Text.PlainText

            horizontalAlignment: Text.AlignLeft

            wrapMode: Text.Wrap

            font.pixelSize: VLCStyle.fontSize_xxlarge
            font.weight: Font.DemiBold

            color: control.Theme.fg.primary

            Accessible.role: Accessible.Heading
        }
    }

    exit: Transition {
        OpacityAnimator { from: 1.0; to: 0.0; duration: VLCStyle.duration_short; easing.type: Easing.InCubic }
    }
    enter: Transition {
        OpacityAnimator { from: 0.0; to: 1.0; duration: VLCStyle.duration_long; easing.type: Easing.OutCubic }
    }
}
