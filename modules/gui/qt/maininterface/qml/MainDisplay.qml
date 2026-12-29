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

import VLC.Style
import VLC.MainInterface
import VLC.Widgets as Widgets
import VLC.Playlist
import VLC.Player

import VLC.Util
import VLC.Dialogs

FocusScope {
    id: g_mainDisplay

    focus: true

    Accessible.role: Accessible.Pane
    Accessible.name: qsTr("Main display")
    AccessibleCompat.id: "mainDisplay"

    // Properties

    property bool hasMiniPlayer: miniPlayer.visible

    // NOTE: The content of the main view must be able to scroll above the floating mini player,
    //       and above the update pane.
    readonly property real displayMargin: height - Math.min(loaderUpdatePane.y,
                                                            miniPlayer.y - (hasMiniPlayer ? VLCStyle.margin_xsmall : 0))

    //MainDisplay behave as a PageLoader
    property alias pagePrefix: stackView.pagePrefix

    // The menus of the mini player are shown above this position
    readonly property int positionSliderY: miniPlayer.y - VLCStyle.margin_xsmall

    property bool _showMiniPlayer: false

    property bool _showCSD: MainCtx.clientSideDecoration
        && !(MainCtx.intfMainWindow.visibility === Window.FullScreen)

    // behind the sidebar
    Rectangle {
        anchors.left: parent.left

        width: g_mainDisplay.sidebarWidth
        height: g_mainDisplay.height

        visible: width > 0

        color: g_mainDisplay.Theme.bg.primary
    }

    // space taken by the sidebar on the left of the page, null when it is displayed above the page
    readonly property real sidebarWidth: VLCStyle.isSidebarOverlay ? 0
                                                                   : Math.max(0, (VLCStyle.isRtl ? (width - sidebar.x) : (sidebar.x + sidebar.width))
                                                                              + VLCStyle.margin_xsmall)

    // functions

    //MainDisplay behave as a PageLoader
    function loadView(path, properties, focusReason) {
        const found = stackView.loadView(path, properties, focusReason)
        if (!found)
            return

        if (Player.hasVideoOutput && MainCtx.hasEmbededVideo)
            _showMiniPlayer = true
    }

    function loadCurrentHistoryView(focusReason) {
        loadView(History.viewPath, History.viewProp, focusReason)
        contextSaver.restore(History.viewPath)
    }

    Component.onCompleted: {
        if (MainCtx.canShowVideoPIP) {
            pipPlayerComponent.createObject(this)
        } else {
            if (MainCtx.hasEmbededVideo)
                MainPlaylistController.stop()
        }

        if (History.previousEmpty) {
            History.update(["home"])
        }
        loadCurrentHistoryView(Qt.OtherFocusReason)
    }

    Navigation.cancelAction: function() {
        History.previous(Qt.BacktabFocusReason)
    }

    // show the filter of the current page, returns false if the page doesn't have one
    function _showPageFilter() {
        for (let item = stackView.currentItem; item; item = item.currentItem ?? null) {
            if (item.search?.available) {
                item.search.askShow()
                return true
            }
        }
        return false
    }

    // search in the whole media library, returns false if there is no media library
    function _showGlobalSearch() {
        // the search field itself isn't visible when the sidebar is hidden
        if (!MainCtx.mediaLibraryAvailable)
            return false

        pannelVisiblity.setNavigationVisible(true)
        sidebar.search.forceActiveFocus(Qt.ShortcutFocusReason)
        sidebar.search.selectAll()
        return true
    }

    Keys.onPressed: (event) => {
        if (KeyHelper.matchGlobalSearch(event)) {
            event.accepted = _showGlobalSearch() || _showPageFilter()
        } else if (KeyHelper.matchSearch(event)) {
            event.accepted = _showPageFilter() || _showGlobalSearch()
        }
        //unhandled keys are forwarded as hotkeys
        if (!event.accepted)
            MainCtx.sendHotkey(event.key, event.modifiers);
    }

    readonly property var pageModel: [
        {
            name: "home",
            url: MainCtx.mediaLibraryAvailable ?
                 "qrc:///qt/qml/VLC/MediaLibrary/HomeDisplay.qml" :
                 "qrc:///qt/qml/VLC/MainInterface/NoMedialibHome.qml"
        }, {
            name: "video",
            url: "qrc:///qt/qml/VLC/MediaLibrary/VideoDisplay.qml"
        }, {
            name: "music",
            url: "qrc:///qt/qml/VLC/MediaLibrary/MusicDisplay.qml"
        }, {
            name: "playlists",
            url: "qrc:///qt/qml/VLC/MediaLibrary/PlaylistsDisplay.qml"
        }, {
            name: "search",
            url: "qrc:///qt/qml/VLC/MediaLibrary/SearchDisplay.qml"
        }, {
            name: "network",
            url: "qrc:///qt/qml/VLC/Network/BrowseDisplay.qml"
        }, {
            name: "discover",
            url: "qrc:///qt/qml/VLC/Network/DiscoverDisplay.qml"
        }, {
            name: "mlsettings",
            url: "qrc:///qt/qml/VLC/MediaLibrary/MLFoldersSettings.qml"
        }
    ]

    PinchHandler {
        id: interfaceScalePinchHandler

        acceptedDevices: PointerDevice.TouchScreen | PointerDevice.TouchPad

        minimumPointCount: 2
        maximumPointCount: 2

        target: null

        // Default in QPlatformTheme::defaultThemeHint is 10
        dragThreshold: ((Application.styleHints?.startDragDistance ?? 10) * 4)

        property double accumulatedDelta: 0.0

        function adjustScaleFactor() {
            // We don't want too fine change, since changing it requires reloading
            // all images from disk:
            if (accumulatedDelta >= 0.5) {
                MainCtx.setIntfUserScaleFactor(+((MainCtx.getIntfUserScaleFactor() * accumulatedDelta).toFixed(2)))
                accumulatedDelta = 0.0
            }
        }

        scaleAxis.onActiveValueChanged: (delta) => {
            if (delta < 0.25)
                return

            accumulatedDelta += delta

            // Naive compression:
            Qt.callLater(interfaceScalePinchHandler.adjustScaleFactor)
        }

        onActiveChanged: {
            if (!active) {
                accumulatedDelta = 0.0
            }
        }
    }

    ModelSortSettingHandler {
        id: contextSaver
    }

    Connections {
        target: MainCtx.sort

        function onCriteriaChanged(criteria) {
            contextSaver.save(History.viewPath)
        }

        function onOrderChanged(order) {
            contextSaver.save(History.viewPath)
        }
    }

    Connections {
        target: History
        function onNavigate(focusReason) {
            loadCurrentHistoryView(focusReason)
        }
    }

    Theme.palette: VLCStyle.palette
    Theme.colorSet: Theme.View

    Loader {
        id: voronoiSnowLoader

        z: 3.5
        source: "qrc:///qt/qml/VLC/Widgets/VoronoiSnow.qml"
        anchors.fill: parent
        active: false

        function toggleActive() {
            voronoiSnowLoader.active = !voronoiSnowLoader.active
        }

        Component.onCompleted: {
            if (MainCtx.useXmasCone()) {
                MainCtx.kc_pressed.connect(voronoiSnowLoader.toggleActive)
            }
        }
    }

    LocalTopbar {
        id: localTopbar
        z: 5

        anchors {
            top: parent.top
            left: parent.left
            leftMargin: g_mainDisplay.sidebarWidth
            right: parent.right
        }

        leftPadding: (g_mainDisplay.sidebarWidth > 0) ? 0 : VLCStyle.applicationHorizontalMargin
        rightPadding: VLCStyle.applicationHorizontalMargin
        topPadding: VLCStyle.applicationVerticalMargin

        plListView: {
            if (playlistLoader.active)
                return playlistLoader.item
            else if (playlistWindowLoader.status === Loader.Ready)
                return playlistWindowLoader.item.playlistView
            else
                return null
        }

        navigationVisible: g_mainDisplay.sidebarWidth > 0
        playqueueVisible: pannelVisiblity.showPlayqueue

        Navigation.parentItem: g_mainDisplay
        Navigation.leftItem: sidebar
        Navigation.downItem: mainRow

        onToggleNavigationVisibility: pannelVisiblity.toggleNavigationVisibility()
        onTogglePlayqueueVisibility:  pannelVisiblity.togglePlayqueueVisibility()
    }

    FocusScope {
        id: mainRow

        focus: true

        anchors {
            top: localTopbar.bottom
            right: parent.right
            left: parent.left
            leftMargin: g_mainDisplay.sidebarWidth
            bottom: parent.bottom
        }

        z: 0

        Navigation.parentItem: g_mainDisplay

        Rectangle {
            id: stackViewParent

            // Having a rectangle here is beneficial, because if the background
            // is transparent we would lose subpixel font rendering support.

            z: 1

            anchors.fill: parent

            implicitWidth: stackView.implicitWidth
            implicitHeight: stackView.implicitHeight

            color: g_mainDisplay.Theme.bg.primary

            Widgets.PageLoader {
                id: stackView

                focus: true

                anchors.fill: parent
                anchors.rightMargin: (playlistLoader.shown && !VLCStyle.isScreenSmall)
                                     ? playlistLoader.width
                                     : 0
                anchors.bottomMargin: g_mainDisplay.displayMargin

                pageModel: g_mainDisplay.pageModel

                leftPadding: (g_mainDisplay.sidebarWidth > 0) ? 0 : VLCStyle.applicationHorizontalMargin

                rightPadding: playlistLoader.shown ? 0 : VLCStyle.applicationHorizontalMargin

                onCurrentItemChanged: {
                    if (currentItem) {
                        {
                            // Main pages need to compensate for the mini player:

                            if (currentItem.displayMarginEnd !== undefined)
                                currentItem.displayMarginEnd = Qt.binding(() => { return g_mainDisplay.displayMargin })

                            if (currentItem.enableEndFade !== undefined)
                                currentItem.enableEndFade = Qt.binding(() => { return (g_mainDisplay.hasMiniPlayer === false) })
                        }
                    }
                }

                Navigation.parentItem: g_mainDisplay
                Navigation.upItem: localTopbar
                Navigation.rightItem: playlistLoader
                Navigation.leftItem: sidebar
                Navigation.downItem: miniPlayer
            }
        }

        MouseArea {
            id: smallScreenOverlay

            // overlay for smallscreens
            z: 2

            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right

            anchors.bottom: parent.bottom

            visible: VLCStyle.isScreenSmall && playlistLoader.shown

            hoverEnabled: true
            onClicked:  pannelVisiblity.hideVisiblePanels()

            // Capture WheelEvents before they reach stackView
            onWheel: (wheel) => {
                wheel.accepted = true
            }

            Rectangle {
                anchors.fill: parent
                anchors.rightMargin: playlistLoader.shown ? playlistLoader.width : 0.0

                color: "black"
                opacity: 0.4
            }
        }

        Loader {
            id: playlistLoader

            z: 3
            anchors {
                top: parent.top
                right: parent.right
            }

            width: 0

            visible: false
            // the mini player is next to the play queue when there is enough room, otherwise it is below
            height: parent.height - (VLCStyle.isScreenSmall ? g_mainDisplay.displayMargin : 0)

            active: MainCtx.playqueuePanel.docked

            state: ((status === Loader.Ready) && pannelVisiblity.showPlayqueue) ? "expanded" : ""

            readonly property bool shown: (status === Loader.Ready) && item.visible

            onVisibleChanged: {
                if (!visible) {
                    stackView.focus = true
                }
            }

            Component.onCompleted: {
                Qt.callLater(() => { playlistTransition.enabled = true; })
            }

            states: State {
                name: "expanded"
                PropertyChanges {
                    playlistLoader.width: playlistLoader.implicitWidth
                    playlistLoader.visible: true
                }
            }

            transitions: Transition {
                id: playlistTransition
                enabled: false

                from: ""; to: "expanded";
                reversible: true

                SequentialAnimation {
                    PropertyAction { property: "visible" }

                    NumberAnimation {
                        property: "width"
                        duration: VLCStyle.duration_short
                        easing.type: Easing.InOutSine
                    }
                }
            }

            sourceComponent: PlaylistPane {
                id: playlist

                property int maximumWidth: Math.max(minimumWidth, (g_mainDisplay.width + playqueueResizeHandle.width)
                                                    / (pannelVisiblity.showNavigation ? 3 : 2))

                implicitWidth: Math.round(Helpers.clamp(MainCtx.playqueuePanel.width, minimumWidth, maximumWidth))

                focus: true

                rightInset: VLCStyle.applicationHorizontalMargin + VLCStyle.margin_xsmall
                bottomInset: VLCStyle.isScreenSmall ? 0 : (VLCStyle.applicationVerticalMargin + VLCStyle.margin_xsmall)

                rightPadding: rightInset + VLCStyle.border
                leftPadding: VLCStyle.border
                bottomPadding: bottomInset + VLCStyle.margin_xsmall

                closable: true
                onCloseRequested: Navigation.cancelAction()

                view.fadingEdge.pixelAlignedForDPR: true

                Navigation.parentItem: g_mainDisplay
                Navigation.upItem: localTopbar
                Navigation.downItem: miniPlayer
                Navigation.leftItem: stackView.currentItem

                Navigation.cancelAction: function() {
                    MainCtx.playqueuePanel.visible = false
                    stackView.forceActiveFocus()
                }

                PaneResizeHandle {
                    id: playqueueResizeHandle

                    parent: playlist
                    target: playlist

                    minimumWidth: playlist.minimumWidth
                    maximumWidth: playlist.maximumWidth

                    panelObject: MainCtx.playqueuePanel
                    atRight: false

                    anchors {
                        top: parent.top
                        bottom: parent.bottom
                        left: parent.left
                    }
                }
            }
        }
    }

    MouseArea {
        id: sidebarOverlay

        // darkens the page when the sidebar is displayed above it
        z: 7

        anchors.fill: parent

        visible: opacity > 0.0
        enabled: sidebar.overlay && pannelVisiblity.showNavigation

        opacity: enabled ? 1.0 : 0.0

        hoverEnabled: true

        onClicked: pannelVisiblity.setNavigationVisible(false)

        onWheel: (wheel) => {
            wheel.accepted = true
        }

        Behavior on opacity {
            NumberAnimation { duration: VLCStyle.duration_long }
        }

        Rectangle {
            anchors.fill: parent

            color: "black"
            opacity: 0.4
        }
    }

    SideNavigationPane {
        id: sidebar

        z: 8

        anchors {
            top : parent.top
            bottom: parent.bottom
            topMargin: VLCStyle.applicationVerticalMargin + VLCStyle.margin_xsmall
            bottomMargin: VLCStyle.applicationVerticalMargin + VLCStyle.margin_xsmall
        }

        readonly property real shownMargin: VLCStyle.applicationHorizontalMargin + VLCStyle.margin_xsmall
        readonly property real shownX: VLCStyle.isRtl ? (g_mainDisplay.width - width - shownMargin) : shownMargin
        readonly property real hiddenX: VLCStyle.isRtl ? (g_mainDisplay.width + VLCStyle.margin_xsmall)
                                                       : -(width + VLCStyle.margin_xsmall)

        property int maximumWidth: Math.max(minimumWidth, g_mainDisplay.width / 3)

        x: hiddenX

        width: Math.min(Math.round(Helpers.clamp(MainCtx.navigationPanel.width, minimumWidth, maximumWidth)),
                        g_mainDisplay.width - 2 * shownMargin)

        visible: false

        overlay: VLCStyle.isSidebarOverlay

        onHideRequested: {
            pannelVisiblity.setNavigationVisible(false)
            localTopbar.navigationButton.forceActiveFocus(Qt.OtherFocusReason)
        }

        onResultsRequested: (reason) => {
            if (overlay)
                pannelVisiblity.setNavigationVisible(false)
            stackView.setCurrentItemFocus(reason)
        }

        onItemClicked: (uri) => {
            console.assert(uri)

            if (overlay)
                pannelVisiblity.setNavigationVisible(false)

            // the focus stays in the sidebar, except for the page that is there to write in
            const reason = (uri.join("/") === "discover/url") ? Qt.MouseFocusReason
                                                              : Qt.OtherFocusReason

            if (stackView.isDefaulLoadedForPath([...uri]) || History.exactMatch(History.viewPath, uri)) {
                stackView.positionContentAtBeginning()
                stackView.setCurrentItemFocus(reason)
                return
            }

            History.push(uri, reason)
        }

        Navigation.parentItem: g_mainDisplay
        Navigation.rightItem: mainRow

        Navigation.cancelAction: function() {
            if (overlay) {
                pannelVisiblity.setNavigationVisible(false)
                stackView.forceActiveFocus(Qt.OtherFocusReason)
            } else {
                History.previous(Qt.BacktabFocusReason)
            }
        }

        state: pannelVisiblity.showNavigation ? "shown" : ""

        onVisibleChanged: {
            if (!visible)
                stackView.focus = true
        }

        Component.onCompleted: {
            Qt.callLater(() => { sidebarTransition.enabled = true; })
        }

        states: State {
            name: "shown"
            PropertyChanges {
                sidebar.x: sidebar.shownX
                sidebar.visible: true
            }
        }

        transitions: [
            Transition {
                id: sidebarTransition
                enabled: false

                to: "shown"

                SequentialAnimation {
                    PropertyAction { property: "visible" }

                    NumberAnimation {
                        property: "x"
                        duration: VLCStyle.duration_enter
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: VLCStyle.easing_enter
                    }
                }
            },
            Transition {
                enabled: sidebarTransition.enabled

                to: ""

                SequentialAnimation {
                    NumberAnimation {
                        property: "x"
                        duration: VLCStyle.duration_long
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: VLCStyle.easing_exit
                    }

                    PropertyAction { property: "visible" }
                }
            }
        ]

        PaneResizeHandle {
            id: sidebarResizeHandle

            parent: sidebar
            target: sidebar

            panelObject: MainCtx.navigationPanel
            atRight: true

            resizeHandle.visible: pannelVisiblity.showNavigation && !sidebar.overlay

            minimumWidth: sidebar.minimumWidth
            maximumWidth: sidebar.maximumWidth

            anchors {
                top: parent.top
                bottom: parent.bottom
                right: parent.right
                topMargin: VLCStyle.panel_radius
                bottomMargin: VLCStyle.panel_radius
            }
        }
    }

    Loader {
        id: loaderUpdatePane

        z: 2

        // WARNING: Object name is used from C++ side to acknowledge the modern update pane is loaded,
        //          if C++ side does not get this acknowledgement, the old update dialog is shown as
        //          fallback.
        objectName: "updatePaneLoader"

        anchors.left: parent.left
        anchors.leftMargin: g_mainDisplay.sidebarWidth
        anchors.right: parent.right
        anchors.bottom: parent.bottom

        readonly property bool updateModelIsAvailable: (typeof UpdateModel !== 'undefined')

        active: updateModelIsAvailable && (shouldShow || height > 0.0)

        focus: !!item

        readonly property bool shouldShow: {
            if (!updateModelIsAvailable)
                return false

            if (DialogsProvider.updateDialogVisible)
                return false

            if (UpdateModel.explicitCheck) {
                return (UpdateModel.updateStatus !== UpdateModel.Unchecked)
            } else {
                if (sidebar.loaderUpdateButton.active && !sidebar.loaderUpdateButton.suppressed)
                    return false

                if (UpdateModel.updateStatus === UpdateModel.updateStatusOnAcknowledgment)
                    return false // already dismissed with the same status

                switch (UpdateModel.updateStatus) {
                    case UpdateModel.Unchecked:
                    case UpdateModel.Checking:
                    case UpdateModel.UpToDate:
                        return false
                    default:
                        return true
                }
            }
        }

        // This property can be used to enable/disable the animation:
        property alias toggleAnimation: heightBehavior.enabled

        function dismiss() {
            // This could be also be an assertion:
            if (updateModelIsAvailable) {
                UpdateModel.updateStatusOnAcknowledgment = UpdateModel.updateStatus
                UpdateModel.explicitCheck = undefined // Resets the property
            }

            height = 0.0
        }

        onShouldShowChanged: {
            if (shouldShow)
                height = Qt.binding(() => { return implicitHeight })
        }

        clip: (height < implicitHeight)

        Behavior on height {
            id: heightBehavior

            NumberAnimation {
                easing.type: Easing.InOutSine
                duration: VLCStyle.duration_long
            }
        }

        source: "qrc:///qt/qml/VLC/MainInterface/UpdatePane.qml"

        Navigation.parentItem: g_mainDisplay
        Navigation.upItem: miniPlayer
        Navigation.navigable: (active && height > 0.0)

        onLoaded: {
            item.leftPadding = Qt.binding(function() { return VLCStyle.margin_large + VLCStyle.applicationHorizontalMargin })
            item.rightPadding = Qt.binding(function() { return VLCStyle.margin_large + VLCStyle.applicationHorizontalMargin })
            item.bottomPadding = Qt.binding(function() { return VLCStyle.margin_small + VLCStyle.applicationVerticalMargin })

            item.dismissRequested.connect(loaderUpdatePane, loaderUpdatePane.dismiss)

            // We have height animation here, we don't want animation inside the item in addition to that:
            item.animations = Qt.binding(function() { return !loaderUpdatePane.toggleAnimation })

            item.Navigation.parentItem = loaderUpdatePane

            item.focus = true // Loader itself is a focus scope, so we need this
        }
    }

    //track the visiblity state of the side panels
    //FIXME do we want proper state machine?
    Item {
        id: pannelVisiblity
        property bool showNavigation: false
        property bool showPlayqueue: false

        Component.onCompleted: updatePanels()

        onShowNavigationChanged: {
            if (VLCStyle.isScreenSmall && pannelVisiblity.showPlayqueue && MainCtx.playqueuePanel.docked && pannelVisiblity.showNavigation) {
                pannelVisiblity.showPlayqueue = false
            }
        }

        onShowPlayqueueChanged: {
            if (VLCStyle.isScreenSmall && pannelVisiblity.showPlayqueue && MainCtx.playqueuePanel.docked && pannelVisiblity.showNavigation) {
                pannelVisiblity.showNavigation = false
            }
        }

        function hideVisiblePanels() {
            if (MainCtx.playqueuePanel.docked) {
                pannelVisiblity.showPlayqueue = false
                MainCtx.playqueuePanel.visible = false
            }
        }

        function setNavigationVisible(visible) {
            showNavigation = visible
            // when the sidebar is above the page it is only displayed for a
            // moment, this should not change what the user has chosen
            if (!VLCStyle.isSidebarOverlay)
                MainCtx.navigationPanel.visible = visible
        }

        function toggleNavigationVisibility() {
            setNavigationVisible(!showNavigation)
            if (showNavigation)
                sidebar.forceActiveFocus(Qt.OtherFocusReason)
        }

        function togglePlayqueueVisibility() {
            showPlayqueue = !showPlayqueue
            MainCtx.playqueuePanel.visible = showPlayqueue
        }

        function updatePanels() {
            showNavigation = !VLCStyle.isSidebarOverlay && MainCtx.navigationPanel.visible
            showPlayqueue = MainCtx.playqueuePanel.visible
        }

        Connections {
            target: VLCStyle

            function onIsSidebarOverlayChanged() {
                pannelVisiblity.updatePanels()
            }

            function onIsScreenSmallChanged() {
                pannelVisiblity.updatePanels()
            }
        }

        Connections {
            target: MainCtx.playqueuePanel

            function onVisibleChanged() {
                pannelVisiblity.showPlayqueue = MainCtx.playqueuePanel.visible
            }
        }

        Connections {
            target: MainCtx.navigationPanel

            function onVisibleChanged() {
                if (!VLCStyle.isSidebarOverlay)
                    pannelVisiblity.showNavigation = MainCtx.navigationPanel.visible
            }
        }
    }

    Component {
        id: pipPlayerComponent

        PIPPlayer {
            id: playerPip
            anchors {
                bottom: miniPlayer.visible ? miniPlayer.top : loaderUpdatePane.top
                right: parent.right
                bottomMargin: VLCStyle.margin_normal
                rightMargin: VLCStyle.margin_xxlarge + VLCStyle.applicationHorizontalMargin
                             + ((playlistLoader.shown && !VLCStyle.isScreenSmall) ? playlistLoader.width : 0)
            }

            width: VLCStyle.dp(320, VLCStyle.scale)
            height: VLCStyle.dp(180, VLCStyle.scale)
            z: 4
            visible: g_mainDisplay._showMiniPlayer && MainCtx.hasEmbededVideo
            enabled: g_mainDisplay._showMiniPlayer && MainCtx.hasEmbededVideo

            Binding on visible {
                id: visibleBinding
                when: false
                delayed: true
                value: g_mainDisplay._showMiniPlayer && MainCtx.hasEmbededVideo
            }

            Component.onCompleted: {
                Qt.callLater(() => { visibleBinding.when = true })
            }

            dragXMin: VLCStyle.applicationHorizontalMargin + (VLCStyle.isRtl ? 0 : g_mainDisplay.sidebarWidth)
            dragXMax: g_mainDisplay.width - playerPip.width - VLCStyle.applicationHorizontalMargin
                      - (VLCStyle.isRtl ? g_mainDisplay.sidebarWidth : 0)
            dragYMin: localTopbar.y + localTopbar.height
            dragYMax: g_mainDisplay.height - g_mainDisplay.displayMargin - playerPip.height

            //keep the player visible on resize
            Connections {
                target: g_mainDisplay
                function onWidthChanged() {
                    if (playerPip.x > playerPip.dragXMax)
                        playerPip.x = playerPip.dragXMax
                }
                function onHeightChanged() {
                    if (playerPip.y > playerPip.dragYMax)
                        playerPip.y = playerPip.dragYMax
                }
            }
        }
    }

    Dialogs {
        id: dialogs

        z: 10
        bgContent: g_mainDisplay
        contentLeftMargin: g_mainDisplay.sidebarWidth
        contentRightMargin: (playlistLoader.shown && !VLCStyle.isScreenSmall) ? playlistLoader.width : 0

        anchors {
            bottom: resumeDialog.visible ? resumeDialog.top
                                         : (miniPlayer.visible ? miniPlayer.top : parent.bottom)
            left: parent.left
            right: parent.right
        }
    }

    ResumeDialog {
        id: resumeDialog

        // the page has a main button already
        prominent: false
        modal: false

        z: 11

        anchors {
            bottom: miniPlayer.top
            bottomMargin: VLCStyle.margin_small
            horizontalCenter: miniPlayer.horizontalCenter
        }

        width: Math.min(implicitWidth, miniPlayer.width)

        Navigation.parentItem: g_mainDisplay
        Navigation.upItem: stackView
        Navigation.downItem: miniPlayer

        onHidden: (hadFocus) => {
            if (hadFocus)
                stackView.forceActiveFocus()
        }
    }

    Widgets.FloatingNotification {
        id: notif
        z: 11

        anchors {
            bottom: resumeDialog.visible ? resumeDialog.top : miniPlayer.top
            left: parent.left
            right: parent.right
            margins: VLCStyle.margin_large
            leftMargin: VLCStyle.margin_large + g_mainDisplay.sidebarWidth
        }
    }

    MiniPlayer {
        id: miniPlayer

        // the room of the page, the player is centered in it
        readonly property real areaX: g_mainDisplay.sidebarWidth + (g_mainDisplay.sidebarWidth > 0 ? 0 : VLCStyle.applicationHorizontalMargin)
        readonly property real areaWidth: g_mainDisplay.width - areaX
                                          - ((playlistLoader.shown && !VLCStyle.isScreenSmall) ? playlistLoader.width
                                                                                               : VLCStyle.applicationHorizontalMargin)
        readonly property real areaMargin: VLCStyle.isScreenSmall ? VLCStyle.margin_xsmall : VLCStyle.margin_normal

        x: {
            const pos = Math.round(areaX + (areaWidth - width) / 2)
            return VLCStyle.isRtl ? (g_mainDisplay.width - pos - width) : pos
        }
        width: Math.min(implicitWidth, areaWidth - 2 * areaMargin)

        anchors.bottom: loaderUpdatePane.top
        shownBottomMargin: areaMargin + (loaderUpdatePane.height > 0 ? 0 : VLCStyle.applicationVerticalMargin)

        z: 3

        Navigation.parentItem: g_mainDisplay
        Navigation.upItem: mainRow
        Navigation.downItem: loaderUpdatePane

        onVisibleChanged: {
            if (!visible && miniPlayer.activeFocus)
                stackView.forceActiveFocus()
        }
    }

    // The video that starts takes the place of this page, but not under the hand of the user:
    // the page is needed for the drop, and an open question would be cancelled
    readonly property bool _pageNeeded: MainCtx.dragging || dialogs.asking
    property bool _videoWaits: false

    function _showVideo() {
        if (!Player.hasVideoOutput || !MainCtx.hasEmbededVideo) {
            _videoWaits = false
            return
        }

        _videoWaits = _pageNeeded
        if (!_videoWaits)
            MainCtx.playerView = true
    }

    on_PageNeededChanged: {
        // not at once, the drop or the answer is still being handled
        if (_videoWaits && !_pageNeeded)
            Qt.callLater(_showVideo)
    }

    Connections {
        target: Player
        function onHasVideoOutputChanged() {
            g_mainDisplay._showVideo()

            if (!Player.hasVideoOutput || !MainCtx.hasEmbededVideo)
                _showMiniPlayer = false
        }
    }

    component PaneResizeHandle: Item {
        id: paneResizeHandle
        required property Item target
        required property QtObject panelObject
        property alias atRight: resizeHandle.atRight

        property alias resizeHandle: resizeHandle

        property alias minimumWidth: resizeHandle.minimumWidth
        property alias maximumWidth: resizeHandle.maximumWidth

        implicitWidth: resizeHandle.width

        Widgets.HorizontalResizeHandle {
            id: resizeHandle

            property bool _inhibitMainInterfaceUpdate: false

            anchors {
                top: parent.top
                bottom: parent.bottom
                left: resizeHandle.atRight ? undefined : parent.left
                right: resizeHandle.atRight ? parent.right: undefined
            }

            atRight: false
            currentWidth: target.width

            visible: !VLCStyle.isScreenSmall

            onRequestedWidthChanged: {
                if (!_inhibitMainInterfaceUpdate)
                    paneResizeHandle.panelObject.width = requestedWidth
            }

            Component.onCompleted:  _updateFromMainInterface()

            function _updateFromMainInterface() {
                if (requestedWidth === paneResizeHandle.panelObject.width)
                    return

                _inhibitMainInterfaceUpdate = true
                requestedWidth = paneResizeHandle.panelObject.width
                _inhibitMainInterfaceUpdate = false
            }

            Connections {
                target: paneResizeHandle.panelObject

                function onWidthChanged() {
                    resizeHandle._updateFromMainInterface()
                }
            }
        }
    }

    MouseArea {
        /// handles mouse navigation buttons
        z:9
        anchors.fill: parent
        acceptedButtons: Qt.BackButton
        cursorShape: undefined
        onClicked: History.previous()
    }
}
