/*****************************************************************************
 * preferences.hpp : Preferences
 *****************************************************************************
 * Copyright (C) 2006-2007 the VideoLAN team
 *
 * Authors: Clément Stenac <zorglub@videolan.org>
 *
 * This program is free software; you can redistribute it and/or modify
 * it under the terms of the GNU General Public License as published by
 * the Free Software Foundation; either version 2 of the License, or
 * (at your option) any later version.
 *
 * This program is distributed in the hope that it will be useful,
 * but WITHOUT ANY WARRANTY; without even the implied warranty of
 * MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
 * GNU General Public License for more details.
 *
 * You should have received a copy of the GNU General Public License
 * along with this program; if not, write to the Free Software
 * Foundation, Inc., 51 Franklin Street, Fifth Floor, Boston MA 02110-1301, USA.
 *****************************************************************************/

#ifndef QVLC_PREFS_DIALOG_H_
#define QVLC_PREFS_DIALOG_H_ 1

#include "widgets/native/qvlcframe.hpp"
#include "dialogs/preferences/simple_preferences.hpp"

#include <QPointer>
#include <QSet>

class ExpertPrefsTable;
class PrefsTree;
class PrefsTreeItem;
class QCheckBox;
class QFrame;
class QGridLayout;
class QLabel;
class QStackedWidget;
class QTabBar;
class QTimer;
class SearchLineEdit;
class SettingsPage;
class SettingsRow;
class SettingsSection;

class PrefsDialog : public QVLCDialog
{
    Q_OBJECT
public:
    PrefsDialog( QWindow *, qt_intf_t * );
    virtual ~PrefsDialog();

    void reject() override;

protected:
    void keyPressEvent( QKeyEvent * ) override;
    void resizeEvent( QResizeEvent * ) override;
    bool event( QEvent * ) override;

private:
    enum View { SIMPLE, ADVANCED, EXPERT };

    void createSidebar();
    void createHeader();
    void createAdvancedView();
    void createExpertView();
    SPrefsPanel *simplePanel( int number );
    SettingsPage *advancedPanel( PrefsTreeItem *item );

    void setView( int view );
    void showPage();
    void updateHeader();

    void search();
    void clearResults();
    /** Displays more of the results, there can be hundreds of them */
    void addResults();

    QStringList modifiedTitles() const;
    void askToRestart();

    size_t count = 0;
    module_t **p_list = nullptr;

    View m_view = SIMPLE;
    int m_simpleNumber = SPrefsDefaultCat;
    bool m_isClosing = false;

    /* Sidebar */
    QFrame *m_sidebar = nullptr;
    SearchLineEdit *m_search = nullptr;
    QTimer *m_searchTimer = nullptr;
    QStackedWidget *m_navigation = nullptr;
    SPrefsCatList *m_categories = nullptr;

    /* Title and view selection */
    QWidget *m_header = nullptr;
    QGridLayout *m_headerLayout = nullptr;
    QLabel *m_title = nullptr;
    QWidget *m_viewSelector = nullptr;
    QTabBar *m_views = nullptr;
    QCheckBox *current_filter = nullptr;

    QStackedWidget *stack = nullptr;
    QWidget *m_footer = nullptr;

    /* Simple view components */
    SPrefsPanel *simple_panels[SPrefsMax] = {};
    bool m_wasVisited[SPrefsMax] = {};

    /* Advanced view components */
    PrefsTree *advanced_tree = nullptr;

    /* Expert view components */
    QWidget *expert_widget = nullptr;
    SearchLineEdit *expert_table_filter = nullptr;
    QCheckBox *expert_table_filter_modified = nullptr;
    ExpertPrefsTable *expert_table = nullptr;
    QLabel *expert_text = nullptr;
    QLabel *expert_longtext = nullptr;

    /* Results of a search */
    SettingsPage *m_results = nullptr;
    QLabel *m_noResults = nullptr;
    SettingsSection *m_advancedResults = nullptr;
    QList<QPointer<SettingsRow>> m_lentRows;
    QSet<QString> m_foundOptions;
    QList<PrefsTreeItem *> m_pendingItems;

private slots:
    void changeExpertDesc( const QModelIndex &, const QModelIndex & );
    void changeSimplePanel( int );
    void expertTableFilterChanged();
    void onlyLoadedToggled();

    void save();
    void cancel();
    void reset();
};

#endif
