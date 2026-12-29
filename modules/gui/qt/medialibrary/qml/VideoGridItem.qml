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

import VLC.MainInterface
import VLC.MediaLibrary

import VLC.Widgets as Widgets
import VLC.Util
import VLC.Style

Widgets.GridItem {
    id: root

    property bool showNewIndicator: false
    
    property var labels

    function play() {
        if ( model.id !== undefined ) {
            MediaLib.addAndPlay( model.id )
            MainCtx.playerView = true
        }
    }

    image: model.thumbnail || ""
    fallbackImage: VLCStyle.noArtVideoCover
    fillMode: Image.Stretch

    title: (model.title === undefined) ? "" // still loading
                                       : (model.title || qsTr("Unknown title"))
    missing: model.isMissing ?? false

    subtitle: {
        if (missing)
            return qsTr("File not found")

        const duration = model?.duration
        // the length is not known until the file is analyzed
        if (!duration?.valid())
            return ""
        // the watched part is displayed for the videos that are not finished
        if (model.progress > 0)
            return "%1 / %2".arg(duration.scale(model.progress).formatHMS()).arg(duration.formatHMS())
        return duration.formatHMS()
    }
    pictureWidth: VLCStyle.gridCover_video_width
    pictureHeight: VLCStyle.gridCover_video_height

    pictureOverlay: Item {
        implicitWidth: root.pictureWidth
        implicitHeight: root.pictureHeight

        // tells the videos that were never played
        Rectangle {
            anchors.left: parent.left
            anchors.top: parent.top
            anchors.margins: VLCStyle.margin_xsmall

            width: VLCStyle.gridItem_newIndicator
            height: width

            radius: width / 2

            visible: root.showNewIndicator

            color: "#fe8a15"

            // it has to be seen on any picture
            border.width: VLCStyle.dp(2, VLCStyle.scale)
            border.color: "white"
        }

        Widgets.VideoQualityLabels {
            anchors {
                bottom: progressBar.visible ? progressBar.top : parent.bottom
                right: parent.right
                margins: VLCStyle.margin_xsmall
            }

            labels: root.labels
        }

        Widgets.VideoProgressBar {
            id: progressBar

            anchors {
                bottom: parent.bottom
                left: parent.left
                right: parent.right
            }

            visible: (model.progress > 0)

            radius: root.pictureRadius
            value: Helpers.clamp(model.progress !== undefined ? model.progress : 0, 0, 1)
        }
    }

    onPlayClicked: root.play()
}
