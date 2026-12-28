/*****************************************************************************
 * Copyright (C) 2023 VLC authors and VideoLAN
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

import VLC.MainInterface
import VLC.Style
import VLC.Widgets as Widgets
import VLC.Player
import VLC.Util

T.Control {
    id: navigationBox

    // the buttons are the arrows of a remote control
    LayoutMirroring.enabled: false
    LayoutMirroring.childrenInherit: true

    implicitWidth: Math.max(implicitBackgroundWidth + leftInset + rightInset,
                            implicitContentWidth + leftPadding + rightPadding)
    implicitHeight: Math.max(implicitBackgroundHeight + topInset + bottomInset,
                             implicitContentHeight + topPadding + bottomPadding)

    Accessible.name: qsTr("DVD navigation")
    AccessibleCompat.id: "navigationBox"

    padding: compact ? VLCStyle.margin_xsmall : VLCStyle.margin_normal

    property real dragXMin: 0
    property real dragXMax: 0
    property real dragYMin: 0
    property real dragYMax: 0

    property bool show: false

    // Without the title and the menu button, for the small windows
    property bool compact: false

    Drag.active: mouseArea.drag.active

    function toggleVisibility() {
        show = !show
    }

    Theme.colorSet: Theme.Window

    Connections {
        target: MainCtx
        function onNavBoxToggled() {
            navigationBox.toggleVisibility()
        }
    }

    component NavigationButton: Widgets.IconToolButton {
        implicitWidth: VLCStyle.bannerButton_width
        implicitHeight: VLCStyle.bannerButton_height

        Layout.alignment: Qt.AlignCenter
    }

    contentItem: ColumnLayout {
        spacing: VLCStyle.margin_small

        RowLayout {
            spacing: VLCStyle.margin_xsmall

            visible: !navigationBox.compact

            Layout.fillWidth: true

            Widgets.ListLabel {
                Layout.fillWidth: true

                text: qsTr("DVD navigation")
                color: navigationBox.Theme.fg.primary

                Accessible.ignored: true
            }

            NavigationButton {
                id: closeButton

                text: VLCIcons.close
                description: qsTr("Close navigation")

                AccessibleCompat.id: "navCloseButton"

                onClicked: navigationBox.toggleVisibility()
            }
        }

        GridLayout {
            columns: 3
            rows: 3
            columnSpacing: VLCStyle.margin_xsmall
            rowSpacing: VLCStyle.margin_xsmall

            Layout.alignment: Qt.AlignHCenter

            NavigationButton {
                visible: navigationBox.compact

                Layout.column: 2
                Layout.row: 0

                text: VLCIcons.close
                description: qsTr("Close navigation")

                onClicked: navigationBox.toggleVisibility()
            }

            NavigationButton {
                id: upButton

                Layout.column: 1
                Layout.row: 0

                text: VLCIcons.expand_inverted
                description: qsTr("Navigate up")

                AccessibleCompat.id: "navUpButton"

                onClicked: Player.navigateUp()
            }

            NavigationButton {
                id: leftButton

                Layout.column: 0
                Layout.row: 1

                text: VLCIcons.chevron_left
                description: qsTr("Navigate left")

                AccessibleCompat.id: "navLeftButton"

                onClicked: Player.navigateLeft()
            }

            Widgets.ActionButtonPrimary {
                id: selectButton

                Layout.column: 1
                Layout.row: 1

                text: qsTr("Select")

                AccessibleCompat.id: "navOkButton"

                onClicked: Player.navigateActivate()
            }

            NavigationButton {
                id: rightButton

                Layout.column: 2
                Layout.row: 1

                text: VLCIcons.chevron_right
                description: qsTr("Navigate right")

                AccessibleCompat.id: "navRightButton"

                onClicked: Player.navigateRight()
            }

            NavigationButton {
                id: downButton

                Layout.column: 1
                Layout.row: 2

                text: VLCIcons.expand
                description: qsTr("Navigate down")

                AccessibleCompat.id: "navDownButton"

                onClicked: Player.navigateDown()
            }
        }

        Widgets.ButtonExt {
            id: menuButton

            Layout.fillWidth: true

            visible: !navigationBox.compact

            enabled: Player.hasMenu

            iconTxt: VLCIcons.dvd_menu
            text: qsTr("Menu")

            AccessibleCompat.id: "navMenuButton"

            onClicked: Player.sectionMenu()
        }
    }

    background: Widgets.PopupCard {
        id: navBoxBackgound

        MouseArea {
            id: mouseArea

            anchors.fill: parent

            cursorShape: (mouseArea.drag.active || mouseArea.pressed) ? Qt.DragMoveCursor : Qt.OpenHandCursor

            drag.target: navigationBox

            drag.minimumX: navigationBox.dragXMin
            drag.minimumY: navigationBox.dragYMin
            drag.maximumX: navigationBox.dragXMax
            drag.maximumY: navigationBox.dragYMax

            drag.smoothed: false

            hoverEnabled: true

            drag.onActiveChanged: {
                if (drag.active) {
                    drag.target.Drag.start()
                } else {
                    drag.target.Drag.drop()
                }
            }
        }
    }
}
