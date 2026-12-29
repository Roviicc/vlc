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
import VLC.Dialogs
import VLC.Style
import VLC.Util
import VLC.Widgets as Widgets

// What went wrong, or what was just done and how to undo it
T.Control {
    id: root

    property real maximumWidth: Number.MAX_VALUE

    readonly property bool _error: Toaster.type === Toaster.Error

    // keep the content while the message disappears
    property string _title
    property string _text

    function _update() {
        if (!Toaster.active)
            return

        _title = Toaster.title
        _text = Toaster.text
    }

    implicitWidth: Math.min(VLCStyle.dp(480, VLCStyle.scale), maximumWidth)
    implicitHeight: implicitContentHeight + topPadding + bottomPadding

    padding: VLCStyle.margin_small
    leftPadding: LayoutMirroring.enabled ? VLCStyle.margin_xsmall : VLCStyle.margin_normal
    rightPadding: LayoutMirroring.enabled ? VLCStyle.margin_normal : VLCStyle.margin_xsmall

    enabled: Toaster.active
    visible: opacity > 0.0
    opacity: Toaster.active ? 1.0 : 0.0

    hoverEnabled: true

    Theme.colorSet: Theme.Window

    Accessible.role: Accessible.AlertMessage
    Accessible.name: _text ? (_title + ". " + _text) : _title

    Component.onCompleted: _update()

    onHoveredChanged: Toaster.hold(hovered || activeFocus)
    onActiveFocusChanged: Toaster.hold(hovered || activeFocus)

    Connections {
        target: Toaster

        function onChanged() {
            root._update()

            if (Toaster.active && (root.hovered || root.activeFocus))
                Toaster.hold(true)
        }
    }

    Behavior on opacity {
        NumberAnimation {
            duration: Toaster.active ? VLCStyle.duration_long : VLCStyle.duration_short
            easing.type: Toaster.active ? Easing.OutCubic : Easing.InCubic
        }
    }

    transform: Translate {
        y: Toaster.active ? 0 : VLCStyle.margin_xsmall

        Behavior on y {
            NumberAnimation {
                duration: Toaster.active ? VLCStyle.duration_long : VLCStyle.duration_short
                easing.type: Toaster.active ? Easing.OutCubic : Easing.InCubic
            }
        }
    }

    background: Widgets.PopupCard { }

    contentItem: GridLayout {
        id: row

        // the action goes under a text that would be squeezed next to it
        readonly property bool _wrap: actionBtn.visible
                                      && root._text
                                      && (root.width < VLCStyle.dp(400, VLCStyle.scale))

        columnSpacing: VLCStyle.margin_small
        rowSpacing: 0

        Widgets.IconLabel {
            Layout.row: 0
            Layout.column: 0
            Layout.alignment: Qt.AlignVCenter

            font.pixelSize: VLCStyle.icon_toolbar

            text: {
                switch (Toaster.type) {
                case Toaster.Success:
                    return VLCIcons.success
                case Toaster.Error:
                    return VLCIcons.error
                default:
                    return VLCIcons.info
                }
            }

            color: {
                switch (Toaster.type) {
                case Toaster.Success:
                    return root.Theme.fg.positive
                case Toaster.Error:
                    return root.Theme.fg.negative
                default:
                    return root.Theme.fg.primary
                }
            }
        }

        ColumnLayout {
            Layout.row: 0
            Layout.column: 1
            Layout.columnSpan: row._wrap ? 2 : 1
            Layout.fillWidth: true

            spacing: 0

            Widgets.ListLabel {
                Layout.fillWidth: true

                text: root._title
                textFormat: Text.PlainText

                wrapMode: Text.Wrap
                maximumLineCount: 2

                color: root.Theme.fg.primary
            }

            Widgets.CaptionLabel {
                Layout.fillWidth: true

                visible: text.length > 0

                text: root._text
                textFormat: Text.PlainText

                // the names of files have no spaces
                wrapMode: Text.Wrap
                maximumLineCount: 4
                elide: Text.ElideRight

                color: root.Theme.fg.secondary
            }
        }

        Widgets.TextToolButton {
            id: actionBtn

            Layout.row: row._wrap ? 1 : 0
            Layout.column: row._wrap ? 1 : 2
            // the text of the button starts under the message
            Layout.leftMargin: row._wrap ? -leftPadding : 0

            visible: Toaster.canUndo || Toaster.hasDetails

            text: Toaster.canUndo ? qsTr("Undo") : qsTr("Show Details")

            color: root.Theme.accent

            Navigation.parentItem: root
            Navigation.rightItem: closeBtn

            onClicked: {
                if (Toaster.canUndo) {
                    Toaster.undo()
                } else {
                    Toaster.dismiss()
                    DialogsProvider.messagesDialog(1)
                }
            }
        }

        Widgets.IconToolButton {
            id: closeBtn

            Layout.row: 0
            Layout.column: 3

            focus: true

            text: VLCIcons.close
            description: qsTr("Dismiss")

            Navigation.parentItem: root
            Navigation.leftItem: actionBtn.visible ? actionBtn : null

            onClicked: Toaster.dismiss()
        }
    }
}
