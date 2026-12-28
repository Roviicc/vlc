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
import QtQuick.Window
import QtQml.Models

import VLC.MainInterface
import VLC.MediaLibrary

import VLC.Widgets as Widgets
import VLC.Style
import VLC.Util

FocusScope {
    id: root

    property int leftPadding: 0
    property int rightPadding: 0

    required property var artist

    implicitHeight: row.implicitHeight + VLCStyle.margin_xsmall + VLCStyle.margin_normal

    Accessible.role: Accessible.Pane
    Accessible.name: qsTr("Artist banner")
    AccessibleCompat.id: "artistTopBanner"

    function setCurrentItemFocus(reason) {
        playActionBtn.forceActiveFocus(reason);
    }

    Theme.colorSet: Theme.View

    RowLayout {
        id: row

        readonly property bool _compact: (width < VLCStyle.dp(480, VLCStyle.scale))

        anchors.fill: parent
        anchors.topMargin: VLCStyle.margin_xsmall
        anchors.bottomMargin: VLCStyle.margin_normal
        anchors.leftMargin: root.leftPadding
        anchors.rightMargin: root.rightPadding

        spacing: VLCStyle.margin_normal

        Widgets.ImageExt {
            id: roundImage

            readonly property real eDPR: MainCtx.effectiveDevicePixelRatio(Window.window)

            implicitWidth: VLCStyle.dp(row._compact ? 56 : 96, VLCStyle.scale)
            implicitHeight: implicitWidth

            Layout.preferredWidth: implicitWidth
            Layout.preferredHeight: implicitHeight

            // do not load the fallback image during initialization
            source: root.artist.id ? (root.artist.cover || VLCStyle.noArtArtist) : ""
            sourceSize: Qt.size(width * eDPR, height * eDPR)

            radius: width / 2

            backgroundColor: root.Theme.bg.secondary

            fillMode: Image.PreserveAspectCrop
        }

        ColumnLayout {
            Layout.fillWidth: true

            // NOTE: The layout can be resized to zero to hide the text entirely.
            Layout.minimumWidth: 0

            spacing: VLCStyle.margin_xxxsmall

            Widgets.SubtitleLabel {
                Layout.fillWidth: true

                text: root.artist.name || qsTr("No artist")
                color: root.Theme.fg.primary

                font.pixelSize: VLCStyle.fontSize_xxlarge
                font.weight: Font.DemiBold
            }

            Widgets.CaptionLabel {
                Layout.fillWidth: true

                text: qsTr("%1 Song", "%1 Songs", Number(root.artist.nb_tracks)).arg(root.artist.nb_tracks)
                color: root.Theme.fg.secondary

                font.pixelSize: VLCStyle.fontSize_normal
            }
        }

        Widgets.NavigableRow {
            id: actionButtons

            focus: true

            spacing: VLCStyle.margin_xsmall

            Navigation.parentItem: root

            Widgets.ButtonExt {
                id: enqueueActionBtn

                AccessibleCompat.id: "artistEnqueueButton"

                iconTxt: VLCIcons.enqueue
                text: qsTr("Enqueue all")

                showText: !row._compact

                onClicked: MediaLib.addToPlaylist( root.artist.id )
            }

            Widgets.ActionButtonPrimary {
                id: playActionBtn

                AccessibleCompat.id: "artistPlayButton"

                focus: true

                iconTxt: VLCIcons.play_filled
                text: qsTr("Play all")

                showText: !row._compact

                onClicked: MediaLib.addAndPlay( root.artist.id )
            }
        }
    }
}
