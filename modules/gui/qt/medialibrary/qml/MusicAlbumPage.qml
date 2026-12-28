/*****************************************************************************
 * Copyright (C) 2020 VLC authors and VideoLAN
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
import QtQuick.Templates as T

import VLC.MainInterface
import VLC.MediaLibrary
import VLC.Style
import VLC.Util
import VLC.Widgets as Widgets

Widgets.PageExt {
    id: root

    // the data of the album, as given by MLAlbumModel
    required property var album

    readonly property bool _compact: (width < VLCStyle.dp(600, VLCStyle.scale)
                                      || height < VLCStyle.dp(560, VLCStyle.scale))

    title: album?.title || qsTr("Unknown title")

    breadcrumb: [{ text: qsTr("Albums") }, { text: title }]

    onBreadcrumbSelected: (_, reason) => History.push(["music", "albums"], reason)

    hasGridListMode: false
    isSearchable: false
    sortModel: null

    function setCurrentItemFocus(reason) {
        tracks.setCurrentItemFocus(reason)
    }

    function positionContentAtBeginning() {
        tracks.positionViewAtBeginningAnimated()
    }

    header: T.Pane {
        id: albumHeader

        leftPadding: VLCStyle.dynamicAppMargins(width) + VLCStyle.layout_left_margin
        rightPadding: VLCStyle.dynamicAppMargins(width) + VLCStyle.layout_right_margin
        topPadding: VLCStyle.pageTitle_top_padding
        bottomPadding: VLCStyle.margin_normal

        implicitWidth: implicitContentWidth + leftPadding + rightPadding
        implicitHeight: implicitContentHeight + topPadding + bottomPadding

        Navigation.parentItem: root
        Navigation.downAction: function() {
            root.setCurrentItemFocus(Qt.TabFocusReason)
        }

        Theme.colorSet: Theme.View

        background: Rectangle {
            color: albumHeader.Theme.bg.primary
        }

        contentItem: ColumnLayout {
            spacing: VLCStyle.margin_xsmall

            Widgets.Breadcrumb {
                id: breadcrumb

                Layout.fillWidth: true

                path: root.breadcrumb

                onItemSelected: (index, reason) => root.breadcrumbSelected(index, reason)

                Navigation.parentItem: albumHeader
                Navigation.downItem: buttons
            }

            RowLayout {
                spacing: root._compact ? VLCStyle.margin_normal : VLCStyle.margin_xlarge

                Widgets.ImageExt {
                    readonly property real eDPR: MainCtx.effectiveDevicePixelRatio(Window.window)

                    Layout.preferredWidth: VLCStyle.dp(root._compact ? 96 : 200, VLCStyle.scale)
                    Layout.preferredHeight: Layout.preferredWidth

                    source: root.album?.cover || VLCStyle.noArtAlbumCover
                    sourceSize: Qt.size(width * eDPR, height * eDPR)

                    radius: VLCStyle.gridCover_radius
                    backgroundColor: albumHeader.Theme.bg.secondary

                    fillMode: Image.PreserveAspectCrop
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    Layout.alignment: Qt.AlignBottom

                    spacing: 0

                    Widgets.SubtitleLabel {
                        Layout.fillWidth: true

                        text: root.title

                        font.pixelSize: VLCStyle.fontSize_pageTitle

                        color: albumHeader.Theme.fg.primary

                        Accessible.role: Accessible.Heading
                    }

                    Widgets.SubtitleLabel {
                        Layout.fillWidth: true

                        text: root.album?.main_artist || qsTr("Unknown artist")

                        font.pixelSize: VLCStyle.fontSize_xlarge

                        color: albumHeader.Theme.accent
                    }

                    Widgets.CaptionLabel {
                        Layout.fillWidth: true
                        Layout.topMargin: VLCStyle.margin_xxxsmall

                        text: {
                            const count = root.album?.nb_tracks ?? 0

                            return [ root.album?.release_year || ""
                                   , qsTr("%1 Track", "%1 Tracks", count).arg(count)
                                   , root.album?.duration?.formatHMS() ?? "" ].filter(value => !!value).join(" - ")
                        }

                        font.pixelSize: VLCStyle.fontSize_normal

                        color: albumHeader.Theme.fg.secondary
                    }

                    Widgets.NavigableRow {
                        id: buttons

                        Layout.topMargin: root._compact ? VLCStyle.margin_xsmall : VLCStyle.margin_normal

                        focus: true

                        spacing: VLCStyle.margin_xsmall

                        Navigation.parentItem: albumHeader
                        Navigation.upItem: breadcrumb

                        Widgets.ActionButtonPrimary {
                            focus: true

                            iconTxt: VLCIcons.play_filled
                            text: qsTr("Play")

                            onClicked: MediaLib.addAndPlay(root.album.id)
                        }

                        Widgets.ButtonExt {
                            iconTxt: VLCIcons.enqueue
                            text: qsTr("Enqueue")

                            showText: root.width > VLCStyle.dp(440, VLCStyle.scale)

                            onClicked: MediaLib.addToPlaylist(root.album.id)
                        }

                        Widgets.IconToolButton {
                            id: menuButton

                            width: VLCStyle.bannerButton_width
                            height: VLCStyle.bannerButton_height

                            text: VLCIcons.ellipsis
                            description: qsTr("Menu")

                            font.pixelSize: VLCStyle.icon_toolbar

                            onClicked: {
                                const position = mapToGlobal(VLCStyle.isRtl ? width : 0, height + VLCStyle.margin_xxsmall)

                                albumModel.getIndexFromId(root.album.id).then((row) => {
                                    if (row !== null && row !== undefined)
                                        contextMenu.popup([albumModel.index(row, 0)], position)
                                })
                            }
                        }
                    }
                }
            }
        }
    }

    contentItem: MusicTrackListDisplay {
        id: tracks

        focus: true

        parentId: root.album?.id

        fadingEdge.enableBeginningFade: root.enableBeginningFade
        fadingEdge.enableEndFade: root.enableEndFade

        displayMarginBeginning: root.displayMarginBeginning
        displayMarginEnd: root.displayMarginEnd

        sortModel: (_availableRowWidth < VLCStyle.colWidth(4)) ? _smallAlbumModel : _albumModel

        readonly property var _smallAlbumModel: [{
            weight: 1,

            model: {
                criteria: "title",

                subCriterias: ["duration"],

                text: qsTr("Title"),

                colDelegate: columns.titleDelegate,
                headerDelegate: columns.titleHeaderDelegate,

                placeHolder: VLCStyle.noArtAlbumCover
            }
        }]

        readonly property var _albumModel: [{
            weight: 1,

            model: {
                criteria: "title",

                text: qsTr("Title"),

                colDelegate: columns.titleDelegate,
                headerDelegate: columns.titleHeaderDelegate,

                placeHolder: VLCStyle.noArtAlbumCover
            }
        }, {
            weight: 1,

            model: {
                criteria: "track_number",

                text: qsTr("#"),

                colDelegate: trackNumberDelegate
            }
        }, {
            size: 0.5,

            model: {
                criteria: "duration",

                text: qsTr("Duration"),

                colDelegate: columns.timeColDelegate,
                headerDelegate: columns.timeHeaderDelegate
            }
        }]

        Navigation.parentItem: root
        Navigation.upItem: root.header

        MLTableColumns {
            id: columns

            showCriterias: (tracks.sortModel === tracks._smallAlbumModel)
        }
    }

    Component {
        id: trackNumberDelegate

        Widgets.TableRowDelegate {
            id: trackNumber

            Widgets.ListLabel {
                anchors.fill: parent

                font.weight: Font.Normal
                font.features: { "tnum": 1 }

                // the number is 0 when the file does not have one
                text: trackNumber.rowModel?.track_number || ""
                color: trackNumber.delegate?.isCurrent ? trackNumber.Theme.accent
                                                       : trackNumber.Theme.fg.secondary
            }
        }
    }

    // only used for the menu of the album
    MLAlbumModel {
        id: albumModel

        ml: MediaLib
    }

    MLContextMenu {
        id: contextMenu

        model: albumModel
    }
}
