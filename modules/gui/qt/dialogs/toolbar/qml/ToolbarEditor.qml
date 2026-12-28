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
import QtQuick.Controls.Basic
import QtQml.Models

import VLC.MainInterface
import VLC.Style
import VLC.Widgets as Widgets
import VLC.Util
import VLC.PlayerControls

Item {
    id: root

    property bool dragActive: !!_viewThatContainsDrag || buttonDragItem.Drag.active

    property alias removeInfoRectVisible: buttonList.removeInfoRectVisible

    property EditorDNDView _viewThatContainsDrag: null

    signal dragStarted(int controlId)
    signal dragStopped(int controlId)

    Theme.colorSet: Theme.View

    ColumnLayout{
        anchors.fill: parent
        spacing: 0

        TabBar {
            id: bar
            z: 1

            background: Rectangle {
                color: root.Theme.bg.primary
            }

            spacing: VLCStyle.margin_xxsmall

            readonly property int currentIdentifier: currentItem.identifier

            Repeater {
                model: MainCtx.controlbarProfileModel.availableModels

                delegate: EditorTabButton {
                    readonly property int identifier: modelData.identifier

                    selected: index === bar.currentIndex

                    text: {
                        const text = modelData.name

                        if (MainCtx.controlbarProfileModel.currentModel?.getModel(identifier).dirty)
                            return _markDirty(text)
                        else
                            return text
                    }

                    onDropEnterred: {
                        bar.currentIndex = index
                    }
                }
            }
        }

        Item {
            Layout.preferredHeight: VLCStyle.controlLayoutHeight * 1.5
            Layout.fillWidth: true
            Layout.topMargin: VLCStyle.margin_normal

            Repeater {
                model: MainCtx.controlbarProfileModel.availableModels

                delegate: RowLayout {
                    id: layout

                    // can't use StackLayout or change visibility
                    // because there is a bug with the dragging
                    // that it doesn't work when the visibility
                    // is set to false, so instead use stacking
                    // and width/height to show the current view
                    clip: true
                    z: bar.currentIdentifier === identifier ? 0 : -1
                    width: bar.currentIdentifier === identifier ? parent.width : 0
                    height: bar.currentIdentifier === identifier ? parent.height : 0
                    visible: root.dragActive || (bar.currentIdentifier === identifier)

                    readonly property int identifier: modelData.identifier
                    readonly property PlayerControlbarModel model: {
                        if (!!MainCtx.controlbarProfileModel.currentModel)
                            return MainCtx.controlbarProfileModel.currentModel.getModel(identifier)
                        else
                            return null
                    }

                    spacing: VLCStyle.margin_small

                    Repeater {
                        id: repeater

                        model: 3 // left, center, and right

                        function getModel(index) {
                            if (!!layout.model) {
                                switch (index) {
                                case 0:
                                    return layout.model.left
                                case 1:
                                    return layout.model.center
                                case 2:
                                    return layout.model.right
                                default:
                                    return undefined
                                }
                            } else {
                                return undefined
                            }
                        }

                        function getTitle(index) {
                            switch (index) {
                            case 0:
                                return qsTr("Left")
                            case 1:
                                return qsTr("Center")
                            case 2:
                                return qsTr("Right")
                            }
                        }

                        Loader {
                            id : playerBtnDND
                            active: !!repeater.getModel(index)

                            Layout.fillHeight: true
                            Layout.fillWidth: true
                            Layout.preferredWidth: 1 // same width for all

                            readonly property int count: item?.count ?? 0

                            sourceComponent: Item {
                                property alias count: dndView.count

                                Widgets.CaptionLabel {
                                    id: boxTitle

                                    anchors.top: parent.top
                                    anchors.left: parent.left
                                    anchors.right: parent.right

                                    text: repeater.getTitle(index)
                                    font.capitalization: Font.AllUppercase
                                    font.weight: Font.DemiBold
                                    color: root.Theme.fg.secondary
                                    elide: Text.ElideRight
                                }

                                Rectangle {
                                    id: box

                                    Theme.colorSet: Theme.ComboBox

                                    anchors.fill: dndView
                                    anchors.leftMargin: -dndView.anchors.leftMargin
                                    anchors.rightMargin: -dndView.anchors.rightMargin

                                    radius: VLCStyle.button_radius
                                    color: root.Theme.bg.primary
                                    border.color: dndView.containsDrag ? root.Theme.visualFocus : box.Theme.border
                                    border.width: dndView.containsDrag ? VLCStyle.focus_border : VLCStyle.border
                                }

                                Connections {
                                    target: root
                                    enabled: dndView.model === layout.model.center

                                    function onDragStarted(controlId) {
                                        // extending spacer widget should not be placed in the
                                        // central alignment view
                                        if (controlId === ControlListModel.WIDGET_SPACER_EXTEND)
                                            visible = false
                                    }

                                    function onDragStopped(controlId) {
                                        if (controlId === ControlListModel.WIDGET_SPACER_EXTEND)
                                            visible = true
                                    }
                                }

                                EditorDNDView {
                                    id: dndView
                                    anchors.fill: parent
                                    anchors.topMargin: boxTitle.height + VLCStyle.margin_xsmall
                                    anchors.leftMargin: spacing
                                    anchors.rightMargin: spacing

                                    model: repeater.getModel(index)

                                    // controls in the center view can not have
                                    // extra width
                                    extraWidthAvailable: model !== layout.model.center

                                    onContainsDragChanged: {
                                        if (containsDrag)
                                            _viewThatContainsDrag = this
                                        else if (_viewThatContainsDrag === this)
                                            _viewThatContainsDrag = null
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        Widgets.CaptionLabel {
            Layout.fillWidth: true
            Layout.topMargin: VLCStyle.margin_normal

            text: qsTr("Drag items below to add them above: ")
            font.pixelSize: VLCStyle.fontSize_large
            color: root.Theme.fg.secondary
            wrapMode: Text.WordWrap
        }

        ToolbarEditorButtonList {
            id: buttonList

            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.topMargin: VLCStyle.margin_small

            Component.onCompleted: {
                controlDragStarted.connect(root.dragStarted)
                controlDragStopped.connect(root.dragStopped)
            }
        }
    }

    EditorDummyButton {
        id: buttonDragItem

        visible: Drag.active
        color: root.Theme.fg.primary
        opacity: 0.75

        x: -1
        y: -1

        // drop where the cursor is, the item is displayed beside it
        Drag.hotSpot: Qt.point(-VLCStyle.dragDelta, -VLCStyle.dragDelta)

        Drag.onActiveChanged: {
            dragAutoScrollHandler.dragItem = Drag.active ? this : null
        }
    }

    ViewDragAutoScrollHandler {
        id: dragAutoScrollHandler

        view: _viewThatContainsDrag ?? null
    }
}
