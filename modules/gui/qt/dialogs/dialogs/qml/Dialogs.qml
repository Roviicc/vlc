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
import QtQuick.Layouts
import QtQuick.Templates as T

import VLC.MainInterface
import VLC.Dialogs
import VLC.Widgets as Widgets
import VLC.Util
import VLC.Style

Item {
    id: root

    //---------------------------------------------------------------------------------------------
    // Properties
    //---------------------------------------------------------------------------------------------

    property Item bgContent: null

    // the room taken by the side bar
    property real contentLeftMargin: 0

    // the room taken by the play queue
    property real contentRightMargin: 0

    //---------------------------------------------------------------------------------------------
    // Signal
    //---------------------------------------------------------------------------------------------

    signal restoreFocus();

    //---------------------------------------------------------------------------------------------
    // Events
    //---------------------------------------------------------------------------------------------

    Component.onDestruction: {
        if (questionDialog.dialogId !== null) {
            vlcDialog.dismiss(questionDialog.dialogId)
            questionDialog.dialogId = null
        } if (loginDialog.dialogId !== null) {
            vlcDialog.dismiss(loginDialog.dialogId)
            loginDialog.dialogId = null
        }
    }

    //---------------------------------------------------------------------------------------------
    // Functions
    //---------------------------------------------------------------------------------------------

    function ask(text, acceptCb, rejectCb, buttons) {
        customDialog.ask(text, acceptCb, rejectCb, buttons)
    }

    //---------------------------------------------------------------------------------------------
    // Connections
    //---------------------------------------------------------------------------------------------

    VLCDialog
    {
        id: vlcDialog

        Component.onCompleted: {
            VLCDialogModel.provider = vlcDialog
        }

        Component.onDestruction: {
            // Only clear the provider if we are still the current one.
            if (VLCDialogModel.provider === vlcDialog)
                VLCDialogModel.provider = null
        }

        onLogin: (dialogId, title, text, defaultUsername, askStore) => {
            loginDialog.dialogId = dialogId
            loginDialog.title = title
            loginDialog.text = text
            loginDialog.askStore = askStore
            loginDialog.defaultUsername = defaultUsername
            loginDialog.open()
        }

        onQuestion: (dialogId, title, text, type, cancel, action1, action2) => {
            questionDialog.dialogId = dialogId
            questionDialog.title = title
            questionDialog.text = text
            questionDialog.warning = (type !== VLCDialog.QUESTION_NORMAL)
            questionDialog.cancelTxt = cancel
            questionDialog.action1Txt = action1
            questionDialog.action2Txt = action2
            questionDialog.open()
        }

        onProgress: (dialogId, title, text, indeterminate, position, cancel) => {
            progressDialog.dialogId = dialogId
            progressDialog.title = title
            progressDialog.text = text
            progressDialog.cancelTxt = cancel
            progressDialog.position = position
            progressDialog.interderminate = indeterminate
            progressDialog.open()
        }

        onProgressUpdated: (dialogId, position, text) => {
            if (progressDialog.dialogId !== dialogId) {
                console.warn("progress event on an inexisting dialog")
                return
            }
            progressDialog.text = text
            progressDialog.position = position
        }

        onCancelled: (dialogId) => {
            if (questionDialog.dialogId === dialogId) {
                questionDialog.close()
                questionDialog.dialogId = null
                dismiss(dialogId)
            } else if (loginDialog.dialogId === dialogId)  {
                loginDialog.close()
                loginDialog.dialogId = null
                dismiss(dialogId)
            } else if (progressDialog.dialogId === dialogId) {
                progressDialog.close()
                progressDialog.dialogId = null
                dismiss(dialogId)
            } else {
                dismiss(dialogId)
            }
        }
    }

    //---------------------------------------------------------------------------------------------
    // Childs
    //---------------------------------------------------------------------------------------------

    Toast {
        anchors {
            bottom: parent.bottom
            bottomMargin: VLCStyle.margin_small
        }

        // centered in the page, next to the side bar
        x: Math.round((VLCStyle.isRtl ? root.contentRightMargin : root.contentLeftMargin) + (root.width - root.contentLeftMargin - root.contentRightMargin - width) / 2)
        z: 10

        maximumWidth: root.width - root.contentLeftMargin - root.contentRightMargin - 2 * VLCStyle.margin_small
    }

    ModalDialog {
        id: loginDialog

        //use var here as DialogId is a QGadget and passed by value
        property var dialogId: null
        property string defaultUsername: ""
        property string text: ""
        property bool askStore: false

        onAboutToHide: restoreFocus()
        rootWindow: root.bgContent

        onAboutToShow: {
            username.text = defaultUsername
            password.text = ""
            savePassword.checked = false

            // the name is known already, only the password is left
            if (defaultUsername)
                password.forceActiveFocus()
            else
                username.forceActiveFocus()
        }

        contentItem: ColumnLayout {
            spacing: VLCStyle.margin_normal

            Widgets.MenuLabel {
                Layout.fillWidth: true

                visible: text.length > 0

                text: loginDialog.text
                textFormat: Text.PlainText

                font.weight: Font.Normal

                wrapMode: Text.Wrap

                color: loginDialog.Theme.fg.secondary
            }

            ColumnLayout {
                Layout.fillWidth: true

                spacing: VLCStyle.margin_xxsmall

                Widgets.ListLabel {
                    text: qsTr("User")
                    color: loginDialog.Theme.fg.primary
                }

                Widgets.TextFieldExt {
                    id: username

                    Layout.fillWidth: true

                    focus: true

                    Accessible.name: qsTr("User")

                    onAccepted: password.forceActiveFocus(Qt.TabFocusReason)

                    Navigation.downItem: password
                    Keys.priority: Keys.AfterItem
                    Keys.onPressed: (event) => Navigation.defaultKeyAction(event)
                }
            }

            ColumnLayout {
                Layout.fillWidth: true

                spacing: VLCStyle.margin_xxsmall

                Widgets.ListLabel {
                    text: qsTr("Password")
                    color: loginDialog.Theme.fg.primary
                }

                Widgets.TextFieldExt {
                    id: password

                    Layout.fillWidth: true

                    echoMode: TextInput.Password

                    Accessible.name: qsTr("Password")

                    onAccepted: loginOk.clicked()

                    Navigation.upItem: username
                    Navigation.downItem: savePassword.visible ? savePassword : loginButtons
                    Keys.priority: Keys.AfterItem
                    Keys.onPressed: (event) => Navigation.defaultKeyAction(event)
                }
            }

            Widgets.CheckBoxExt {
                id: savePassword

                // not every service is able to keep it
                visible: loginDialog.askStore

                text: qsTr("Save password")

                Navigation.upItem: password
                Navigation.downItem: loginButtons
                Keys.priority: Keys.AfterItem
                Keys.onPressed: (event) => Navigation.defaultKeyAction(event)
            }
        }

        footer: Item {
            implicitHeight: loginButtons.implicitHeight + VLCStyle.margin_large

            DialogButtons {
                id: loginButtons

                anchors {
                    left: parent.left
                    right: parent.right
                    leftMargin: VLCStyle.margin_large
                    rightMargin: VLCStyle.margin_large
                }

                Widgets.ButtonExt {
                    id: loginCancel

                    text: qsTr("Cancel")

                    Navigation.upItem: savePassword.visible ? savePassword : password
                    Navigation.rightItem: loginOk

                    onClicked: loginDialog.reject()
                }

                Widgets.ActionButtonPrimary {
                    id: loginOk

                    text: qsTr("Ok")
                    focus: true

                    Navigation.upItem: savePassword.visible ? savePassword : password
                    Navigation.leftItem: loginCancel

                    onClicked: loginDialog.accept()
                }
            }
        }

        onAccepted: {
            if (loginDialog.dialogId !== null) {
                vlcDialog.post_login(loginDialog.dialogId, username.text, password.text,
                                     savePassword.visible && savePassword.checked)
                loginDialog.dialogId = null
            }
        }
        onRejected: {
            if (loginDialog.dialogId !== null) {
                vlcDialog.dismiss(loginDialog.dialogId)
                loginDialog.dialogId = null
            }
        }
    }

    ModalDialog {
        id: progressDialog

        property var dialogId: null

        property string text : ""
        property string cancelTxt: ""
        property bool interderminate: false
        property real position: 0.0

        onAboutToHide: restoreFocus()
        rootWindow: root.bgContent

        onRejected: _dismiss()

        function _dismiss() {
            if (dialogId === null)
                return

            vlcDialog.dismiss(dialogId)
            dialogId = null
        }

        contentItem: ColumnLayout {
            spacing: VLCStyle.margin_normal

            Widgets.MenuLabel {
                Layout.fillWidth: true

                text: progressDialog.text
                textFormat: Text.PlainText

                font.weight: Font.Normal

                wrapMode: Text.Wrap

                color: progressDialog.Theme.fg.secondary
            }

            Widgets.ProgressBarExt {
                Layout.fillWidth: true
                Layout.leftMargin: -leftPadding
                Layout.rightMargin: -rightPadding

                background: null

                from: 0.0
                to: 1.0

                indeterminate: progressDialog.interderminate
                value: progressDialog.position
            }
        }

        footer: Item {
            visible: progressDialog.cancelTxt.length > 0

            implicitHeight: progressButtons.implicitHeight + VLCStyle.margin_large

            DialogButtons {
                id: progressButtons

                anchors {
                    left: parent.left
                    right: parent.right
                    leftMargin: VLCStyle.margin_large
                    rightMargin: VLCStyle.margin_large
                }

                focus: true

                Widgets.ButtonExt {
                    focus: true

                    text: progressDialog.cancelTxt

                    onClicked: progressDialog.reject()
                }
            }
        }
    }

    ModalDialog {
        id: questionDialog

        //use var here as DialogId is a QGadget and passed by value
        property var dialogId: null
        property string text: ""
        property string cancelTxt: ""
        property string action1Txt: ""
        property string action2Txt: ""

        rootWindow: root.bgContent

        onAboutToHide: restoreFocus()

        onAboutToShow: questionButtons.forceActiveFocus()

        onRejected: {
            if (dialogId === null)
                return

            vlcDialog.dismiss(dialogId)
            dialogId = null
        }

        contentItem: Widgets.MenuLabel {
            text: questionDialog.text
            textFormat: Text.PlainText

            font.weight: Font.Normal

            wrapMode: Text.Wrap

            color: questionDialog.Theme.fg.secondary
        }

        footer: Item {
            implicitHeight: questionButtons.implicitHeight + VLCStyle.margin_large

            DialogButtons {
                id: questionButtons

                anchors {
                    left: parent.left
                    right: parent.right
                    leftMargin: VLCStyle.margin_large
                    rightMargin: VLCStyle.margin_large
                }

                focus: true

                Widgets.ButtonExt {
                    id: action2

                    visible: text !== ""

                    text: questionDialog.action2Txt

                    Navigation.rightItem: action1.visible ? action1 : cancel

                    onClicked: {
                        vlcDialog.post_action2(questionDialog.dialogId)
                        questionDialog.dialogId = null
                        questionDialog.close()
                    }
                }

                Widgets.ButtonExt {
                    id: action1

                    visible: text !== ""

                    text: questionDialog.action1Txt

                    // with a warning, the safe answer is the main one
                    Theme.colorSet: questionDialog.warning ? Theme.ButtonStandard : Theme.ButtonAccent

                    Navigation.leftItem: action2
                    Navigation.rightItem: cancel

                    onClicked: {
                        vlcDialog.post_action1(questionDialog.dialogId)
                        questionDialog.dialogId = null
                        questionDialog.close()
                    }
                }

                Widgets.ButtonExt {
                    id: cancel

                    focus: true
                    visible: text !== ""

                    text: questionDialog.cancelTxt

                    Theme.colorSet: questionDialog.warning ? Theme.ButtonAccent : Theme.ButtonStandard

                    Navigation.leftItem: action1.visible ? action1 : action2

                    onClicked: questionDialog.reject()
                }
            }
        }
    }

    CustomDialog {
        id: customDialog
        rootWindow: root.bgContent
        onAboutToHide: restoreFocus()
    }

    Loader {
        id: toolbarEditorDialogLoader
        active: false
        source: "qrc:///qt/qml/VLC/Dialogs/ToolbarEditorDialog.qml"

        Connections {
            target: DialogsProvider

            function onShowToolbarEditorDialog() {
                toolbarEditorDialogLoader.active = true
                toolbarEditorDialogLoader.item.open()
            }
        }
    }
}
