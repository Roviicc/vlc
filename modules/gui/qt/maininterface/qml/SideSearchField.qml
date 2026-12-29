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

import VLC.MainInterface
import VLC.Style
import VLC.Util
import VLC.Widgets as Widgets

// Search in the whole media library, the results are displayed in the page "search"
Widgets.TextFieldExt {
    id: root

    signal resultsRequested(int reason)

    readonly property bool _onSearchPage: History.match(History.viewPath, ["search"])

    // true while the field and the history are being synchronised
    property bool _updating: false

    function _apply() {
        applyTimer.stop()

        const pattern = text.trim()
        if (pattern === MainCtx.search.pattern)
            return

        MainCtx.search.pattern = pattern

        if (_onSearchPage) {
            if (pattern.length === 0)
                _leave()
            else
                History.viewProp.pattern = pattern
        } else if (pattern.length > 0) {
            _updating = true
            // loading a page gives it the focus, the user may still be typing
            History.push(["search"], { pattern: pattern }, Qt.OtherFocusReason)
            _updating = false
            root.forceActiveFocus(Qt.OtherFocusReason)
        }
    }

    function _leave() {
        _updating = true
        // go back to the page displayed before the search
        while (_onSearchPage && !History.previousEmpty)
            History.previous(Qt.OtherFocusReason)
        if (_onSearchPage)
            History.push(["home"], Qt.OtherFocusReason)
        _updating = false
        root.forceActiveFocus(Qt.OtherFocusReason)
    }

    // Settings

    implicitHeight: VLCStyle.bannerButton_height

    topPadding: 0
    bottomPadding: 0
    leftPadding: LayoutMirroring.enabled ? _endPadding : _beginningPadding
    rightPadding: LayoutMirroring.enabled ? _beginningPadding : _endPadding

    readonly property real _beginningPadding: VLCStyle.margin_small + VLCStyle.icon_toolbar + VLCStyle.margin_xsmall
    readonly property real _endPadding: VLCStyle.margin_xxsmall + (clearButton.visible ? clearButton.width : keyHint.width)

    radius: VLCStyle.button_radius

    font.pixelSize: VLCStyle.fontSize_large

    selectByMouse: true

    placeholderText: qsTr("Search")

    Accessible.name: qsTr("Search")
    Accessible.searchEdit: true
    AccessibleCompat.id: "globalSearch"

    // Events

    onTextEdited: applyTimer.restart()

    onActiveFocusChanged: {
        // the text must not trigger the hotkeys of the player
        MainCtx.useGlobalShortcuts = !activeFocus
    }

    Timer {
        id: applyTimer

        interval: 200

        onTriggered: root._apply()
    }

    Connections {
        target: History

        function onViewPathChanged() {
            if (root._updating)
                return

            applyTimer.stop()

            // empty the field when the user goes to another page, and
            // fill it again when the user comes back to the results
            const pattern = root._onSearchPage ? (History.viewProp.pattern ?? "") : ""
            root.text = pattern
            MainCtx.search.pattern = pattern
        }
    }

    // Keys

    Navigation.cancelAction: function() {
        if (text.length > 0) {
            clear()
            _apply()
        } else {
            root.resultsRequested(Qt.OtherFocusReason)
        }
    }

    Keys.priority: Keys.AfterItem

    Navigation.downAction: function() {
        if (_onSearchPage)
            root.resultsRequested(Qt.TabFocusReason)
        else
            Navigation.downItem?.forceActiveFocus(Qt.TabFocusReason)
    }

    Keys.onPressed: (event) => {
        if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
            _apply()
            root.resultsRequested(Qt.TabFocusReason)
            event.accepted = true
            return
        }

        //we don't want Navigation.cancelAction to match Backspace
        if (event.matches(StandardKey.Backspace)) {
            event.accepted = true
            return
        }

        Navigation.defaultKeyAction(event)
    }

    Keys.onReleased: (event) => {
        if (event.matches(StandardKey.Backspace)) {
            event.accepted = true
            return
        }

        Navigation.defaultKeyReleaseAction(event)
    }

    // Children

    background: Widgets.AnimatedBackground {
        enabled: root.Theme.initialized

        Theme.colorSet: Theme.TabButton
        Theme.hovered: false

        color: Theme.bg.secondary
        border.color: root.activeFocus ? root.Theme.border : Qt.alpha(root.Theme.border, 0.0)

        radius: root.radius
    }

    Widgets.IconLabel {
        anchors.left: parent.left
        anchors.leftMargin: VLCStyle.margin_small
        anchors.verticalCenter: parent.verticalCenter

        text: VLCIcons.search
        color: root.Theme.fg.primary
        font.pixelSize: VLCStyle.icon_toolbar
    }

    Widgets.LabelExt {
        id: keyHint

        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter

        rightPadding: LayoutMirroring.enabled ? VLCStyle.margin_xsmall : VLCStyle.margin_small
        leftPadding: LayoutMirroring.enabled ? VLCStyle.margin_small : VLCStyle.margin_xsmall

        visible: root.text.length === 0

        text: "Ctrl+K"
        color: root.Theme.fg.secondary
        font.pixelSize: VLCStyle.fontSize_small

        Accessible.ignored: true
    }

    Widgets.IconToolButton {
        id: clearButton

        anchors.right: parent.right
        anchors.rightMargin: VLCStyle.margin_xxsmall
        anchors.verticalCenter: parent.verticalCenter

        width: VLCStyle.dp(28, VLCStyle.scale)
        height: width

        visible: root.text.length > 0

        font.pixelSize: VLCStyle.fontSize_large

        text: VLCIcons.close
        description: qsTr("Clear")

        onClicked: {
            root.clear()
            root._apply()
            root.forceActiveFocus(Qt.OtherFocusReason)
        }
    }
}
