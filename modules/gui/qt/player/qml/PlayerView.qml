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
import QtQuick.Layouts
import QtQml.Models
import QtQuick.Window
import QtQuick.Templates as T

import VLC.MainInterface
import VLC.Style
import VLC.Widgets as Widgets
import VLC.Playlist
import VLC.Player
import VLC.PlayerControls
import VLC.Dialogs
import VLC.Util

FocusScope {
    id: rootPlayer

    // Properties

    //behave like a Page
    property var pagePrefix: []

    // The menus of the controls are shown above this position
    readonly property int positionSliderY: controlBar.y - VLCStyle.margin_xsmall

    readonly property string coverSource: {
        if (Player.artwork &&
            Player.artwork.toString())
            return Player.artwork
        else if (Player.hasVideoOutput)
            return VLCStyle.noArtVideoCover
        else
            return VLCStyle.noArtAlbumCover
    }

    // The controls are cards above the video
    readonly property bool _overVideo: !MainCtx.pinVideoControls && MainCtx.hasEmbededVideo

    // Space around the cards
    readonly property int _cardMargin: (width < VLCStyle.dp(560, VLCStyle.scale)) ? VLCStyle.margin_xsmall
                                                                                  : VLCStyle.margin_normal

    // Private

    property bool _controlsUnderVideo: (MainCtx.pinVideoControls
                                        &&
                                        (MainCtx.intfMainWindow.visibility !== Window.FullScreen))

    property bool _keyPressed: false

    // Settings

    Accessible.role: Accessible.Client
    Accessible.name: qsTr("Player")
    AccessibleCompat.id: "playerView"

    // Events

    Component.onCompleted: MainCtx.preferHotkeys = Qt.binding(() => !controlBar.menu)
    Component.onDestruction: MainCtx.preferHotkeys = false

    Keys.priority: Keys.AfterItem
    Keys.onPressed: (event) => {
        if (event.accepted)
            return

        _keyPressed = true

        rootPlayer.Navigation.defaultKeyAction(event)

        //unhandled keys are forwarded as hotkeys
        if (!event.accepted || toolbarVisibility.state !== "visible")
            MainCtx.sendHotkey(event.key, event.modifiers);
    }

    Keys.onReleased: (event) => {
        if (event.accepted || _keyPressed === false)
            return

        _keyPressed = false

        rootPlayer.Navigation.defaultKeyReleaseAction(event)
    }

    on_ControlsUnderVideoChanged: {
        lockUnlockAutoHide(_controlsUnderVideo)
    }

    // Functions

    function lockUnlockAutoHide(lock) {
        if (lock) {
            playerToolbarVisibilityFSM.lock()
        } else {
            playerToolbarVisibilityFSM.unlock()
        }
    }

    // Private

    function _onNavigationCancel() {
        if (MainCtx.hasEmbededVideo && !MainCtx.canShowVideoPIP) {
            MainPlaylistController.stop()
        }

        History.previous()
    }

    //we draw both the view and the window here
    // NOTE: We force the night theme when playing a video.
    Theme.palette: (MainCtx.hasEmbededVideo && MainCtx.pinVideoControls === false)
             ? VLCStyle.darkPalette
             : VLCStyle.palette

    Theme.colorSet: Theme.Window

    PlayerToolbarVisibilityFSM {
        id: playerToolbarVisibilityFSM

        onForceUnlock:{
            controlBar.forceUnlock()

            topBar.forceUnlock()
        }
    }

    PlayerPlaylistVisibilityFSM {
        id: playlistVisibility

        onIsPlaylistVisibleChanged: lockUnlockAutoHide(isPlaylistVisible)
    }

    Connections {
        target: MainCtx

        //playlist
        function onHasEmbededVideoChanged() {
            playlistVisibility.updateVideoEmbed()
            playerToolbarVisibilityFSM.updateVideoEmbed()
        }
        function onAskShow() {
            playerToolbarVisibilityFSM.askShow()
        }
    }

    Connections {
        target: MainCtx.playqueuePanel

        //playlist
        function onDockedChanged() {
            playlistVisibility.updatePlaylistDocked()
        }
        function onVisibleChanged() {
            playlistVisibility.updatePlaylistVisible()
        }
    }

    Loader {
        id: playerSpecializationLoader

        objectName: "playerSpecializationLoader"

        anchors {
            left: parent.left
            right: parent.right
            top: (MainCtx.hasEmbededVideo && rootPlayer._controlsUnderVideo) ? topBar.bottom : parent.top
            bottom: (MainCtx.hasEmbededVideo && rootPlayer._controlsUnderVideo) ? controlBar.top : parent.bottom
        }

        sourceComponent: MainCtx.hasEmbededVideo ? videoComponent : audioComponent

        property int cursorShape

        // Have padding here, so that the content (unlike background) does not go behind the top bar or the control bar:
        property real topPadding: (anchors.top === parent.top) ? topBar.reservedHeight : 0
        property real bottomPadding: (anchors.bottom === parent.bottom) ? (rootPlayer.height - controlBar.y) : 0

        component TouchDragHandler : DragHandler {
            id: touchDragHandler

            acceptedDevices: PointerDevice.TouchScreen

            minimumPointCount: 1
            maximumPointCount: 1

            target: null

            dragThreshold: VLCStyle.margin_normal

            property vector2d lastActiveTranslation

            // TODO: Use `createComponent()` and load directly from module instead, since
            //       it is pointless to keep the `QQmlComponent` around for this object.
            readonly property Component wheelToVLCConverterComponent: Component { WheelToVLCConverter { } }

            property WheelToVLCConverter wheelToVLCConverter

            // We synthesize wheel event with pixel delta. It is a to-do to handle
            // touch properly with precision adjustment, like on Android:
            onActiveTranslationChanged: {
                if (active) {
                    console.assert(wheelToVLCConverter)

                    const delta = Qt.point(activeTranslation.x - lastActiveTranslation.x,
                                           activeTranslation.y - lastActiveTranslation.y)

                    // WheelToVLCConverter can not handle sole pixel delta now, so we also
                    // use angle delta. This is similar to wheel events on some platforms:
                    wheelToVLCConverter.customWheelEvent(delta,
                                                         delta,
                                                         Qt.NoButton,
                                                         Qt.NoModifier,
                                                         true)

                    lastActiveTranslation = activeTranslation
                }
            }

            onActiveChanged: {
                if (active) {
                    if (!wheelToVLCConverter) {
                        wheelToVLCConverter = wheelToVLCConverterComponent.createObject(touchDragHandler)
                        wheelToVLCConverter.vlcWheelKey.connect(MainCtx, MainCtx.sendVLCHotkey)
                    }
                } else {
                    lastActiveTranslation = Qt.vector2d(0, 0)
                }
            }
        }

        Component {
            id: videoComponent

            FocusScope {
                // Video

                focus: true

                VideoSurface {
                    id: videoSurface

                    anchors.fill: parent

                    // With regard to `ViewBlockingRectangle`, we
                    // do not need to prevent painting anything
                    // behind because there is already nothing
                    // behind (unlike pip player):
                    renderingEnabled: false

                    videoSurfaceProvider: MainCtx.videoSurfaceProvider

                    visible: MainCtx.hasEmbededVideo

                    focus: true

                    cursorShape: playerSpecializationLoader.cursorShape

                    function onMouseEvent() {
                        //short interval for mouse events
                        if (Player.isInteractive)
                            interactiveAutoHideTimer.restart()
                        else
                            playerToolbarVisibilityFSM.mouseMove();
                    }

                    Component.onCompleted: {
                        mouseMoved.connect(videoSurface.onMouseEvent)
                        mousePressed.connect(videoSurface.onMouseEvent)
                        mouseReleased.connect(videoSurface.onMouseEvent)
                        mouseDblClicked.connect(videoSurface.onMouseEvent)
                    }

                    Binding on cursorShape {
                        when: playerToolbarVisibilityFSM.started
                            && !playerToolbarVisibilityFSM.isVisible
                            && !interactiveAutoHideTimer.running
                        value: Qt.BlankCursor
                    }

                    TouchDragHandler {

                    }
                }
            }
        }

        Component {
            id: audioComponent

            FocusScope {
                id: audioFocusScope
                // Audio

                focus: true

                property real topPadding: playerSpecializationLoader.topPadding
                property real bottomPadding: playerSpecializationLoader.bottomPadding

                // Whether the full lyrics view is active
                readonly property bool lyricsMode: MainCtx.lyricsMode
                readonly property bool lyricsLayoutActive: lyricsMode
                                                        && Player.hasLyrics
                                                        && centerContent.width > VLCStyle.colWidth(6)

                // Reset sync when entering lyrics mode
                onLyricsModeChanged: {
                    if (lyricsMode && lyricsLoader.item)
                        lyricsLoader.item.lyricsSyncToPlayback = true
                }

                Rectangle {
                    anchors.fill: parent
                    color: centerContent.Theme.bg.primary
                }

                MouseArea {
                    id: centerContent

                    Theme.colorSet: Theme.View

                    anchors.fill: parent
                    anchors.topMargin: VLCStyle.margin_xsmall + audioFocusScope.topPadding
                    anchors.bottomMargin: VLCStyle.margin_large + audioFocusScope.bottomPadding
                    // stay next to the Play Queue, unless it takes the whole window
                    anchors.rightMargin: (playlistpopup.visible && (rootPlayer.width - playlistpopup.width) > VLCStyle.dp(360, VLCStyle.scale))
                                         ? (playlistpopup.width + playlistpopup.anchors.rightMargin)
                                         : 0

                    onWheel: (wheel) => {
                        wheel.accepted = true
                        wheelToVlc.qmlWheelEvent(wheel)
                    }

                    TouchDragHandler {
                        wheelToVLCConverter: wheelToVlc
                    }

                    WheelToVLCConverter {
                        id: wheelToVlc

                        onVlcWheelKey: (key) => MainCtx.sendVLCHotkey(key)
                    }

                    // Cover and title, with the lyrics on their right
                    Item {
                        id: centerPanel

                        // What is shown depends on the height only, so that the layout can not loop
                        readonly property bool showButtons: height > VLCStyle.dp(280, VLCStyle.scale)
                        readonly property bool showLyric: height > VLCStyle.dp(400, VLCStyle.scale)
                        readonly property bool largeTitle: (height > VLCStyle.dp(400, VLCStyle.scale)) &&
                                                           (width > VLCStyle.dp(560, VLCStyle.scale))

                        readonly property bool lyricsShown: audioFocusScope.lyricsLayoutActive

                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        anchors.horizontalCenter: parent.horizontalCenter

                        width: Math.min(parent.width - rootPlayer._cardMargin * 2, VLCStyle.dp(1104, VLCStyle.scale))

                        ColumnLayout {
                            id: infoColumn

                            anchors.left: parent.left
                            anchors.verticalCenter: parent.verticalCenter

                            width: centerPanel.lyricsShown ? Math.min(VLCStyle.dp(400, VLCStyle.scale), parent.width * 0.4)
                                                           : parent.width

                            spacing: 0

                            Widgets.ImageExt {
                                id: cover

                                readonly property real _textHeight: titleColumn.implicitHeight + VLCStyle.margin_large

                                readonly property real _size: Math.floor(Math.min(VLCStyle.dp(400, VLCStyle.scale),
                                                                                  infoColumn.width,
                                                                                  centerPanel.height - _textHeight))

                                readonly property real _eDPR: MainCtx.effectiveDevicePixelRatio(Window.window)

                                readonly property url targetSource: VLCAccessImage.uri(rootPlayer.coverSource)

                                Layout.preferredWidth: _size
                                Layout.preferredHeight: _size
                                Layout.alignment: Qt.AlignHCenter

                                visible: _size >= VLCStyle.dp(48, VLCStyle.scale)

                                source: targetSource
                                fillMode: Image.PreserveAspectFit
                                cache: false
                                asynchronous: true

                                radius: VLCStyle.panel_radius

                                sourceSize: Qt.size(VLCStyle.dp(400, VLCStyle.scale) * _eDPR,
                                                    VLCStyle.dp(400, VLCStyle.scale) * _eDPR)

                                onTargetSourceChanged: cover.source = targetSource

                                onStatusChanged: {
                                    if (status === Image.Error)
                                        cover.source = VLCStyle.noArtAlbumCover
                                }

                                Accessible.role: Accessible.Graphic
                                Accessible.name: qsTr("Cover")
                            }

                            ColumnLayout {
                                id: titleColumn

                                Layout.fillWidth: true
                                Layout.topMargin: cover.visible ? VLCStyle.margin_large : 0

                                spacing: VLCStyle.margin_xxsmall

                                Widgets.SubtitleLabel {
                                    Layout.fillWidth: true

                                    text: Player.title

                                    font.pixelSize: centerPanel.largeTitle ? VLCStyle.dp(36, VLCStyle.scale)
                                                                           : VLCStyle.dp(20, VLCStyle.scale)
                                    font.weight: Font.Bold
                                    horizontalAlignment: Text.AlignHCenter

                                    // long titles
                                    wrapMode: Text.Wrap
                                    maximumLineCount: centerPanel.showLyric ? 2 : 1

                                    color: centerContent.Theme.fg.primary
                                }

                                Widgets.SubtitleLabel {
                                    Layout.fillWidth: true

                                    visible: text.length > 0

                                    text: Player.artist

                                    font.pixelSize: VLCStyle.dp(17, VLCStyle.scale)
                                    horizontalAlignment: Text.AlignHCenter

                                    color: centerContent.Theme.accent
                                    Accessible.description: qsTr("artist")
                                }

                                Widgets.MenuLabel {
                                    Layout.fillWidth: true

                                    visible: text.length > 0

                                    text: Player.album

                                    font.weight: Font.Normal
                                    horizontalAlignment: Text.AlignHCenter

                                    color: centerContent.Theme.fg.secondary
                                    Accessible.description: qsTr("album")
                                }

                                Widgets.SubtitleLabel {
                                    id: lyricsLabel

                                    Layout.fillWidth: true
                                    Layout.topMargin: VLCStyle.margin_small
                                    // Pin the height so that the cover does not move when the current lyric
                                    // changes between empty / 1 line / 2 lines.
                                    Layout.preferredHeight: lyricsLabelTextMetrics.height * 2 + VLCStyle.margin_xxxsmall

                                    visible: Player.hasLyrics && !centerPanel.lyricsShown && centerPanel.showLyric

                                    elide: Text.ElideRight

                                    text: Player.currentLyric.text
                                    font.pixelSize: VLCStyle.fontSize_xlarge
                                    font.weight: Font.DemiBold
                                    horizontalAlignment: Text.AlignHCenter
                                    verticalAlignment: Text.AlignVCenter
                                    wrapMode: Text.WordWrap
                                    color: centerContent.Theme.fg.primary

                                    // TODO: Do not use `Binding` when minimum Qt is 6.12:
                                    Binding {
                                        target: lyricsLabel
                                        property: "mutabilityGroup"
                                        when: (lyricsLabel.mutabilityGroup !== undefined)
                                        value: (Player.playingState === Player.PLAYING_STATE_PLAYING) ? Item.ModerateMutabilityGroup
                                                                                                      : Item.StaticMutabilityGroup
                                    }

                                    TextMetrics {
                                        id: lyricsLabelTextMetrics
                                        font: lyricsLabel.font
                                        text: "TEXT"
                                    }

                                    Accessible.role: Accessible.StaticText
                                    Accessible.name: qsTr("Lyrics")
                                    Accessible.description: text
                                }

                                Widgets.NavigableRow {
                                    id: audioControls

                                    Layout.alignment: Qt.AlignHCenter
                                    Layout.topMargin: VLCStyle.margin_normal

                                    visible: Player.videoTracks.count === 0 && centerPanel.showButtons

                                    focus: true
                                    spacing: VLCStyle.margin_xsmall
                                    Navigation.parentItem: rootPlayer
                                    Navigation.upItem: topBar
                                    Navigation.rightItem: syncToPlaybackCheckBox.visible ? syncToPlaybackCheckBox : null
                                    Navigation.downItem: Player.isInteractive ? toggleControlBarButton : controlBar

                                    Widgets.ButtonExt {
                                        text: qsTr("Visualization")
                                        iconTxt: VLCIcons.visualization
                                        onClicked: Player.toggleVisualization()

                                        AccessibleCompat.id: "audioVisualizationButton"
                                    }

                                    Widgets.ButtonExt {
                                        text: qsTr("Lyrics")
                                        iconTxt: VLCIcons.lyrics
                                        visible: Player.hasLyrics

                                        checked: MainCtx.lyricsMode

                                        color: checked ? Theme.accent : Theme.fg.primary

                                        onClicked: MainCtx.lyricsMode = !MainCtx.lyricsMode

                                        Accessible.role: Accessible.Button
                                        Accessible.name: qsTr("Toggle lyrics view")
                                        AccessibleCompat.id: "audioLyricsButton"
                                    }
                                }
                            }
                        }

                        ColumnLayout {
                            id: lyricsColumn

                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter

                            width: parent.width - infoColumn.width - parent.width * 0.13
                            height: Math.min(implicitHeight, parent.height)

                            spacing: VLCStyle.margin_small

                            // stay in place while it fades out
                            visible: opacity > 0.0
                            opacity: centerPanel.lyricsShown ? 1.0 : 0.0

                            Behavior on opacity {
                                NumberAnimation {
                                    duration: VLCStyle.duration_long
                                    easing.type: Easing.OutCubic
                                }
                            }

                            Loader {
                                id: lyricsLoader

                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                Layout.maximumHeight: implicitHeight

                                active: centerPanel.lyricsShown
                                sourceComponent: T.Pane {
                                    // Swallow wheel events so scrolling the lyrics
                                    // does not bubble up to the player and change
                                    // the volume.
                                    wheelEnabled: true

                                    // Expose the inner Flickable's sync flag so the
                                    // Loader's `item.lyricsSyncToPlayback` reaches
                                    // through to LyricsFlickable in both directions.
                                    property alias lyricsSyncToPlayback: lyricsFlickable.lyricsSyncToPlayback

                                    implicitWidth: Math.max(implicitBackgroundWidth + leftInset + rightInset,
                                                            implicitContentWidth + leftPadding + rightPadding)
                                    implicitHeight: Math.max(implicitBackgroundHeight + topInset + bottomInset,
                                                             implicitContentHeight + topPadding + bottomPadding)

                                    contentItem: LyricsFlickable {
                                        id: lyricsFlickable

                                        onPlayerPositionChangeRequested: (time) => {
                                            Player.setTime(time)
                                            lyricsFlickable.lyricsSyncToPlayback = true
                                        }
                                    }
                                }
                            }

                            Widgets.CheckBoxExt {
                                id: syncToPlaybackCheckBox

                                text: qsTr("Sync lyrics to playback")
                                // Use a Binding element rather than an inline binding
                                // so manual clicks (which write `checked` directly)
                                // don't permanently break the source-of-truth link.
                                Binding on checked {
                                    when: lyricsLoader.item
                                    value: lyricsLoader.item ? lyricsLoader.item.lyricsSyncToPlayback : true
                                    restoreMode: Binding.RestoreBindingOrValue
                                }
                                onClicked: {
                                    if (lyricsLoader.item)
                                        lyricsLoader.item.lyricsSyncToPlayback = checked
                                }

                                Accessible.role: Accessible.CheckBox
                                Accessible.name: qsTr("Sync lyrics to playback position")
                                AccessibleCompat.id: "syncToPlaybackCheckBox"

                                Navigation.parentItem: rootPlayer
                                Navigation.upItem: topBar
                                Navigation.leftItem: audioControls
                                Navigation.downItem: Player.isInteractive ? toggleControlBarButton : controlBar
                            }
                        }
                    }

                    Widgets.SubtitleLabel {
                        id: labelVolume

                        anchors.right: parent.right
                        anchors.top: parent.top

                        anchors.rightMargin: VLCStyle.margin_normal
                        anchors.topMargin: VLCStyle.margin_xxsmall

                        visible: false

                        text: qsTr("Volume %1%").arg(Math.round(Player.volume * 100))

                        color: centerContent.Theme.fg.primary

                        font.weight: Font.Normal

                        Connections {
                            target: Player

                            function onVolumeChanged() {
                                animationVolume.restart()
                            }
                        }

                        SequentialAnimation {
                            id: animationVolume

                            PropertyAction { target: labelVolume; property: "visible"; value: true }

                            PauseAnimation { duration: VLCStyle.duration_humanMoment }

                            PropertyAction { target: labelVolume; property: "visible"; value: false }
                        }
                    }

                }
            }
        }
    }

    // Messages such as the volume are shown below the buttons at the top
    Binding {
        target: Player
        property: "coveredTop"

        value: (MainCtx.hasEmbededVideo && topBar.visible)
               ? Math.ceil((topBar.reservedHeight + VLCStyle.margin_xxsmall) * MainCtx.effectiveDevicePixelRatio(rootPlayer.Window.window))
               : 0
    }

    // Subtitles and the title of the video are shown above the controls
    Binding {
        target: Player
        property: "coveredBottom"

        value: (MainCtx.hasEmbededVideo && !rootPlayer._controlsUnderVideo && playerToolbarVisibilityFSM.isVisible)
               ? Math.ceil((rootPlayer.height - controlBar.y + VLCStyle.margin_xxsmall) * MainCtx.effectiveDevicePixelRatio(rootPlayer.Window.window))
               : 0
    }

    FadeControllerStateGroup {
        id: toolbarVisibility
        //initial state value is "", using a binding avoid animation on startup
        Binding on state {
            when: playerToolbarVisibilityFSM.started
            value: (playerToolbarVisibilityFSM.isVisible || rootPlayer._controlsUnderVideo) ? "visible" : "hidden"
        }

        onStateChanged: {
            if (state === "visible")
                controlBar.showChapterMarks()
        }
    }

    TopBar {
        id: topBar

        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right

        z: 1

        topMargin: VLCStyle.applicationVerticalMargin
        sideMargin: VLCStyle.applicationHorizontalMargin

        // NOTE: With pinned controls, the top controls are hidden when switching to
        //       fullScreen.
        visible: toolbarVisibility.fadeVisible &&
            (MainCtx.pinVideoControls === false ||
            MainCtx.intfMainWindow.visibility !== Window.FullScreen)

        opacity: toolbarVisibility.fadeOpacity

        focus: true
        title: Player.title

        pinControls: MainCtx.pinVideoControls
        overVideo: rootPlayer._overVideo

        showCSD: MainCtx.clientSideDecoration && (MainCtx.intfMainWindow.visibility !== Window.FullScreen)
        showToolbar: MainCtx.hasToolbarMenu && (MainCtx.intfMainWindow.visibility !== Window.FullScreen)
        playlistVisible: playlistVisibility.isPlaylistVisible

        plListView: {
            if (playlistpopup.active)
                return playlistpopup.item
            else if (playlistWindowLoader?.status === Loader.Ready)
                return playlistWindowLoader.item.playlistView
            else
                return null
        }

        Navigation.parentItem: rootPlayer
        Navigation.downItem: {
            if (playlistVisibility.isPlaylistVisible)
                return playlistpopup
            if (MainCtx.hasEmbededVideo)
                return playerSpecializationLoader
            if (Player.isInteractive)
                return toggleControlBarButton
            return controlBar
        }

        onTogglePlaylistVisibility: playlistVisibility.togglePlaylistVisibility()

        onRequestLockUnlockAutoHide: (lock) => {
            rootPlayer.lockUnlockAutoHide(lock)
        }

        onBackRequested: {
            if (MainCtx.hasEmbededVideo && !MainCtx.canShowVideoPIP) {
               MainPlaylistController.stop()
            }
            MainCtx.playerView = false
        }

        // TODO: Make TopBar a Control and use background
        Widgets.AcrylicBackground {
            id: topBarAcrylicBg

            z: -1

            anchors.fill: parent

            opacity: {
                if (MainCtx.intfMainWindow.visibility === Window.FullScreen && MainCtx.hasEmbededVideo) {
                    return MainCtx.pinOpacity
                } else {
                    return 1.0
                }
            }

            tintColor: rootPlayer.Theme.bg.primary

            visible: MainCtx.pinVideoControls
        }
    }

    ResumeDialog {
        id: resumeDialog

        anchors.horizontalCenter: parent.horizontalCenter

        y: topBar.reservedHeight + VLCStyle.margin_large

        z: 2

        width: Math.min(implicitWidth, parent.width - rootPlayer._cardMargin * 2)

        Navigation.parentItem: rootPlayer

        onVisibleChanged: rootPlayer.lockUnlockAutoHide(visible)

        onHidden: (hadFocus) => {
            if (hadFocus)
                controlBar.forceActiveFocus()
        }
    }

    RecordingIndicator {
        id: recordingIndicator

        anchors.horizontalCenter: parent.horizontalCenter

        y: {
            // next to the pills of the top bar, or below them when there is not enough width
            if (topBar.visible && (rootPlayer.width < VLCStyle.dp(900, VLCStyle.scale) || MainCtx.pinVideoControls))
                return topBar.reservedHeight + VLCStyle.margin_xsmall
            return rootPlayer._cardMargin + VLCStyle.applicationVerticalMargin
        }

        z: 2
    }

    BufferingIndicator {
        anchors.centerIn: playerSpecializationLoader

        z: 2
    }

    // Space taken by the Play Queue next to the controls
    readonly property real _queueSpace: (playlistpopup.nextToControls && playlistpopup.visible)
                                        ? (playlistpopup.width + playlistpopup.anchors.rightMargin)
                                        : 0

    Loader {
        id: playlistpopup

        // The Play Queue is a card next to the controls, or above them when there is not enough width
        readonly property bool nextToControls: !MainCtx.pinVideoControls
                                               && (rootPlayer.width - implicitWidth) > VLCStyle.dp(640, VLCStyle.scale)

        anchors {
            top: topBar.visible ? topBar.bottom : parent.top
            topMargin: MainCtx.pinVideoControls ? 0 : VLCStyle.margin_xsmall

            right: parent.right
            rightMargin: MainCtx.pinVideoControls ? 0 : (rootPlayer._cardMargin + VLCStyle.applicationHorizontalMargin)

            bottom: parent.bottom
            bottomMargin: {
                if (MainCtx.pinVideoControls)
                    return parent.height - controlBar.y
                if (nextToControls)
                    return rootPlayer._cardMargin + VLCStyle.applicationVerticalMargin
                return parent.height - rootPlayer.positionSliderY
            }
        }

        focus: false

        active: MainCtx.playqueuePanel.docked

        //initial state value is "", using a binding avoid animation on startup
        Binding on state {
            when: playlistVisibility.started
            value: (status === Loader.Ready && playlistVisibility.isPlaylistVisible) ? "expanded" : "retracted"
        }

        Component.onCompleted: {
            Qt.callLater(() => { playlistTransition.enabled = true; })
        }

        states: [
            State {
                name: "expanded"
                PropertyChanges {
                    playlistpopup.width: playlistpopup.implicitWidth
                    playlistpopup.visible: true
                }
           }, State {
                name: "retracted"
                PropertyChanges {
                    playlistpopup.width: 0
                    playlistpopup.visible: false
                }
           }
        ]

        transitions: Transition {
            id: playlistTransition
            enabled: false

            from: "retracted"; to: "expanded";
            reversible: true

            SequentialAnimation {
                PropertyAction { property: "visible" }

                NumberAnimation {
                    property: "width"
                    duration: VLCStyle.duration_long
                    easing.type: Easing.OutCubic
                }
            }
        }

        sourceComponent: PlaylistPane {
            id: playlistView

            property real maximumWidth: Math.max(minimumWidth, (rootPlayer.width + playlistView.rightPadding) / 2 - rootPlayer._cardMargin)

            implicitWidth: Helpers.clamp(MainCtx.playqueuePanel.width
                                 , playlistView.minimumWidth
                                 , playlistView.maximumWidth)
            height: playlistpopup.height

            card: !MainCtx.pinVideoControls
            focus: true

            wheelEnabled: true

            rightPadding: card ? 0 : VLCStyle.applicationHorizontalMargin

            view.fadingEdge.pixelAlignedForDPR: !controlBar.visible

            Navigation.parentItem: rootPlayer
            Navigation.upItem: topBar
            Navigation.downItem: Player.isInteractive ? toggleControlBarButton : controlBar
            Navigation.leftAction: closePlaylist
            Navigation.cancelAction: closePlaylist

            function closePlaylist() {
                playlistVisibility.togglePlaylistVisibility()
                if (audioControls.visible)
                    audioControls.forceActiveFocus()
                else
                    controlBar.forceActiveFocus()
            }

            Widgets.HorizontalResizeHandle {
                id: resizeHandle

                property bool _inhibitMainCtxUpdate: false

                parent: playlistView

                anchors {
                    top: parent.top
                    bottom: parent.bottom
                    left: parent.left
                }

                atRight: false
                currentWidth: playlistpopup.width

                maximumWidth: playlistView.maximumWidth
                minimumWidth: playlistView.minimumWidth

                onRequestedWidthChanged: {
                    if (!_inhibitMainCtxUpdate)
                        MainCtx.playqueuePanel.width = requestedWidth
                }

                Component.onCompleted:  _updateFromMainCtx()

                function _updateFromMainCtx() {
                    if (requestedWidth === MainCtx.playqueuePanel.width)
                        return

                    _inhibitMainCtxUpdate = true
                    requestedWidth = MainCtx.playqueuePanel.width
                    _inhibitMainCtxUpdate = false
                }

                Connections {
                    target: MainCtx.playqueuePanel

                    function onWidthChanged() {
                        resizeHandle._updateFromMainCtx()
                    }
                }
            }
        }
    }

    Dialogs {
        z: 10
        bgContent: rootPlayer

        anchors {
            bottom: controlBar.visible ? controlBar.top : rootPlayer.bottom
            left: parent.left
            right: parent.right

            bottomMargin: (rootPlayer._controlsUnderVideo || !controlBar.visible)
                          ? 0 : VLCStyle.margin_xsmall
        }
    }

    Timer {
        // NavigationBox's visibility depends on this timer
        id: interactiveAutoHideTimer
        running: false
        repeat: false
        interval: 3000
    }

    NavigationBox {
        id: navBox
        visible: Player.isInteractive && navBox.show
                    && (interactiveAutoHideTimer.running
                    || navBox.hovered || !MainCtx.hasEmbededVideo)

        x: {
            const margin = VLCStyle.margin_large + rootPlayer._queueSpace + VLCStyle.applicationHorizontalMargin
            return VLCStyle.isRtl ? margin : (rootPlayer.width - width - margin)
        }
        y: controlBar.y - navBox.height - VLCStyle.margin_normal

        compact: rootPlayer.height < VLCStyle.dp(520, VLCStyle.scale)

        dragXMin: 0
        dragXMax: rootPlayer.width - navBox.width
        dragYMin: 0
        dragYMax: rootPlayer.height - navBox.height

        Drag.onDragStarted: (controlId) => {
            navBox.x = drag.x
            navBox.y = drag.y
        }
    }

    Connections {
        target: MainCtx
        function onNavBoxToggled() { interactiveAutoHideTimer.restart() }
    }

    Connections {
        target: rootPlayer
        function onWidthChanged() {
            if (navBox.x > navBox.dragXMax)
                navBox.x = navBox.dragXMax
        }
        function onHeightChanged() {
            if (navBox.y > navBox.dragYMax)
                navBox.y = navBox.dragYMax
        }
    }

    Widgets.ButtonExt {
        id: toggleControlBarButton
        visible: Player.isInteractive
                 && MainCtx.hasEmbededVideo
                 && !(MainCtx.pinVideoControls && !Player.fullscreen)
                 && (interactiveAutoHideTimer.running === true
                     || toolbarVisibility.state !== "hidden" || toggleControlBarButton.hovered)
        focus: true
        anchors {
            bottom: toolbarVisibility.state === "hidden" ? parent.bottom : controlBar.top
            horizontalCenter: parent.horizontalCenter
        }
        iconSize: VLCStyle.icon_large
        iconTxt: toolbarVisibility.state === "hidden" ? VLCIcons.expand_inverted : VLCIcons.expand

        Navigation.parentItem: rootPlayer
        Navigation.upItem: playlistVisibility.isPlaylistVisible ? playlistpopup : (MainCtx.hasEmbededVideo ? playerSpecializationLoader : topBar)
        Navigation.downItem: controlBar

        onClicked:{
            playerToolbarVisibilityFSM.askShow();
        }
    }

    Widgets.FloatingNotification {
        id: notif

        anchors {
            bottom: controlBar.top
            left: parent.left
            right: parent.right
            margins: VLCStyle.margin_large
        }
    }

    ControlBar {
        id: controlBar

        readonly property real _horizontalMargin: card ? (VLCStyle.applicationHorizontalMargin + rootPlayer._cardMargin) : 0

        readonly property real _availableWidth: rootPlayer.width - _horizontalMargin * 2 - rootPlayer._queueSpace

        card: !MainCtx.pinVideoControls
        overVideo: rootPlayer._overVideo

        width: card ? Math.min(_availableWidth, VLCStyle.dp(1104, VLCStyle.scale)) : rootPlayer.width

        x: card ? (_horizontalMargin + (VLCStyle.isRtl ? rootPlayer._queueSpace : 0) + (_availableWidth - width) / 2) : 0
        y: rootPlayer.height - height
           - (card ? (VLCStyle.applicationVerticalMargin + rootPlayer._cardMargin) : 0)

        opacity: toolbarVisibility.fadeOpacity
        visible: toolbarVisibility.fadeVisible

        hoverEnabled: true

        focus: true

        rightPadding: card ? VLCStyle.margin_xsmall : VLCStyle.applicationHorizontalMargin
        leftPadding: rightPadding
        bottomPadding: card ? VLCStyle.dp(14, VLCStyle.scale)
                            : (VLCStyle.applicationVerticalMargin + VLCStyle.margin_xsmall)

        backgroundOpacity: {
            if (card)
                return 1.0
            else if ((MainCtx.intfMainWindow.visibility === Window.FullScreen) && MainCtx.hasEmbededVideo)
                return MainCtx.pinOpacity
            else if (AcrylicController.enabled)
                return 0.7
            else
                return 1.0
        }

        Navigation.parentItem: rootPlayer
        Navigation.upItem: {
            if (playlistVisibility.isPlaylistVisible)
                return playlistpopup
            if (Player.isInteractive)
                return toggleControlBarButton
            if (!MainCtx.hasEmbededVideo)
                return playerSpecializationLoader
            return topBar
        }

        onRequestLockUnlockAutoHide: (lock) => rootPlayer.lockUnlockAutoHide(lock)

        identifier: (Player.hasVideoOutput) ? PlayerControlbarModel.Videoplayer
                                            : PlayerControlbarModel.Audioplayer

        onHoveredChanged: rootPlayer.lockUnlockAutoHide(hovered)
    }

    QmlAudioContextMenu {
        id: audioContextMenu

        ctx: MainCtx
    }

    TapHandler {
        acceptedButtons: Qt.RightButton
        enabled: !MainCtx.hasEmbededVideo

        onTapped: (eventPoint, button) => {
            if (button & Qt.RightButton) {
                audioContextMenu.popup(eventPoint.globalPosition)
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.BackButton
        propagateComposedEvents: true
        cursorShape: undefined
        onClicked: {
            MainCtx.playerView = false
        }
    }

    //filter key events to keep toolbar
    //visible when user navigates within the control bar
    KeyEventFilter {
    id: filter
    target: MainCtx.intfMainWindow

        Keys.onPressed: (event) => {
            if (Player.isInteractive)
                interactiveAutoHideTimer.restart()
            else
                playerToolbarVisibilityFSM.keyboardMove()
        }
    }
}
