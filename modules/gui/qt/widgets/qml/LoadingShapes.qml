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

import VLC.Style

// Shows where the items are going to be, while they are loading
Item {
    id: root

    // the empty view: a grid with columns, or a list
    required property Item view

    property bool loading: false

    property real rowHeight: view?.rowHeight ?? 0

    property bool roundPictures: false

    readonly property bool _isGrid: view?.nbItemPerRow !== undefined

    readonly property real _cellWidth: _isGrid ? view.cellWidth : (width - _leftMargin - _rightMargin)
    readonly property real _leftMargin: view?.contentLeftMargin ?? 0
    readonly property real _rightMargin: view?.contentRightMargin ?? 0
    readonly property real _top: (view?.topMargin ?? 0) + (view?.headerItem?.height ?? 0)

    clip: true

    // nothing blinks when the items are there at once
    visible: loading && !delay.running

    Accessible.ignored: true

    Theme.colorSet: Theme.View

    Timer {
        id: delay

        running: root.loading
        interval: 100
    }

    component Shape: Rectangle {
        color: root.Theme.bg.highlight
        radius: VLCStyle.dp(4, VLCStyle.scale)
    }

    Repeater {
        id: repeater

        readonly property int columns: root._isGrid ? root.view.nbItemPerRow : 1

        readonly property int rows: (root.rowHeight > 0) ? Math.max(0, Math.ceil((root.height - root._top) / root.rowHeight)) : 0

        model: root.visible ? Math.min(columns * rows, 60) : 0

        delegate: Item {
            id: cell

            required property int index

            // the texts don't have the same length
            readonly property real _textRatio: [0.6, 0.42, 0.52, 0.48, 0.56][index % 5]

            readonly property real _x: root._leftMargin + (index % repeater.columns) * (root._cellWidth + (root.view.horizontalSpacing ?? 0))

            x: root.LayoutMirroring.enabled ? (root.width - _x - width) : _x
            y: root._top + Math.floor(index / repeater.columns) * root.rowHeight

            width: root._cellWidth
            height: root.rowHeight

            Loader {
                anchors.fill: parent
                sourceComponent: root._isGrid ? gridShapes : listShapes
            }

            Component {
                id: gridShapes

                Item {
                    Shape {
                        id: picture

                        anchors.left: parent.left
                        width: parent.width
                        height: width * root.view.basePictureHeight / root.view.basePictureWidth
                        radius: root.roundPictures ? (width / 2) : VLCStyle.gridCover_radius
                    }

                    Shape {
                        id: title

                        // some grids have the texts inside the picture
                        visible: (y + height) < parent.height

                        anchors.horizontalCenter: root.roundPictures ? parent.horizontalCenter : undefined
                        anchors.left: root.roundPictures ? undefined : parent.left
                        y: picture.height + VLCStyle.margin_xsmall
                        width: Math.round(parent.width * cell._textRatio)
                        height: VLCStyle.dp(12, VLCStyle.scale)
                    }

                    Shape {
                        visible: (y + height) < parent.height

                        anchors.horizontalCenter: root.roundPictures ? parent.horizontalCenter : undefined
                        anchors.left: root.roundPictures ? undefined : parent.left
                        y: title.y + title.height + VLCStyle.margin_xsmall
                        width: Math.round(parent.width * 0.24)
                        height: VLCStyle.dp(10, VLCStyle.scale)
                    }
                }
            }

            Component {
                id: listShapes

                Item {
                    Shape {
                        id: cover

                        anchors.left: parent.left
                        anchors.leftMargin: VLCStyle.margin_xsmall
                        anchors.verticalCenter: parent.verticalCenter
                        width: height
                        height: Math.round(parent.height * 0.8)
                    }

                    Shape {
                        anchors.left: cover.right
                        anchors.leftMargin: VLCStyle.margin_small
                        anchors.verticalCenter: parent.verticalCenter
                        width: Math.round(parent.width * cell._textRatio * 0.5)
                        height: VLCStyle.dp(12, VLCStyle.scale)
                    }

                    Shape {
                        anchors.right: parent.right
                        anchors.rightMargin: VLCStyle.margin_xsmall
                        anchors.verticalCenter: parent.verticalCenter
                        width: VLCStyle.dp(32, VLCStyle.scale)
                        height: VLCStyle.dp(12, VLCStyle.scale)
                    }
                }
            }
        }
    }
}
