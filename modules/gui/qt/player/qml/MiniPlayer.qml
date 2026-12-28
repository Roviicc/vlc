import QtQuick
import QtQuick.Templates as T
import QtQuick.Layouts

import VLC.MainInterface
import VLC.Player
import VLC.PlayerControls
import VLC.Style
import VLC.Util
import VLC.Widgets as Widgets

// Floating player, shown above the pages while something is played
T.Pane {
    id: root

    // distance to the bottom anchor when the player is shown
    property real shownBottomMargin: VLCStyle.margin_normal

    // only the cover, the title and the main buttons fit
    readonly property bool compact: width < VLCStyle.dp(480, VLCStyle.scale)

    property var menu: undefined

    // incoming signal to request all menu and popup to close
    signal forceUnlock()

    implicitWidth: VLCStyle.dp(768, VLCStyle.scale)
    implicitHeight: VLCStyle.dp(56, VLCStyle.scale)

    leftPadding: compact ? VLCStyle.margin_xsmall : VLCStyle.margin_small
    rightPadding: VLCStyle.margin_small

    Accessible.name: qsTr("Mini player")
    AccessibleCompat.id: "miniplayerControlBar"

    Theme.colorSet: Theme.Window

    visible: (state === "inViewport") || (opacity > 0.0)
    enabled: (state === "inViewport")

    anchors.bottomMargin: (state === "inViewport") ? shownBottomMargin : -height
    opacity: (state === "inViewport") ? 1.0 : 0.0

    state: Player.isStarted ? "inViewport"
                            : "outViewport"

    Component.onCompleted: {
        // no animation if something is already played when the page is loaded
        Qt.callLater(() => {
            marginBehavior.enabled = true
            opacityBehavior.enabled = true
        })
    }

    Behavior on anchors.bottomMargin {
        id: marginBehavior

        enabled: false

        NumberAnimation {
            easing.type: (root.state === "inViewport") ? Easing.OutQuint : Easing.InQuint
            duration: (root.state === "inViewport") ? VLCStyle.duration_enter : VLCStyle.duration_long
        }
    }

    Behavior on opacity {
        id: opacityBehavior

        enabled: false

        NumberAnimation { duration: VLCStyle.duration_long }
    }

    Keys.priority: Keys.AfterItem
    Keys.onPressed: (event) => root.Navigation.defaultKeyAction(event)
    Navigation.cancelAction: function() { History.previous(Qt.BacktabFocusReason) }

    function applyMenu(menu) {
        if (root.menu === menu)
            return

        // NOTE: When applying a new menu we hide the previous one.
        if (menu)
            root.menu?.close?.()

        root.menu = menu
    }

    background: Rectangle {
        color: root.Theme.bg.secondary

        radius: height / 2

        border.width: VLCStyle.border
        border.color: root.Theme.border

        Widgets.RoundedRectangleShadow {
            color: Qt.rgba(0, 0, 0, 0.14)
            blurRadius: VLCStyle.dp(24, VLCStyle.scale)
            yOffset: VLCStyle.dp(8, VLCStyle.scale)
        }

        // Don't let the page below react to the mouse
        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.AllButtons
            cursorShape: undefined
            onWheel: (wheel) => { wheel.accepted = true }
        }
    }

    contentItem: FocusScope {
        focus: true

        PlayerControlLayout {
            id: controls

            anchors.fill: parent

            focus: visible

            visible: !root.compact

            spacing: 0
            layoutSpacing: VLCStyle.margin_xsmall

            identifier: PlayerControlbarModel.Miniplayer

            Navigation.parentItem: root
            Navigation.downItem: slider.enabled ? slider : null

            onMenuOpened: (menu) => root.applyMenu(menu)

            Component.onCompleted: root.forceUnlock.connect(controls.forceUnlock)
        }

        RowLayout {
            id: compactControls

            anchors.fill: parent

            visible: root.compact

            spacing: 0

            ArtworkInfoWidget {
                id: compactArtwork

                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.topMargin: VLCStyle.margin_xsmall
                Layout.bottomMargin: VLCStyle.margin_xsmall

                focus: root.compact

                showTime: false

                Navigation.parentItem: root
                Navigation.rightItem: compactPlay
            }

            PlayButton {
                id: compactPlay

                Layout.alignment: Qt.AlignVCenter

                Navigation.parentItem: root
                Navigation.leftItem: compactArtwork
                Navigation.rightItem: compactNext
            }

            NextButton {
                id: compactNext

                padding: VLCStyle.margin_xsmall

                Layout.alignment: Qt.AlignVCenter

                Navigation.parentItem: root
                Navigation.leftItem: compactPlay
            }
        }
    }

    // Progress, on the lower edge
    SliderBar {
        id: slider

        parent: root

        anchors {
            left: parent.left
            right: parent.right
            bottom: parent.bottom
            leftMargin: root.height / 2
            rightMargin: root.height / 2
        }

        barHeight: VLCStyle.dp(2, VLCStyle.scale)

        // the line is thin, make it easier to reach
        hitMargin: VLCStyle.dp(6, VLCStyle.scale)

        visible: !Player.isLive
        enabled: !Player.isLive
                 && (Player.playingState === Player.PLAYING_STATE_PLAYING || Player.playingState === Player.PLAYING_STATE_PAUSED)

        activeFocusOnTab: true

        Accessible.role: Accessible.Slider
        Accessible.name: qsTr("Progress")
        AccessibleCompat.id: "progressSlider"

        Navigation.parentItem: root
        Navigation.upItem: root.compact ? compactPlay : controls

        Keys.onPressed: (event) => {
            Navigation.defaultKeyAction(event)
        }
    }
}
