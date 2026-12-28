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
import QtQuick.Templates as T

import VLC.MainInterface
import VLC.Player
import VLC.Style
import VLC.Widgets as Widgets
import VLC.Util

// Ask if the playback should restart where it was left off
T.Pane {
    id: resumePanel

    // The main button stands out, unless the page behind has one already
    property bool prominent: true

    // Take the focus and the main keys, unless there is something else to do in the page behind
    property bool modal: true

    readonly property int preferredWidth: VLCStyle.dp(420, VLCStyle.scale)

    implicitWidth: preferredWidth
    implicitHeight: Math.max(implicitBackgroundHeight + topInset + bottomInset,
                             implicitContentHeight + topPadding + bottomPadding)

    padding: VLCStyle.margin_normal

    visible: false
    enabled: visible

    opacity: visible ? 1.0 : 0.0

    Accessible.role: Accessible.Dialog
    Accessible.name: qsTr("Resume dialog")

    signal hidden(bool hadFocus)

    function showResumePanel() {
        resumePanel.visible = true
        if (modal)
            continueBtn.forceActiveFocus()
    }

    function hideResumePanel() {
        if (!resumePanel.visible)
            return

        const hadFocus = resumePanel.activeFocus

        resumePanel.visible = false
        Player.acknowledgeRestoreCallback()
        hidden(hadFocus)
    }

    Behavior on opacity {
        NumberAnimation {
            duration: VLCStyle.duration_long
            easing.type: Easing.OutCubic
        }
    }

    // The question does not make sense anymore after a while
    Timer {
        interval: 30000
        running: resumePanel.visible && Player.playingState === Player.PLAYING_STATE_PLAYING
        onTriggered: resumePanel.hideResumePanel()
    }

    Shortcut {
        sequences: ["Return", "Enter"]
        context: Qt.WindowShortcut
        enabled: resumePanel.modal && resumePanel.visible && !closeBtn.visualFocus
        autoRepeat: false
        onActivated: continueBtn.click()
    }

    Shortcut {
        sequence: "Escape"
        context: Qt.WindowShortcut
        enabled: resumePanel.modal && resumePanel.visible
        autoRepeat: false
        onActivated: resumePanel.hideResumePanel()
    }

    Connections {
        target: Player
        function onCanRestorePlaybackChanged() {
            if (Player.canRestorePlayback)
                resumePanel.showResumePanel()
            else
                resumePanel.hideResumePanel()
        }
    }

    Theme.colorSet: Theme.Window

    Component.onCompleted: {
        if (Player.canRestorePlayback)
            showResumePanel()
    }

    Navigation.cancelAction: function() {
        hideResumePanel()
    }

    background: Widgets.PopupCard { }

    contentItem: ColumnLayout {
        spacing: VLCStyle.margin_normal

        Widgets.MenuLabel {
            Layout.fillWidth: true

            text: qsTr("Do you want to restart the playback where you left off?")

            wrapMode: Text.Wrap

            color: resumePanel.Theme.fg.primary
        }

        RowLayout {
            Layout.alignment: Qt.AlignRight

            spacing: VLCStyle.margin_xsmall

            Widgets.ButtonExt {
                id: closeBtn

                text: qsTr("Dismiss")

                AccessibleCompat.id: "resumeDismissButton"

                Theme.colorSet: resumePanel.prominent ? Theme.ToolButton : Theme.ButtonStandard

                onClicked: resumePanel.hideResumePanel()

                Navigation.parentItem: resumePanel
                Navigation.rightItem: continueBtn
            }

            Widgets.ButtonExt {
                id: continueBtn

                text: qsTr("Continue")
                iconTxt: VLCIcons.play_filled

                AccessibleCompat.id: "resumeContinueButton"

                Theme.colorSet: resumePanel.prominent ? Theme.ButtonAccent : Theme.ButtonStandard

                focus: true
                onClicked: {
                    Player.restorePlaybackPos()
                    resumePanel.hideResumePanel()
                }

                Navigation.parentItem: resumePanel
                Navigation.leftItem: closeBtn
            }
        }
    }
}
