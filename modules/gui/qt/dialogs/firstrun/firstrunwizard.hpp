/*****************************************************************************
 * Copyright (C) 2021 VLC authors and VideoLAN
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

#ifndef VLC_FIRSTRUNWIZARD_H
#define VLC_FIRSTRUNWIZARD_H

#include "widgets/native/qvlcframe.hpp"

class MLFoldersEditor;
class QCheckBox;
class QPushButton;
class QStackedWidget;

/// The welcome window, at the first start
class FirstRunWizard : public QVLCDialog
{
    Q_OBJECT

public:
    explicit FirstRunWizard( qt_intf_t * );

    /// closed without an answer: nothing is allowed
    void reject() override;

private slots:
    void showPage( int index );
    void next();
    void addFolder();

private:
    enum Page { PRIVACY_PAGE, FOLDER_PAGE };

    QWidget *createPrivacyPage();
    QWidget *createFolderPage();
    void addDefaultFolders();
    void finish( bool allowNetwork );

    QStackedWidget *m_pages = nullptr;
    QCheckBox *m_networkAccess = nullptr;
    MLFoldersEditor *m_folders = nullptr;
    QPushButton *m_backButton = nullptr;
    QPushButton *m_nextButton = nullptr;
};

#endif // VLC_FIRSTRUNWIZARD_H
