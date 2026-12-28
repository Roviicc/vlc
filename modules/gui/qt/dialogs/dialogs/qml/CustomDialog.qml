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
import QtQuick.Layouts

import VLC.MainInterface
import VLC.Style
import VLC.Widgets as Widgets

ModalDialog {
    id: root

    property string text

    property alias cancelTxt: cancelBtn.text
    property alias okTxt: okBtn.text

    property var _acceptCb: undefined
    property var _rejectCb: undefined

    function ask(text, acceptCb, rejectCb, buttons) {
        //TODO: use a Promise here when dropping support of Qt 5.11
        let okTxt = qsTr("OK")
        let cancelTxt = qsTr("Cancel")
        if (buttons) {
            if (buttons.cancel) {
                cancelTxt = buttons.cancel
            }
            if (buttons.ok) {
                okTxt = buttons.ok
            }
        }
        root.cancelTxt = cancelTxt
        root.okTxt = okTxt
        root.text = text
        root._acceptCb = acceptCb
        root._rejectCb = rejectCb
        root.open()
    }

    onAccepted: {
        if (_acceptCb)
            _acceptCb()
    }

    onRejected: {
        if (_rejectCb)
            _rejectCb()
    }

    contentItem: Widgets.MenuLabel {
        text: root.text
        textFormat: Text.PlainText

        font.weight: Font.Normal

        wrapMode: Text.Wrap

        color: root.Theme.fg.secondary
    }

    footer: Item {
        implicitHeight: buttons.implicitHeight + VLCStyle.margin_large

        DialogButtons {
            id: buttons

            anchors {
                left: parent.left
                right: parent.right
                leftMargin: VLCStyle.margin_large
                rightMargin: VLCStyle.margin_large
            }

            focus: true

            Widgets.ButtonExt {
                id: cancelBtn

                focus: true
                visible: cancelBtn.text !== ""

                onClicked: root.reject()

                Navigation.rightItem: okBtn
            }

            Widgets.ActionButtonPrimary {
                id: okBtn

                visible: okBtn.text !== ""

                onClicked: root.accept()

                Navigation.leftItem: cancelBtn
            }
        }
    }
}
