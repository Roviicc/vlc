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
import QtQml.Models
import QtQuick.Layouts


import VLC.MainInterface
import VLC.Util
import VLC.Widgets as Widgets
import VLC.Style
import VLC.Playlist
import VLC.Network

Widgets.PageExt {
    id: root

    title: qsTr("URL")

    hasGridListMode: false
    isSearchable: urlListDisplay.active
                                    && urlListDisplay.item.isSearchable !== undefined
                                    && urlListDisplay.item.isSearchable

    //---------------------------------------------------------------------------------------------
    // Functions
    //---------------------------------------------------------------------------------------------

    function setCurrentItemFocus(reason) {
        searchField.forceActiveFocus(reason);
    }

    Theme.colorSet: Theme.View

    contentItem: FocusScope {
        focus: true

        Column {
            anchors.fill: parent

            FocusScope {
                id: searchFieldContainer

                AccessibleCompat.id: "networkUrlSearchField"

                width: parent.width
                height: fieldLayout.implicitHeight + VLCStyle.margin_large
                focus: true

                readonly property real _margin: VLCStyle.dynamicAppMargins(width) + VLCStyle.layout_left_margin

                readonly property bool _canOpen: MainCtx.canOpenUrl(searchField.text)

                function play() {
                    errorTimer.stop()
                    errorLabel.text = MainCtx.urlError(searchField.text)
                    if (!_canOpen)
                        return

                    if (urlListDisplay.status === Loader.Ready)
                        urlListDisplay.item.model.addAndPlay(searchField.text)
                    else
                        MainPlaylistController.append([searchField.text], true)
                }

                function enqueue() {
                    if (!_canOpen)
                        return

                    MainPlaylistController.append([searchField.text], false)
                }

                ColumnLayout {
                    id: fieldLayout

                    anchors {
                        left: parent.left
                        right: parent.right
                        leftMargin: searchFieldContainer._margin
                        rightMargin: searchFieldContainer._margin
                    }

                    spacing: VLCStyle.margin_xxsmall

                    Widgets.MenuCaption {
                        id: fieldLabel

                        Layout.fillWidth: true

                        text: qsTr("Paste or write the URL here")
                        color: root.Theme.fg.primary

                        // it is the name of the field
                        Accessible.ignored: true
                    }

                    RowLayout {
                        spacing: VLCStyle.margin_xsmall

                        Widgets.TextFieldExt {
                            id: searchField

                            Layout.fillWidth: true
                            Layout.preferredHeight: VLCStyle.bannerButton_height

                            focus: true
                            selectByMouse: true

                            Accessible.name: fieldLabel.text

                            inputMethodHints: Qt.ImhUrlCharactersOnly

                            onAccepted: searchFieldContainer.play()

                            error: errorLabel.text.length > 0
                            Accessible.description: errorLabel.text

                            onTextChanged: {
                                errorLabel.text = ""
                                errorTimer.restart()
                            }

                            // let the time to write the address
                            Timer {
                                id: errorTimer

                                interval: 800
                                onTriggered: errorLabel.text = MainCtx.urlError(searchField.text)
                            }

                            Navigation.parentItem: root
                            Navigation.rightItem: enqueueButton
                            Navigation.downItem: urlListDisplay.item ?? null

                            Keys.priority: Keys.AfterItem
                            Keys.onPressed: (event) => Navigation.defaultKeyAction(event)

                            //ideally we should use Keys.onShortcutOverride but it doesn't
                            //work with TextField before 5.13 see QTBUG-68711
                            onActiveFocusChanged: {
                                if (activeFocus)
                                    MainCtx.useGlobalShortcuts = false
                                else
                                    MainCtx.useGlobalShortcuts = true
                            }
                        }

                        Widgets.ButtonExt {
                            id: enqueueButton

                            text: qsTr("Enqueue")
                            iconTxt: VLCIcons.enqueue

                            enabled: searchFieldContainer._canOpen
                            showText: !VLCStyle.isScreenSmall

                            Navigation.parentItem: root
                            Navigation.leftItem: searchField
                            Navigation.rightItem: playButton
                            Navigation.downItem: urlListDisplay.item ?? null

                            onClicked: searchFieldContainer.enqueue()
                        }

                        Widgets.ActionButtonPrimary {
                            id: playButton

                            text: qsTr("Play")
                            iconTxt: VLCIcons.play_filled

                            enabled: searchFieldContainer._canOpen
                            showText: !VLCStyle.isScreenSmall

                            Navigation.parentItem: root
                            Navigation.leftItem: enqueueButton
                            Navigation.downItem: urlListDisplay.item ?? null

                            onClicked: searchFieldContainer.play()
                        }
                    }

                    Widgets.CaptionLabel {
                        id: errorLabel

                        Layout.fillWidth: true

                        visible: text.length > 0

                        color: root.Theme.fg.negative
                        wrapMode: Text.Wrap

                        // it is the description of the field
                        Accessible.ignored: true
                    }
                }
            }

            Loader {
                id: urlListDisplay

                width: parent.width
                height: parent.height - searchFieldContainer.height

                active: MainCtx.mediaLibraryAvailable
                source: "qrc:///qt/qml/VLC/MediaLibrary/UrlListDisplay.qml"

                onLoaded: {
                    item.leftPadding = Qt.binding(function() {
                        return root.leftPadding
                    })

                    item.rightPadding = Qt.binding(function() {
                        return root.rightPadding
                    })

                    item.displayMarginEnd = Qt.binding(() => { return root.displayMarginEnd })

                    item.fadingEdge.enableBeginningFade = Qt.binding(() => { return root.enableBeginningFade })
                    item.fadingEdge.enableEndFade = Qt.binding(() => { return root.enableEndFade })

                    item.Navigation.upItem = searchField
                    item.Navigation.parentItem =  root

                    item.searchPattern = Qt.binding(() => root.search.pattern)
                }
            }
        }
    }
}
