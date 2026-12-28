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

    // NOTE: The main view must be above the indexing bar and the mini player.
    property real displayMargin: (height - miniPlayer.y) +
                                 (loaderUpdatePane.active ? loaderUpdatePane.height : 0)

    //MainDisplay behave as a PageLoader
    property alias pagePrefix: stackView.pagePrefix

    readonly property int positionSliderY: {
        var size = miniPlayer.y + miniPlayer.sliderY

        if (MainCtx.pinVideoControls)
            return size - VLCStyle.margin_xxxsmall
        else
            return size
    }

    property bool _showMiniPlayer: false

    property bool _showCSD: MainCtx.clientSideDecoration
        && !(MainCtx.intfMainWindow.visibility === Window.FullScreen)

    // behind the sidebar
    Rectangle {
        width: g_mainDisplay.sidebarWidth
        height: g_mainDisplay.height

        visible: width > 0

        color: g_mainDisplay.Theme.bg.primary
    }

    // space taken by the sidebar on the left of the page, null when it is displayed above the page
    readonly property real sidebarWidth: VLCStyle.isSidebarOverlay ? 0
                                                                   : Math.max(0, sidebar.x + sidebar.width + VLCStyle.margin_xsmall)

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
        if (!sidebar.search.visible)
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

            // This rectangle is used to display the effect in
            // the area of miniplayer background.
            // We can not directly apply the effect on the
            // view because its size is limited and the effect
            // should exceed the size. Also, it is beneficial
            // to have a rectangle here because if the background
            // is transparent we would lose subpixel font rendering
            // support.

            z: 1

            anchors.fill: parent

            implicitWidth: stackView.implicitWidth
            implicitHeight: stackView.implicitHeight

            color: g_mainDisplay.Theme.bg.primary

            layer.enabled: MainCtx.backdropBlurRequested() &&
                           (GraphicsInfo.shaderType === GraphicsInfo.RhiShader) &&
                           (miniPlayer.visible ||
                            !!loaderUpdatePane.item?.visible ||
                            playlistLoader.needExternalBackgroundProvider)

            // Blurring requires to access neighbour pixels, thus the source texture should be bigger than
            // the effect so that the effect have access to the neighbor pixels for the pixels near the
            // border, where the extra size would depend on the blur configuration. When the source is
            // static, this problem is harder to notice, but when the source is not static, such as
            // during scrolling, not considering this causes glitches in the bottom side. `PartialEffect`,
            // since 03b0de26, already provides the effect the whole source texture with a proper sub-rect,
            // so the effect here can sample the top edge neighbour pixels, but for the bottom edge we
            // need to configure the layer:
            readonly property int edgeExtension: 16
            // The layer width is smaller than the item width, this is intentional because we do not want
            // to include the area that playqueue occupies in the layer since it is empty. Note that we
            // still want to do layering here, because even though the layer is smaller than the item
            // size, what we display is covered by the item size. The effect, which needs to cover the
            // item width is going to respect the empty area due to clamp to edge behavior, so we don't
            // need to use background coloring. It is currently a todo to further reduce video memory
            // consumption by covering the effect for only the area of interest, currently the blur
            // effect does not support having an extension area for postprocessing.
            layer.sourceRect: Qt.rect(stackView.x - edgeExtension,
                                      0,
                                      Helpers.alignUpAtScale(stackView.width + (2 * edgeExtension), eDPR),
                                      Helpers.alignUpAtScale(height + edgeExtension, eDPR))

            // Before Qt 6.12, Qt derives the texture size from the ceiled logical size, which does
            // not match the device pixel aligned size above when it is fractional (QTBUG-149373):
            Binding on layer.textureSize {
                when: MainCtx.qtVersion() < MainCtx.qtVersionCheck(6, 12, 0)
                value: Qt.size(Math.round(stackViewParent.layer.sourceRect.width * stackViewParent.eDPR),
                               Math.round(stackViewParent.layer.sourceRect.height * stackViewParent.eDPR))
            }

            property real eDPR: MainCtx.effectiveDevicePixelRatio(Window.window) || 1.0

            Connections {
                target: MainCtx

                function onIntfDevicePixelRatioChanged() {
                    stackViewParent.eDPR = MainCtx.effectiveDevicePixelRatio(stackViewParent.Window.window) || 1.0
                }
            }

            Rectangle {
                // Extension of parent rectangle for edge and device pixel alignment extension.
                anchors.fill: parent
                anchors.margins: -(stackViewParent.edgeExtension + devicePixelAlignmentExtensionSize)

                // Since we align up the layer size to device pixels, we also need to extend here
                // because the background must cover the extension area, which is less than one
                // device pixel. Note that the background extension here does not consume
                // additional video memory.
                readonly property real devicePixelAlignmentExtensionSize: Math.ceil(1.0 / stackViewParent.eDPR)

                visible: stackViewParent.layer.enabled && (height > 0 && width > 0)
                // We can't simply adjust the color because the color might not be opaque,
                // so we use border instead. Note that border is always placed inside the
                // rectangle:
                border.width: -anchors.margins
                border.pixelAligned: false
                border.color: parent.color
                color: "transparent"
            }

            layer.effect: Widgets.PartialEffect {
                id: stackViewParentLayerEffect

                // Setting `height` does not seem to work here. Anchoring the effect is not very nice, but it works:
                anchors.fill: stackViewParent // WARNING: layered item is not necessarily the visual parent of its layer effect.
                anchors.bottomMargin: (stackViewParent.height - stackViewParent.layer.sourceRect.height)
                // Layer width is limited to `stackView` width to save memory, in `PartialEffect` the source visual uses the
                // size of the `PartialEffect` unless `sourceVisualRect` is used, so we define the boundary in `PartialEffect`
                // for the source visual here. The effect rect exceeds the boundaries of `PartialEffect` due to this (see
                // `effectRect`), which is not particularly nice, but there is not much we can do about that here without
                // using `sourceVisualRect`, and saving video memory is considered more important:
                anchors.rightMargin: (stackViewParent.width - stackViewParent.layer.sourceRect.width - stackViewParent.layer.sourceRect.x)
                anchors.leftMargin: stackViewParent.layer.sourceRect.x

                blending: stackViewParent.color.a < (1.0 - Number.EPSILON)

                effectRects: {
                    let ret = []

                    if (miniPlayer.visible || loaderUpdatePane.item?.visible)
                        ret.push(bottomEffectRect)

                    if (playlistLoader.needExternalBackgroundProvider)
                        ret.push(rightEffectRect)

                    return ret
                }

                // For mini player and update pane:
                // Each pass of the blur effect also suffers from the border neighbour pixel issue mentioned
                // above, making all the borders problematic, to a less considerable extent. For that reason,
                // we extend both the top and the bottom edges and use viewport to prevent overdraw:
                readonly property rect bottomEffectRect: Qt.rect(-stackView.x,
                                                                 stackView.height - stackViewParent.edgeExtension,
                                                                 stackViewParent.width + 2 * stackViewParent.edgeExtension,
                                                                 loaderUpdatePane.height + miniPlayer.height + 2 * stackViewParent.edgeExtension)

                // For side playlist pane when screen is small:
                // We don't care edge extension here, since it becomes obvious only when the main view is scrolled (relevant with mini player).
                readonly property rect rightEffectRect: Qt.rect(stackViewParent.edgeExtension +
                                                                playlistLoader.x,
                                                                0.0,
                                                                playlistLoader.width,
                                                                playlistLoader.height)

                // WARNING: We are not using `sourceVisualRect` because it is not trivial to guarantee that
                //          the visual (`ShaderEffect`) scene graph sizing and sub-texturing are synchronized.
                //          This can cause the visual to deviate from 1:1 representation of the texture
                //          momentarily, leading to sizing glitches during initialization and animations.

                // NOTE: This is a `Component`, the effect item is instantiated by `PartialEffect`:
                effect: Widgets.FrostedGlassEffect {
                    id: frostedGlassEffect

                    Theme.palette: VLCStyle.palette
                    Theme.colorSet: Theme.Window

                    backgroundColor: (ready ? "transparent" : stackViewParent.color)
                    tint: Theme.bg.secondary

                    // We only care about edge extension in mini player (by checking if `index` is 0),
                    // since it becomes obvious only when the main view is scrolled:
                    required property int index

                    readonly property bool forBottomArea: (miniPlayer.visible || !!loaderUpdatePane.item?.visible) && (index === 0)

                    // Prevent overdraw (the extension margin should not be painted).
                    // This also saves video memory compared to solely using visual rect.
                    // Note that viewport rect does not cover edge extension in y-axis
                    // but covers edge extension in x-axis because we don't want to
                    // have artifacts with regard to clamp-to-edge texture extension
                    // in x-axis (relevant with delegate background coloring in list
                    // view mode). Since we don't do texture extension in y-axis, we
                    // don't need to cover the edge extension in y-axis, which allows
                    // us to save some video memory (as opposed to `visualRect`).
                    viewportRect: forBottomArea ? Qt.rect(stackView.x,
                                                          stackViewParent.edgeExtension,
                                                          stackView.width + (2 * stackViewParent.edgeExtension),
                                                          height - (2 * stackViewParent.edgeExtension))
                                                : Qt.rect(0.0, 0.0, 0.0, 0.0)

                    visualRect: forBottomArea ? Qt.rect(stackViewParent.edgeExtension,
                                                        viewportRect.y,
                                                        width - (2 * stackViewParent.edgeExtension),
                                                        viewportRect.height)
                                              : Qt.rect(0, 0, 0, 0)
                }
            }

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
                Navigation.downItem: loaderUpdatePane
            }
        }

        MouseArea {
            id: smallScreenOverlay

            // overlay for smallscreens
            z: 2

            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right

            height: parent.height - g_mainDisplay.displayMargin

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
            height: parent.height - g_mainDisplay.displayMargin

            active: MainCtx.playqueuePanel.docked

            state: ((status === Loader.Ready) && pannelVisiblity.showPlayqueue) ? "expanded" : ""

            readonly property bool shown: (status === Loader.Ready) && item.visible

            readonly property bool needExternalBackgroundProvider: (shown && !item?.background?.visible)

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

                leftPadding: playqueueResizeHandle.visualBorder.width
                rightPadding: VLCStyle.applicationHorizontalMargin
                bottomPadding: Math.max(VLCStyle.applicationVerticalMargin - g_mainDisplay.displayMargin, 0)
                topPadding: VLCStyle.layoutTitle_top_padding

                useAcrylic: !VLCStyle.isScreenSmall

                view.fadingEdge.pixelAlignedForDPR: !miniPlayer.visible
                view.fadingEdge.uniformBackdrop: useAcrylic

                // Otherwise `stackViewParent`'s layer effect becomes the background provider
                background.visible: useAcrylic || (!MainCtx.backdropBlurRequested() || (GraphicsInfo.shaderType !== GraphicsInfo.RhiShader))

                Navigation.parentItem: g_mainDisplay
                Navigation.upItem: localTopbar
                Navigation.downItem: loaderUpdatePane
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

        readonly property real shownX: VLCStyle.applicationHorizontalMargin + VLCStyle.margin_xsmall
        readonly property real hiddenX: -(width + VLCStyle.margin_xsmall)

        property int maximumWidth: Math.max(minimumWidth, g_mainDisplay.width / 3)

        x: hiddenX

        width: Math.min(Math.round(Helpers.clamp(MainCtx.navigationPanel.width, minimumWidth, maximumWidth)),
                        g_mainDisplay.width - 2 * shownX)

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

            if (stackView.isDefaulLoadedForPath([...uri]) || History.exactMatch(History.viewPath, uri)) {
                stackView.positionContentAtBeginning()
                return
            }

            History.push(uri)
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
            visualBorder.visible: false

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
        anchors.bottom: miniPlayer.top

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
        Navigation.upItem: mainRow
        Navigation.downItem: miniPlayer
        Navigation.navigable: (active && height > 0.0)

        onLoaded: {
            item.background.visible = Qt.binding(function() { return !stackViewParent.layer.enabled })

            item.leftPadding = Qt.binding(function() { return VLCStyle.margin_large + VLCStyle.applicationHorizontalMargin })
            item.rightPadding = Qt.binding(function() { return VLCStyle.margin_large + VLCStyle.applicationHorizontalMargin })
            item.bottomPadding = Qt.binding(function() { return VLCStyle.margin_small + (miniPlayer.visible ? 0
                                                                                                            : VLCStyle.applicationVerticalMargin) })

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
                bottom: loaderUpdatePane.top
                left: parent.left
                bottomMargin: VLCStyle.margin_normal
                leftMargin: VLCStyle.margin_normal + VLCStyle.applicationHorizontalMargin + g_mainDisplay.sidebarWidth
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

            dragXMin: VLCStyle.applicationHorizontalMargin + g_mainDisplay.sidebarWidth
            dragXMax: g_mainDisplay.width - playerPip.width - VLCStyle.applicationHorizontalMargin
            dragYMin: localTopbar.y + localTopbar.height
            dragYMax: loaderUpdatePane.y - playerPip.height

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
        z: 10
        bgContent: g_mainDisplay

        anchors {
            bottom: miniPlayer.visible ? miniPlayer.top : parent.bottom
            left: parent.left
            right: parent.right
        }
    }

    Widgets.FloatingNotification {
        id: notif
        z: 11

        anchors {
            bottom: miniPlayer.top
            left: parent.left
            right: parent.right
            margins: VLCStyle.margin_large
            leftMargin: VLCStyle.margin_large + g_mainDisplay.sidebarWidth
        }
    }

    MiniPlayer {
        id: miniPlayer

        anchors.left: parent.left
        anchors.leftMargin: g_mainDisplay.sidebarWidth
        anchors.right: parent.right
        anchors.bottom: parent.bottom

        z: 3

        horizontalPadding: VLCStyle.applicationHorizontalMargin
        bottomPadding: VLCStyle.applicationVerticalMargin + VLCStyle.margin_xsmall

        background.visible: !stackViewParent.layer.enabled

        Navigation.parentItem: g_mainDisplay
        Navigation.upItem: loaderUpdatePane

        onVisibleChanged: {
            if (!visible && miniPlayer.activeFocus)
                stackView.forceActiveFocus()
        }
    }

    Connections {
        target: Player
        function onHasVideoOutputChanged() {
            if (Player.hasVideoOutput && MainCtx.hasEmbededVideo) {
                MainCtx.playerView = true
            } else {
                _showMiniPlayer = false;
            }
        }
    }

    component PaneResizeHandle: Item {
        id: paneResizeHandle
        required property Item target
        required property QtObject panelObject
        property alias atRight: resizeHandle.atRight

        property alias visualBorder: visualBorder
        property alias resizeHandle: resizeHandle

        property alias minimumWidth: resizeHandle.minimumWidth
        property alias maximumWidth: resizeHandle.maximumWidth

        implicitWidth: resizeHandle.width

        Rectangle {
            id: visualBorder

            anchors {
                top: parent.top
                bottom: parent.bottom
                left: resizeHandle.atRight ? undefined : parent.left
                right: resizeHandle.atRight ? parent.right: undefined
            }

            width: VLCStyle.border
            color: g_mainDisplay.Theme.separator
        }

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
