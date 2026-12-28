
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
import QtQuick.Templates as T
import QtQuick.Layouts
import QtQml.Models

import VLC.Style
import VLC.Widgets as Widgets
import VLC.Util

// FIXME: Keyboard navigation needs to be fixed for this Popup.
T.Popup {
    id: root

    // Settings
    property real maximumWidth: root.parent.width
    property real maximumHeight: Number.MAX_VALUE

    padding: VLCStyle.margin_normal

    width: Math.min((stackView.currentItem?.preferredWidth ?? 0) + leftPadding + rightPadding, maximumWidth)
    height: Math.min((stackView.currentItem?.implicitHeight ?? 0) + topPadding + bottomPadding, maximumHeight)

    // Children

    Theme.colorSet: Theme.Window

    background: Widgets.PopupCard { }

    contentItem: T.StackView {
        id: stackView

        focus: true
        clip: true

        Keys.onEscapePressed: {
            if (stackView.depth > 1)
                trackMenuController.requestBack()
            else
                root.close()
        }

        initialItem: TracksListPage {
            trackMenuController: trackMenuController
            maximumHeight: root.maximumHeight - root.topPadding - root.bottomPadding
        }

        pushEnter: Transition {
            OpacityAnimator {
                from: 0
                to: 1
                duration: VLCStyle.duration_long
            }
        }
        pushExit: Transition {
            OpacityAnimator {
                from: 1
                to: 0
                duration: VLCStyle.duration_long
            }
        }
        popEnter: Transition {
            OpacityAnimator {
                from: 0
                to: 1
                duration: VLCStyle.duration_long
            }
        }
        popExit: Transition {
            OpacityAnimator {
                from: 1
                to: 0
                duration: VLCStyle.duration_long
            }
        }
    }

    QtObject {
      id: trackMenuController

      signal requestAudioPage()
      signal requestSubtitlePage()
      signal requestBack()

      onRequestBack: {
          stackView.pop()
      }

      onRequestAudioPage: {
          stackView.push("qrc:///qt/qml/VLC/Player/TracksPageAudio.qml", {"trackMenuController": trackMenuController})
      }

      onRequestSubtitlePage: {
          stackView.push("qrc:///qt/qml/VLC/Player/TracksPageSubtitle.qml", {"trackMenuController": trackMenuController})
      }
    }
}
