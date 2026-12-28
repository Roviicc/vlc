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
import QtQuick.Layouts
import QtQml.Models

import VLC.MainInterface
import VLC.Style
import VLC.Widgets as Widgets
import VLC.Player
import VLC.Util

T.Pane {
    id: root

    // Show the controls as a card, otherwise they fill the lower edge of the window
    property bool card: true

    // The controls are above a video, whatever its colors are
    property bool overVideo: false

    property real backgroundOpacity: 1.0

    // A live stream has no end, and there is no way to move in it
    readonly property bool live: Player.isLive

    // How much room is missing, see ControlRepeater
    readonly property int compactLevel: {
        if (width < VLCStyle.dp(560, VLCStyle.scale))
            return 3
        if (width < VLCStyle.dp(700, VLCStyle.scale))
            return 2
        if (width < VLCStyle.dp(840, VLCStyle.scale))
            return 1
        return 0
    }

    implicitWidth: Math.max(implicitBackgroundWidth + leftInset + rightInset,
                            implicitContentWidth + leftPadding + rightPadding)
    implicitHeight: Math.max(implicitBackgroundHeight + bottomInset,
                             implicitContentHeight + topPadding + bottomPadding)

    topPadding: root.card ? VLCStyle.margin_small : VLCStyle.margin_xxsmall
    bottomPadding: root.card ? VLCStyle.dp(14, VLCStyle.scale) : VLCStyle.margin_xxsmall
    leftPadding: root.card ? VLCStyle.margin_xsmall : 0
    rightPadding: root.card ? VLCStyle.margin_xsmall : 0

    property int identifier: -1
    property real sliderHeight: VLCStyle.heightBar_xxsmall
    property real bookmarksHeight: VLCStyle.dp(8, VLCStyle.scale)

    property var menu: undefined

    signal requestLockUnlockAutoHide(bool lock)

    ///incomming signal to request all menu and popup to close
    signal forceUnlock()

    enabled: visible

    Keys.priority: Keys.AfterItem
    Keys.onPressed: (event) => root.Navigation.defaultKeyAction(event)
    Navigation.cancelAction: function() { History.previous(Qt.BacktabFocusReason) }

    Accessible.name: qsTr("Player controls")
    AccessibleCompat.id: "playerControlBar"

    function showChapterMarks() {
        if (contentItem.trackPositionSlider)
            contentItem.trackPositionSlider.showChapterMarks()
    }

    function applyMenu(menu) {
        if (root.menu === menu)
            return

        // NOTE: When applying a new menu we hide the previous one.
        if (menu)
            dismiss()

        root.menu = menu
    }

    function dismiss() {
        if (!menu)
            return
        if (menu.hasOwnProperty("dismiss"))
            menu.dismiss()
        else if (menu.hasOwnProperty("close"))
            menu.close()
    }

    Theme.colorSet: Theme.Window

    TextMetrics {
        id: timeTextMetrics
        font.pixelSize: VLCStyle.fontSize_small
        text: {
            // This text metrics is used for both the time and length, as we want them to have the same width.
            // Length might not be reported in some cases, for that reason we should check both and use the bigger one.

            // Some extra space to compensate non-monospaced fonts ("-" takes more space than ":", double "-" for guarantee)
            return (Player.time.isSubHour() && Player.length.isSubHour()) ? "00--00" : "00--00--00"
        }
    }

    background: Rectangle {
        opacity: root.backgroundOpacity

        color: {
            if (!root.card)
                return root.Theme.bg.primary
            return root.overVideo ? VLCStyle.playerPanelColor : root.Theme.bg.secondary
        }

        radius: root.card ? VLCStyle.panel_radius : 0

        border.width: (root.card && !root.overVideo) ? VLCStyle.border : 0
        border.color: root.Theme.border

        Widgets.RoundedRectangleShadow {
            visible: root.card && !root.overVideo

            color: Qt.rgba(0, 0, 0, 0.06)
            blurRadius: VLCStyle.dp(24, VLCStyle.scale)
            yOffset: VLCStyle.dp(8, VLCStyle.scale)
        }

        // Don't let what is below the card react to the mouse
        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.AllButtons
            cursorShape: undefined
            onWheel: (wheel) => { wheel.accepted = false }
        }
    }

    contentItem: ColumnLayout {
        spacing: root.card ? VLCStyle.dp(6, VLCStyle.scale) : 0

        property alias trackPositionSlider: trackPositionSlider

        property alias mediaRemainingTime: mediaRemainingTime

        property alias playerControlLayout: playerControlLayout

        readonly property list<Item> strayItems: [
            T.Label {
                id: mediaTime

                Layout.preferredWidth: root.live ? implicitWidth : timeTextMetrics.width

                text: {
                    if (root.live)
                        return qsTr("Live")

                    const length = Player.length
                    return Player.time.formatHMS(length.isSubSecond() ? VLCTick.SubSecondFormattedAsMS : 0)
                }
                color: root.Theme.fg.primary
                font: timeTextMetrics.font
                horizontalAlignment: Text.AlignHCenter

                // TODO: Do not use `Binding` when minimum Qt is 6.12:
                Binding {
                    target: mediaTime
                    property: "mutabilityGroup"
                    when: (mediaTime.mutabilityGroup !== undefined)
                    value: (Player.playingState === Player.PLAYING_STATE_PLAYING) ? Item.ModerateMutabilityGroup
                                                                                  : Item.StaticMutabilityGroup
                }
            },
            T.Label {
                id: mediaRemainingTime

                Layout.preferredWidth: timeTextMetrics.width

                visible: !root.live

                readonly property bool showRemainingTime: (MainCtx.showRemainingTime && Player.remainingTime.valid())

                text: showRemainingTime
                      ? "-" + Player.remainingTime.formatHMS()
                      : Player.length.formatHMS()
                color: mediaTime.color
                font: timeTextMetrics.font
                horizontalAlignment: Text.AlignHCenter

                // TODO: Do not use `Binding` when minimum Qt is 6.12:
                Binding {
                    target: mediaRemainingTime
                    property: "mutabilityGroup"
                    when: (mediaRemainingTime.mutabilityGroup !== undefined)
                    value: ((Player.playingState === Player.PLAYING_STATE_PLAYING) &&
                            mediaRemainingTime.showRemainingTime) ? Item.ModerateMutabilityGroup
                                                                  : Item.StaticMutabilityGroup
                }

                TapHandler {
                    onTapped: (eventPoint, button) => {
                        MainCtx.showRemainingTime = !MainCtx.showRemainingTime
                    }
                }

                HoverHandler {
                    id: mediaRemainingTimeHover
                }

                Widgets.ToolTipExt {
                    visible: mediaRemainingTimeHover.hovered && MainCtx.showRemainingTime && Player.rate !== 1
                    delay: VLCStyle.delayToolTipAppear
                    text: {
                        if (!visible)
                            return ""

                        const playbackSpeed = Math.abs(Player.rate)
                        const adjustedRemainingTime = Player.remainingTime.scale(1 / playbackSpeed)
                            ? Player.remainingTime.scale(1 / playbackSpeed)
                            : Player.remainingTime

                        return qsTr("%1 (%2x)")
                            .arg(adjustedRemainingTime.formatHMS())
                            .arg(+Player.rate.toFixed(2))
                    }

                    x: (parent.width - width) / 2
                }
            },
            SliderBar {
                id: trackPositionSlider

                barHeight: root.sliderHeight

                hitMargin: VLCStyle.margin_xsmall

                handleAlwaysVisible: true

                handleColor: root.overVideo ? "white" : Theme.fg.primary
                backgroundColor: root.overVideo ? Qt.rgba(1, 1, 1, 0.3) : Theme.bg.primary

                Accessible.role: Accessible.Slider
                Accessible.name: qsTr("Progress")
                AccessibleCompat.id: "progressSlider"

                Layout.fillWidth: true
                visible: !root.live
                enabled: !root.live
                         && (Player.playingState === Player.PLAYING_STATE_PLAYING || Player.playingState === Player.PLAYING_STATE_PAUSED)

                Navigation.parentItem: root
                Navigation.downItem: playerControlLayout

                activeFocusOnTab: true

                focus: true

                Keys.onPressed: (event) => {
                    Navigation.defaultKeyAction(event)
                }
            },
            Loader {
                id: bookmarksLoader

                parent: root
                active: MainCtx.mediaLibraryAvailable
                source: "qrc:///qt/qml/VLC/MediaLibrary/Bookmarks.qml"

                x: root.leftPadding + trackPositionSlider.x + row2.Layout.leftMargin
                y: root.topPadding + row2.y + row2.height / 2 + VLCStyle.margin_xxsmall
                width: trackPositionSlider.width

                onLoaded: {
                   item.barHeight = Qt.binding(function() { return bookmarksHeight })
                   item.controlBarHovered = Qt.binding(function() { return root.hovered })
                   item.yShift = Qt.binding(function() { return VLCStyle.margin_xsmall })
                }
            }
        ]

        RowLayout {
            id: row2

            // the time always goes from left to right
            LayoutMirroring.enabled: false
            LayoutMirroring.childrenInherit: true

            children: [mediaTime, trackPositionSlider, mediaRemainingTime]

            spacing: VLCStyle.margin_small

            Layout.fillWidth: true
            Layout.fillHeight: false
            Layout.preferredHeight: VLCStyle.dp(20, VLCStyle.scale)
            Layout.leftMargin: VLCStyle.margin_xsmall
            Layout.rightMargin: VLCStyle.margin_xsmall
        }

        PlayerControlLayout {
            id: playerControlLayout

            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.leftMargin: root.card ? 0 : VLCStyle.margin_xsmall
            Layout.rightMargin: Layout.leftMargin

            identifier: root.identifier

            spacing: VLCStyle.margin_xxsmall
            layoutSpacing: (root.compactLevel >= 2) ? VLCStyle.margin_xxsmall : VLCStyle.margin_large

            overVideo: root.overVideo
            prominentPlay: root.card
            compactLevel: root.compactLevel

            implicitHeight: root.card ? VLCStyle.dp(44, VLCStyle.scale)
                                      : VLCStyle.dp(36, VLCStyle.scale)

            visible: !model?.empty ?? false

            Navigation.upItem: trackPositionSlider.enabled ? trackPositionSlider : root.Navigation.upItem

            onRequestLockUnlockAutoHide: (lock) => root.requestLockUnlockAutoHide(lock)

            onMenuOpened: (menu) => root.applyMenu(menu)

            Component.onCompleted: {
                root.forceUnlock.connect(playerControlLayout.forceUnlock)
            }
        }
    }
}
