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


import VLC.Widgets as Widgets
import VLC.Util
import VLC.Style

Item {
    id: root

    // Properties

    property bool showTitleText: true
    property bool showCriterias: false

    // NOTE: That's useful when we want to enforce a cover criteria for the titleDelegate.
    property string criteriaCover: "cover"

    property int fillMode: Image.PreserveAspectCrop

    property int titleCover_width: VLCStyle.trackListAlbumCover_width
    property int titleCover_height: VLCStyle.trackListAlbumCover_heigth
    property int titleCover_radius: VLCStyle.trackListAlbumCover_radius

    // function (rowModel, colModel) -> string
    // implement this function for providing custom text for title column
    property var _titleTextProvider: function (rowModel, colModel) {
        const text = rowModel?.[colModel.criteria]
        return text || qsTr("Unknown Title")
    }

    // this is called in reponse to user request to play
    // model is associated row data of delegate
    signal playClicked(var model)

    function getCriterias(colModel, rowModel) {
        if (colModel === null || rowModel === null)
            return ""

        const criterias = colModel.subCriterias

        if (criterias === undefined || criterias.length === 0)
            return ""

        let string = ""

        for (let i = 0; i < criterias.length; i++) {
            if (i) string += " • "

            const criteria = criterias[i]

            const value = rowModel[criteria]

            if (value.formatShort) {
                string += value.formatShort()
            } else if (criteria === "nb_tracks" || criteria === "count") {
                string += qsTr("%1 track", "%1 tracks", value).arg(value)
            } else if (criteria === "nb_videos") {
                string += qsTr("%1 video", "%1 videos", value).arg(value)
            } else {
                string += value
            }
        }

        return string
    }

    property Component titleDelegate: TableRowDelegate {
        id: titleDel

        property alias artworkTextureProvider: cover.textureProvider

        RowLayout {
            anchors.fill: parent
            spacing: VLCStyle.margin_small

            Widgets.MediaCover {
                id: cover

                Layout.preferredHeight: root.titleCover_height
                Layout.preferredWidth: root.titleCover_width
                
                pictureWidth: width
                pictureHeight: height

                source: titleDel.rowModel?.[root.criteriaCover] ?? ""

                fallbackImageSource: titleDel.colModel.placeHolder || VLCStyle.noArtAlbumCover

                fillMode: root.fillMode

                playCoverShowPlay: false
                radius: root.titleCover_radius
                color: titleDel.Theme.bg.secondary


                Connections {
                    target: titleDel.delegate.ListView

                    function onReused() {
                        cover.reinitialize()
                    }
                    function onPooled() {
                        cover.releaseResources()
                    }
                }

                Widgets.CoverOverlay {
                    anchors.fill: parent

                    radius: root.titleCover_radius

                    isCurrent: titleDel.delegate?.isCurrent ?? false
                    showPlay: titleDel.currentlyFocused || titleDel.containsMouse

                    onPlayClicked: root.playClicked(titleDel.rowModel)
                }
            }

            TitleText {
                Layout.fillHeight: true
                Layout.fillWidth: true

                Layout.topMargin: VLCStyle.margin_xxsmall
                Layout.bottomMargin: VLCStyle.margin_xxsmall

                source: titleDel
            }
        }
    }

    property Component titleHeaderDelegate: TableHeaderDelegate {
        id: titleHeadDel
        Widgets.TableHeaderLabel {
            anchors.fill: parent
            anchors.leftMargin: root.titleCover_width + VLCStyle.margin_small

            visible: root.showTitleText

            text: titleHeadDel.colModel.text ?? ""
            sorted: titleHeadDel.sorted
            sortOrder: titleHeadDel.sortOrder
        }
    }

    property Component timeHeaderDelegate: TableHeaderDelegate {
        id: timeHeadDel

        Row {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter

            spacing: VLCStyle.margin_xxsmall

            Widgets.IconLabel {
                anchors.verticalCenter: parent.verticalCenter

                visible: timeHeadDel.sorted

                text: (timeHeadDel.sortOrder === Qt.AscendingOrder) ? VLCIcons.ic_fluent_chevron_up_24
                                                                    : VLCIcons.ic_fluent_chevron_down_24
                font.pixelSize: VLCStyle.fontSize_small
                color: timeHeadDel.Theme.fg.primary
            }

            Widgets.IconLabel {
                anchors.verticalCenter: parent.verticalCenter

                text: VLCIcons.time
                font.pixelSize: VLCStyle.icon_tableHeader
                color: timeHeadDel.sorted ? timeHeadDel.Theme.fg.primary : timeHeadDel.Theme.fg.secondary
            }
        }
    }

    property Component titleTextDelegate: TableRowDelegate {
        id: titleTextdel

        TitleText {
            anchors.fill: parent

            source: titleTextdel
        }
    }

    property Component titleTextHeaderDelegate: TableHeaderDelegate {
        id: titleHeaderTextDel

        Widgets.TableHeaderLabel {
            anchors.fill: parent

            visible: root.showTitleText

            text: titleHeaderTextDel.colModel.text ?? ""
            sorted: titleHeaderTextDel.sorted
            sortOrder: titleHeaderTextDel.sortOrder
        }
    }

    property Component timeColDelegate: TableRowDelegate {
        id: timeDel

        Widgets.ListLabel {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter

            width: Math.min(implicitWidth, parent.width)

            font.weight: Font.Normal
            font.features: { "tnum": 1 }

            text: timeDel.rowModel?.[timeDel.colModel.criteria]?.formatHMS() ?? ""
            color: timeDel.delegate?.isCurrent ? timeDel.Theme.accent
                                               : timeDel.Theme.fg.secondary
        }
    }

    component TitleText: Column {
        required property var source

        Widgets.TextAutoScroller {
            id: textRect

            anchors.left: parent.left
            anchors.right: parent.right

            height: (root.showCriterias) ? Math.round(parent.height / 2)
                                         : parent.height

            visible: root.showTitleText
            enabled: visible

            clip: scrolling

            label: text

            forceScroll: source.currentlyFocused

            Widgets.ListLabel {
                id: text

                anchors.verticalCenter: parent.verticalCenter
                text: (source.rowModel && root.showTitleText)
                      ? root._titleTextProvider(source.rowModel, source.colModel)
                      : ""

                color: source.delegate?.isCurrent ? source.Theme.accent
                                                  : source.Theme.fg.primary
            }
        }

        Widgets.MenuCaption {
            anchors.left: parent.left
            anchors.right: parent.right

            height: textRect.height

            visible: root.showCriterias
            enabled: visible

            text: (visible) ? root.getCriterias(source.colModel, source.rowModel) : ""

            color: source.Theme.fg.secondary
        }
    }

}
