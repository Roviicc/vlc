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

    // The files that are not found are told in the album column, or else under the title
    property bool hasAlbumColumn: false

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
        if (text === undefined) // still loading
            return ""
        return text || qsTr("Unknown title")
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

            if (value === undefined) // still loading
                return ""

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

                Loader {
                    anchors.fill: parent

                    active: titleDel.rowModel?.isMissing ?? false

                    sourceComponent: Widgets.MissingCover {
                        radius: root.titleCover_radius
                    }
                }

                Widgets.CoverOverlay {
                    anchors.fill: parent

                    radius: root.titleCover_radius

                    delegate: titleDel.delegate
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

                text: (timeHeadDel.sortOrder === Qt.AscendingOrder) ? VLCIcons.expand_inverted
                                                                    : VLCIcons.expand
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

    property Component albumDelegate: TableRowDelegate {
        id: albumDel

        readonly property bool _missing: rowModel?.isMissing ?? false

        Widgets.ElidedText {
            anchors.fill: parent

            label: albumLabel
            showFullText: albumDel.currentlyFocused

            Widgets.ListLabel {
                id: albumLabel

                anchors.verticalCenter: parent.verticalCenter

                text: albumDel._missing ? qsTr("File not found")
                                        : (albumDel.rowModel?.[albumDel.colModel.criteria] ?? "")

                font.weight: Font.Normal

                color: albumDel.delegate?.isCurrent ? albumDel.Theme.accent
                                                    : albumDel.Theme.fg.secondary
            }
        }
    }

    component TitleText: Column {
        required property var source

        readonly property bool _missing: source.rowModel?.isMissing ?? false
        readonly property bool _hasCaption: root.showCriterias || (_missing && !root.hasAlbumColumn)

        Widgets.ElidedText {
            id: textRect

            anchors.left: parent.left
            anchors.right: parent.right

            height: _hasCaption ? Math.round(parent.height / 2)
                                         : parent.height

            visible: root.showTitleText
            enabled: visible


            label: text

            showFullText: source.currentlyFocused

            Widgets.ListLabel {
                id: text

                anchors.verticalCenter: parent.verticalCenter
                text: (source.rowModel && root.showTitleText)
                      ? root._titleTextProvider(source.rowModel, source.colModel)
                      : ""

                color: source.delegate?.isCurrent ? source.Theme.accent
                                                  : (_missing ? source.Theme.fg.secondary
                                                              : source.Theme.fg.primary)
            }

            // The row is there, but not its data yet, see also LoadingShapes
            Rectangle {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter

                // the texts don't have the same length
                width: parent.width * [0.6, 0.42, 0.52, 0.48, 0.56][(source.index ?? 0) % 5]
                height: VLCStyle.dp(12, VLCStyle.scale)

                visible: root.showTitleText && !!source.rowModel
                         && source.rowModel[source.colModel.criteria] === undefined

                radius: VLCStyle.dp(4, VLCStyle.scale)
                color: source.Theme.bg.highlight
            }
        }

        Widgets.MenuCaption {
            anchors.left: parent.left
            anchors.right: parent.right

            height: textRect.height

            visible: _hasCaption
            enabled: visible

            text: {
                if (_missing)
                    return qsTr("File not found")
                return visible ? root.getCriterias(source.colModel, source.rowModel) : ""
            }

            color: source.Theme.fg.secondary
        }
    }

}
