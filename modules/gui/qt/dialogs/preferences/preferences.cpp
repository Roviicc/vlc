/*****************************************************************************
 * preferences.cpp : Preferences
 *****************************************************************************
 * Copyright (C) 2006-2007 the VideoLAN team
 *
 * Authors: Clément Stenac <zorglub@videolan.org>
 *          Jean-Baptiste Kempf <jb@videolan.org>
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

#ifdef HAVE_CONFIG_H
# include "config.h"
#endif

#include "dialogs/preferences/preferences.hpp"

#include "expert_view.hpp"
#include "dialogs/preferences/complete_preferences.hpp"
#include "dialogs/preferences/simple_preferences.hpp"
#include "dialogs/dialogs/dialogmodel.hpp"
#include "dialogs/dialogs_provider.hpp"
#include "widgets/native/searchlineedit.hpp"
#include "widgets/native/qvlcframe.hpp"
#include "maininterface/mainctx.hpp"

#include <QApplication>
#include <QHBoxLayout>
#include "util/colorizedsvgicon.hpp"
#include "util/toaster.hpp"
#include "settings_widgets.hpp"

#include <QCheckBox>
#include <QDialogButtonBox>
#include <QFileInfo>
#include <QGridLayout>
#include <QHeaderView>
#include <QKeyEvent>
#include <QLabel>
#include <QMessageBox>
#include <QProcess>
#include <QPushButton>
#include <QScreen>
#include <QScrollArea>
#include <QScrollBar>
#include <QShortcut>
#include <QStackedWidget>
#include <QStyle>
#include <QTabBar>
#include <QTimer>
#include <QToolButton>

#include <vlc_configuration.h>
#include <vlc_modules.h>

namespace {

constexpr int SIDEBAR_WIDTH = 240;
constexpr int MIN_PATTERN_LENGTH = 2;
constexpr int RESULTS_BATCH = 40;

/** Centers the widget like the sections of the pages */
QHBoxLayout *centeredColumn( QWidget *widget, int margin )
{
    QHBoxLayout *layout = new QHBoxLayout;
    layout->setContentsMargins( margin, 0, margin, 0 );
    layout->addStretch( 1 );
    layout->addWidget( widget, 1000 );
    layout->addStretch( 1 );
    return layout;
}

}

PrefsDialog::PrefsDialog( QWindow *parent, qt_intf_t *_p_intf )
            : QVLCDialog( parent, _p_intf )
{
    setWindowTitle( qtr( "Preferences" ) );
    setWindowRole( "vlc-preferences" );
    setWindowModality( Qt::WindowModal );
    setMinimumSize( 760, 480 );

    /* Whether we want it or not, we need to destroy on close to get
       consistency when reset */
    setAttribute( Qt::WA_DeleteOnClose );

    createSidebar();
    createHeader();

    stack = new QStackedWidget( this );

    m_results = new SettingsPage;
    m_noResults = new QLabel( qtr( "No results" ) );
    m_noResults->setProperty( "secondary", true );
    m_results->addWidget( m_noResults );
    stack->addWidget( m_results );
    connect( m_results->scrollArea()->verticalScrollBar(), &QScrollBar::valueChanged, this, [this]( int value )
    {
        if( value + 200 > m_results->scrollArea()->verticalScrollBar()->maximum() )
            addResults();
    } );

    /* Buttons */
    QDialogButtonBox *buttonsBox = new QDialogButtonBox;
    QPushButton *save = new QPushButton( qtr( "&Save" ) );
    save->setToolTip( qtr( "Save and close the dialog" ) );
    QPushButton *cancel = new QPushButton( qtr( "&Cancel" ) );
    buttonsBox->addButton( save, QDialogButtonBox::AcceptRole );
    buttonsBox->addButton( cancel, QDialogButtonBox::RejectRole );
    BUTTONACT( save, &PrefsDialog::save );
    BUTTONACT( cancel, &PrefsDialog::cancel );

    m_footer = new QWidget;
    QHBoxLayout *footerLayout = new QHBoxLayout( m_footer );
    footerLayout->setContentsMargins( 0, 0, 0, 0 );
    footerLayout->addWidget( buttonsBox );

    QFrame *line = new QFrame;
    line->setFrameShape( QFrame::HLine );

    /* Layout  */
    QVBoxLayout *content = new QVBoxLayout;
    content->setContentsMargins( 0, 0, 0, 0 );
    content->setSpacing( 0 );
    content->addSpacing( 24 );
    content->addLayout( centeredColumn( m_header, SettingsPage::SIDE_MARGIN ) );
    content->addSpacing( 12 );
    content->addWidget( stack, 1 );
    content->addWidget( line );
    content->addSpacing( 14 );
    content->addLayout( centeredColumn( m_footer, SettingsPage::SIDE_MARGIN ) );
    content->addSpacing( 14 );

    QHBoxLayout *mainLayout = new QHBoxLayout( this );
    mainLayout->setContentsMargins( 8, 8, 0, 0 );
    mainLayout->setSpacing( 0 );
    QVBoxLayout *sidebarLayout = new QVBoxLayout;
    sidebarLayout->setContentsMargins( 0, 0, 0, 8 );
    sidebarLayout->addWidget( m_sidebar );
    mainLayout->addLayout( sidebarLayout );
    mainLayout->addLayout( content, 1 );

    setView( qBound( 0, static_cast<int>( var_InheritInteger( p_intf, "qt-initial-prefs-view" ) ), 2 ) );
    connect( m_views, &QTabBar::currentChanged, this, &PrefsDialog::setView );

    // the buttons must stay reachable on a small screen
    const QSize available = ( parent && parent->screen() ? parent->screen() : screen() )->availableSize();
    setMinimumSize( minimumSize().boundedTo( available ) );
    QVLCTools::restoreWidgetPosition( p_intf, "Preferences", this, QSize( 1080, 760 ).boundedTo( available ) );
    resize( size().boundedTo( available ) );

    m_categories->setFocus();
}

PrefsDialog::~PrefsDialog()
{
    clearResults();
    module_list_free( p_list );
}

void PrefsDialog::createSidebar()
{
    m_sidebar = new QFrame;
    m_sidebar->setProperty( "sidebar", true );
    m_sidebar->setFixedWidth( SIDEBAR_WIDTH );

    QToolButton *back = new QToolButton;
    back->setIcon( ColorizedSvgIcon::colorizedIconForWidget( isRightToLeft() ? ":/menu/arrow_right.svg" : ":/menu/arrow_left.svg", back ) );
    back->setIconSize( QSize( 20, 20 ) );
    back->setToolTip( qtr( "Back" ) );
    back->setAccessibleName( qtr( "Back" ) );
    back->setFocusPolicy( Qt::TabFocus );
    connect( back, &QToolButton::clicked, this, &PrefsDialog::reject );

    QLabel *title = new QLabel( qtr( "Preferences" ) );
    title->setProperty( "sectionTitle", true );

    m_search = new SearchLineEdit;
    m_search->setProperty( "search", true );
    m_search->setAccessibleName( qtr( "Search" ) );
    m_search->setShortcutHint( QKeySequence( Qt::CTRL | Qt::Key_K ) );

    m_searchTimer = new QTimer( this );
    m_searchTimer->setSingleShot( true );
    m_searchTimer->setInterval( 200 );
    connect( m_searchTimer, &QTimer::timeout, this, &PrefsDialog::search );
    connect( m_search, &SearchLineEdit::textChanged, m_searchTimer, QOverload<>::of( &QTimer::start ) );

    const auto focusSearch = [this]()
    {
        m_search->setFocus( Qt::ShortcutFocusReason );
        m_search->selectAll();
    };
    connect( new QShortcut( QKeySequence( Qt::CTRL | Qt::Key_K ), this ), &QShortcut::activated, this, focusSearch );
    connect( new QShortcut( QKeySequence( QKeySequence::Find ), this ), &QShortcut::activated, this, [this, focusSearch]()
    {
        if( stack->currentWidget() == expert_widget && expert_table_filter )
            expert_table_filter->setFocus( Qt::ShortcutFocusReason );
        else
            focusSearch();
    } );

    m_navigation = new QStackedWidget;
    m_categories = new SPrefsCatList( p_intf, m_navigation );
    m_navigation->addWidget( m_categories );
    connect( m_categories, &SPrefsCatList::currentItemChanged, this, &PrefsDialog::changeSimplePanel );

    QFrame *line = new QFrame;
    line->setFrameShape( QFrame::HLine );

    QToolButton *reset = new QToolButton;
    reset->setProperty( "nav", true );
    reset->setIcon( ColorizedSvgIcon::colorizedIconForWidget( ":/menu/reset.svg", reset ) );
    reset->setIconSize( QSize( 28, 20 ) );
    reset->setText( qtr( "&Reset Preferences" ) );
    reset->setToolButtonStyle( Qt::ToolButtonTextBesideIcon );
    reset->setSizePolicy( QSizePolicy::Expanding, QSizePolicy::Fixed );
    reset->setFocusPolicy( Qt::TabFocus );
    connect( reset, &QToolButton::clicked, this, &PrefsDialog::reset );

    QHBoxLayout *titleLayout = new QHBoxLayout;
    titleLayout->setSpacing( 8 );
    titleLayout->addWidget( back );
    titleLayout->addWidget( title, 1 );

    QVBoxLayout *layout = new QVBoxLayout( m_sidebar );
    layout->setContentsMargins( 9, 13, 9, 9 );
    layout->setSpacing( 8 );
    layout->addLayout( titleLayout );
    layout->addSpacing( 4 );
    layout->addWidget( m_search );
    layout->addSpacing( 4 );
    layout->addWidget( m_navigation, 1 );
    layout->addWidget( line );
    layout->addWidget( reset );
}

void PrefsDialog::createHeader()
{
    m_header = new QWidget;

    m_title = new QLabel;
    m_title->setProperty( "pageTitle", true );
    m_title->setWordWrap( true );
    m_title->setSizePolicy( QSizePolicy::Expanding, QSizePolicy::Preferred );

    /* View (panel) selection */
    QLabel *label = new QLabel( qtr( "Show settings" ) );
    label->setProperty( "secondary", true );

    m_views = new QTabBar;
    m_views->setAccessibleName( label->text() );
    m_views->addTab( qtr( "Simple" ) );
    m_views->setTabToolTip( SIMPLE, qtr( "Switch to simple preferences view" ) );
    m_views->addTab( qtr( "All" ) );
    m_views->setTabToolTip( ADVANCED, qtr( "Switch to full preferences view" ) );
    m_views->addTab( qtr( "Expert" ) );
    m_views->setTabToolTip( EXPERT, qtr( "Switch to expert preferences view" ) );
    m_views->setSizePolicy( QSizePolicy::Fixed, QSizePolicy::Fixed );

    m_viewSelector = new QWidget;
    QHBoxLayout *selectorLayout = new QHBoxLayout( m_viewSelector );
    selectorLayout->setContentsMargins( 0, 0, 0, 0 );
    selectorLayout->setSpacing( 8 );
    selectorLayout->addWidget( label );
    selectorLayout->addWidget( m_views );

    current_filter = new QCheckBox( qtr("Only show current") );
    current_filter->setToolTip(
                qtr("Only show modules related to current playback") );
    current_filter->hide();
    connect( current_filter, &QtCheckboxChanged, this, &PrefsDialog::onlyLoadedToggled );

    m_headerLayout = new QGridLayout( m_header );
    m_headerLayout->setContentsMargins( 0, 0, 0, 0 );
    m_headerLayout->setHorizontalSpacing( 16 );
    m_headerLayout->setVerticalSpacing( 12 );
    m_headerLayout->setColumnStretch( 0, 1 );
    m_headerLayout->addWidget( m_title, 0, 0 );
    m_headerLayout->addWidget( m_viewSelector, 0, 1 );
    m_headerLayout->addWidget( current_filter, 2, 0, 1, 2 );
}

/* A long title pushes the view selection below it */
void PrefsDialog::updateHeader()
{
    const int width = this->width() - SIDEBAR_WIDTH - 2 * SettingsPage::SIDE_MARGIN - 8;
    const int column = ( stack->currentWidget() == expert_widget ) ? width
                                                                    : qMin( width, int( SettingsPage::COLUMN_WIDTH ) );
    const int title = m_title->fontMetrics().horizontalAdvance( m_title->text() );
    const bool isBeside = title + 24 + m_viewSelector->sizeHint().width() <= column;

    int row, dummy;
    m_headerLayout->getItemPosition( m_headerLayout->indexOf( m_viewSelector ), &row, &dummy, &dummy, &dummy );
    if( ( row == 0 ) == isBeside )
        return;

    m_headerLayout->removeWidget( m_viewSelector );
    if( isBeside )
        m_headerLayout->addWidget( m_viewSelector, 0, 1 );
    else
        m_headerLayout->addWidget( m_viewSelector, 1, 0, 1, 2, Qt::AlignLeading );
}

void PrefsDialog::resizeEvent( QResizeEvent *event )
{
    QVLCDialog::resizeEvent( event );
    updateHeader();
}

bool PrefsDialog::event( QEvent *event )
{
    const bool ret = QVLCDialog::event( event );
    // the size of the title is only known with its style
    if( event->type() == QEvent::Polish || event->type() == QEvent::StyleChange || event->type() == QEvent::Show )
        updateHeader();
    return ret;
}

void PrefsDialog::createAdvancedView()
{
    if( advanced_tree )
        return;

    if ( !p_list )
        p_list = module_list_get( &count );

    advanced_tree = new PrefsTree( p_intf, m_navigation, p_list, count );
    m_navigation->addWidget( advanced_tree );
    advanced_tree->setCurrentItem( advanced_tree->topLevelItem( 0 ) );

    connect( advanced_tree, &PrefsTree::currentItemChanged, this, [this]( QTreeWidgetItem *item )
    {
        if( !item || m_view != ADVANCED )
            return;
        // the tree stays filtered, to see the other places
        if( stack->currentWidget() == m_results )
            clearResults();
        showPage();
    } );
}

void PrefsDialog::createExpertView()
{
    if( expert_table )
        return;

    if ( !p_list )
        p_list = module_list_get( &count );

    expert_widget = new QWidget;
    QGridLayout *layout = new QGridLayout( expert_widget );
    layout->setContentsMargins( SettingsPage::SIDE_MARGIN, 4, SettingsPage::SIDE_MARGIN, 16 );
    layout->setHorizontalSpacing( 16 );
    layout->setVerticalSpacing( 12 );

    expert_table_filter = new SearchLineEdit( expert_widget );
    expert_table_filter->setAccessibleName( qtr( "Search" ) );
    expert_table_filter_modified = new QCheckBox( qtr( "Modified only" ), expert_widget );

    ExpertPrefsTableModel *table_model = new ExpertPrefsTableModel( p_list, count, this );
    expert_table = new ExpertPrefsTable( expert_widget );
    expert_table->setModel( table_model );
    expert_table->header()->resizeSection( ExpertPrefsTableModel::NameField, 340 );

    expert_text = new QLabel;
    expert_text->setProperty( "strong", true );
    expert_text->setWordWrap( true );
    expert_longtext = new QLabel;
    expert_longtext->setProperty( "secondary", true );
    expert_longtext->setWordWrap( true );
    // the table must not move when another option is selected
    expert_longtext->setMinimumHeight( 40 );
    expert_longtext->setAlignment( Qt::AlignTop | Qt::AlignLeading );

    layout->addWidget( expert_table_filter, 0, 0 );
    layout->addWidget( expert_table_filter_modified, 0, 1 );
    layout->addWidget( expert_table, 1, 0, 1, 2 );
    layout->addWidget( expert_text, 2, 0, 1, 2 );
    layout->addWidget( expert_longtext, 3, 0, 1, 2 );
    layout->setRowStretch( 1, 1 );
    layout->setColumnStretch( 0, 1 );

    connect( expert_table->selectionModel(), &QItemSelectionModel::currentChanged,
             this, &PrefsDialog::changeExpertDesc );
    connect( expert_table_filter, &SearchLineEdit::textChanged,
             this, &PrefsDialog::expertTableFilterChanged );
    connect( expert_table_filter_modified, &QCheckBox::toggled,
             this, &PrefsDialog::expertTableFilterChanged );

    /* Set initial selection */
    expert_table->setCurrentIndex(
            expert_table->model()->index( 0, 0, QModelIndex() ) );

    stack->addWidget( expert_widget );
}

SPrefsPanel *PrefsDialog::simplePanel( int number )
{
    if( !simple_panels[number] )
    {
        simple_panels[number] = new SPrefsPanel( p_intf, stack, number );
        stack->addWidget( simple_panels[number] );
    }
    return simple_panels[number];
}

SettingsPage *PrefsDialog::advancedPanel( PrefsTreeItem *item )
{
    if( !item->panel )
    {
        item->panel = new AdvPrefsPanel( p_intf, stack, item );
        stack->addWidget( item->panel );
    }
    return item->panel;
}

void PrefsDialog::setView( int view )
{
    m_view = static_cast<View>( view );

    {
        const QSignalBlocker blocker( m_views );
        m_views->setCurrentIndex( view );
    }

    // the results are the same ones in every view
    clearResults();
    if( !m_search->text().isEmpty() )
    {
        m_search->clear();
        m_searchTimer->stop();
        if( advanced_tree )
            advanced_tree->filter( QString() );
    }

    switch( m_view )
    {
    case SIMPLE:
        setWindowTitle( qtr( "Simple Preferences" ) );
        break;
    case ADVANCED:
        createAdvancedView();
        setWindowTitle( qtr( "Advanced Preferences" ) );
        break;
    case EXPERT:
        createExpertView();
        setWindowTitle( qtr( "Expert Preferences" ) );
        break;
    }

    if( m_view == ADVANCED )
        m_navigation->setCurrentWidget( advanced_tree );
    else
        m_navigation->setCurrentWidget( m_categories );

    showPage();
}

/* Displays the page of the current view */
void PrefsDialog::showPage()
{
    QWidget *page = nullptr;
    QString title;

    switch( m_view )
    {
    case SIMPLE:
        m_wasVisited[m_simpleNumber] = true;
        page = simplePanel( m_simpleNumber );
        title = simple_panels[m_simpleNumber]->title();
        break;
    case ADVANCED:
    {
        SettingsPage *panel = advancedPanel( static_cast<PrefsTreeItem *>( advanced_tree->currentItem() ) );
        page = panel;
        title = panel->title();
        break;
    }
    case EXPERT:
        page = expert_widget;
        title = qtr( "Expert" );
        break;
    }

    m_categories->setCurrent( m_view == SIMPLE ? m_simpleNumber : -1 );
    current_filter->setVisible( m_view == ADVANCED );

    m_title->setText( title );
    stack->setCurrentWidget( page );
    QVLCTools::setTabOrderAfter( this, page, m_footer );

    const int width = ( m_view == EXPERT ) ? QWIDGETSIZE_MAX : int( SettingsPage::COLUMN_WIDTH );
    m_header->setMaximumWidth( width );
    m_footer->setMaximumWidth( width );
    updateHeader();
}

/* Switching from on simple panel to another */
void PrefsDialog::changeSimplePanel( int number )
{
    m_simpleNumber = number;
    if( m_view != SIMPLE || !m_search->text().isEmpty() )
        setView( SIMPLE );
    else
        showPage();
}

/*
 * Search in the settings of every page
 *
 * The rows are the ones of the pages, they are only lent to the page of the
 * results: there is one place where the value is edited.
 */
void PrefsDialog::search()
{
    const QString pattern = m_search->text().trimmed();

    clearResults();

    if( advanced_tree )
        advanced_tree->filter( pattern );

    if( pattern.length() < MIN_PATTERN_LENGTH )
    {
        showPage();
        return;
    }

    SettingsSection *simpleResults = m_results->addSection( qtr( "Simple" ) );
    const auto categories = m_categories->categories();
    for( const int number : categories )
    {
        const auto rows = simplePanel( number )->rows();
        for( SettingsRow *row : rows )
        {
            // not the ones which are not available
            if( ( row->isHidden() && row->testAttribute( Qt::WA_WState_ExplicitShowHide ) ) || !row->matches( pattern ) )
                continue;
            const auto names = row->optionNames();
            for( const QString &name : names )
                m_foundOptions.insert( name );
            row->lend( simpleResults );
            row->setContext( m_categories->title( number ) );
            m_lentRows.append( row );
        }
    }

    createAdvancedView();
    m_advancedResults = m_results->addSection( qtr( "All" ) );
    m_pendingItems = advanced_tree->itemsWithOption( pattern );
    addResults();

    m_noResults->setVisible( m_lentRows.isEmpty() );
    m_categories->setCurrent( -1 );
    current_filter->hide();
    m_title->setText( qtr( "Results for \"%1\"" ).arg( pattern ) );
    m_header->setMaximumWidth( SettingsPage::COLUMN_WIDTH );
    m_footer->setMaximumWidth( SettingsPage::COLUMN_WIDTH );
    stack->setCurrentWidget( m_results );
    QVLCTools::setTabOrderAfter( this, m_results, m_footer );
    updateHeader();
}

void PrefsDialog::addResults()
{
    if( !m_advancedResults )
        return;

    const QString pattern = m_search->text().trimmed();
    int added = 0;
    while( added < RESULTS_BATCH && !m_pendingItems.isEmpty() )
    {
        PrefsTreeItem *item = m_pendingItems.takeFirst();
        const auto rows = advancedPanel( item )->rows();
        for( SettingsRow *row : rows )
        {
            if( !row->matches( pattern ) || m_foundOptions.contains( row->optionNames().value( 0 ) ) )
                continue;
            row->lend( m_advancedResults );
            row->setContext( item->name );
            m_lentRows.append( row );
            ++added;
        }
    }
}

void PrefsDialog::clearResults()
{
    // in the reverse order, to find the right place
    for( auto it = m_lentRows.crbegin(); it != m_lentRows.crend(); ++it )
    {
        if( *it )
            ( *it )->takeBack();
    }
    m_lentRows.clear();
    m_foundOptions.clear();
    m_pendingItems.clear();
    m_advancedResults = nullptr;
    m_results->clear();
}

/* Changing from one Expert item description to another */
void PrefsDialog::changeExpertDesc( const QModelIndex &current, const QModelIndex &previous )
{
    Q_UNUSED( previous );
    if( !current.isValid() )
       return;
    ExpertPrefsTableItem *item = expert_table->myModel()->itemAt( current );

    expert_text->setText( item->getTitle() );
    expert_longtext->setText( item->getDescription() );
}

/* Actual apply and save for the preferences */
void PrefsDialog::save()
{
    /* Every view is saved. When an option was modified in several of them,
     * the last modification is the one to keep. */
    QHash<QString, quint64> edits;
    const auto addEdits = [&edits]( const SettingsPage *page )
    {
        const auto rows = page->rows();
        for( const SettingsRow *row : rows )
        {
            if( !row->isModified() )
                continue;
            const auto names = row->optionNames();
            for( const QString &name : names )
                edits.insert( name, qMax( edits.value( name ), row->lastEdit() ) );
        }
    };

    msg_Dbg( p_intf, "Saving the simple preferences" );
    for( int i = 0 ; i < SPrefsMax; i++ )
    {
        SPrefsPanel *panel = simple_panels[i];
        if( !panel )
            continue;

        addEdits( panel );

        // some are only created to search in them
        if( m_wasVisited[i] || panel->isModified() )
            panel->apply();
    }

    if( advanced_tree )
    {
        msg_Dbg( p_intf, "Saving the advanced preferences" );
        const auto items = advanced_tree->itemsWithPanel();
        for( PrefsTreeItem *item : items )
        {
            item->panel->apply( edits );
            addEdits( item->panel );
        }
    }

    if( expert_table )
    {
        msg_Dbg( p_intf, "Saving the expert preferences" );
        expert_table->myModel()->setOtherEdits( edits );
        expert_table->applyAll();
    }

    /* Save to file */
    if( config_SaveConfigFile( p_intf ) != 0 )
    {
        const QString directory = QVLCUserDir( VLC_CONFIG_DIR );
        Toaster::getInstance()->showError(
            qtr( "VLC can't save your preferences" ),
            QFileInfo( directory ).isWritable() ? qtr( "Preferences file could not be saved" )
                                                : qtr( "VLC may not write to %1." ).arg( directory ) );
    }

    if( p_intf->p_mi )
        p_intf->p_mi->reloadPrefs();

    QVLCTools::saveWidgetPosition( p_intf, "Preferences", this );
    m_isClosing = true;
    accept();
}

QStringList PrefsDialog::modifiedTitles() const
{
    QStringList titles;
    for( const SPrefsPanel *panel : simple_panels )
    {
        if( panel )
            titles += panel->modifiedTitles();
    }
    if( advanced_tree )
    {
        const auto items = advanced_tree->itemsWithPanel();
        for( const PrefsTreeItem *item : items )
            titles += item->panel->modifiedTitles();
    }
    if( expert_table )
        titles += expert_table->myModel()->modifiedNames();
    titles.removeDuplicates();
    return titles;
}

/* The window is closed without any answer about the modifications */
void PrefsDialog::reject()
{
    // Another window waits for an answer, to choose a folder for example. It can't
    // outlive this one, which the shortcut of the preferences also closes.
    QWidget *modal = QApplication::activeModalWidget();
    if( modal && modal != this && modal->isVisible() )
    {
        modal->raise();
        modal->activateWindow();
        return;
    }

    if( m_isClosing )
    {
        QVLCDialog::reject();
        return;
    }

    QStringList titles = modifiedTitles();
    if( titles.isEmpty() )
    {
        cancel();
        return;
    }

    constexpr int MAX_TITLES = 8;
    if( titles.count() > MAX_TITLES )
    {
        titles.resize( MAX_TITLES );
        titles.append( QStringLiteral( "…" ) );
    }

    QMessageBox question( this );
    question.setWindowTitle( qtr( "Preferences" ) );
    question.setText( qtr( "Save your changes?" ) );
    question.setInformativeText( titles.join( '\n' ) );
    QPushButton *discard = question.addButton( qtr( "Don't save" ), QMessageBox::ActionRole );
    QPushButton *stay = question.addButton( QMessageBox::Cancel );
    QPushButton *confirm = question.addButton( qtr( "&Save" ), QMessageBox::AcceptRole );
    question.setDefaultButton( confirm );
    question.setEscapeButton( stay );
    question.exec();

    if( question.clickedButton() == confirm )
        save();
    else if( question.clickedButton() == discard )
        cancel();
}

/* Forget what was modified */
void PrefsDialog::cancel()
{
    QVLCTools::saveWidgetPosition( p_intf, "Preferences", this );
    m_isClosing = true;
    QVLCDialog::reject();
}

void PrefsDialog::keyPressEvent( QKeyEvent *event )
{
    switch( event->key() )
    {
    case Qt::Key_Enter:
    case Qt::Key_Return:
        // must not save when a field is validated
        event->accept();
        return;
    case Qt::Key_Escape:
        // leave the search first
        if( !m_search->text().isEmpty() )
        {
            m_search->clear();
            m_searchTimer->stop();
            search();
            event->accept();
            return;
        }
        break;
    default:
        break;
    }
    QVLCDialog::keyPressEvent( event );
}

/* Reset all the preferences, when you click the button */
void PrefsDialog::reset()
{
    if( !DialogsProvider::getInstance()->confirmDestruction(
                qtr( "Are you sure you want to reset your VLC media player preferences?" ),
                qtr( "You lose every setting you changed, your hotkeys and your toolbar. "
                     "Your files, playlists and Media Library stay." ),
                qtr( "Reset Preferences" ) ) )
        return;

    config_ResetAll();
    config_SaveConfigFile( p_intf );
    getSettings()->clear();
    p_intf->preferencesResetPending = true;

#ifdef _WIN32
    simplePanel( SPrefsInterface )->cleanLang();
#endif

    // the values of the pages are the ones from before
    for( SPrefsPanel *panel : simple_panels )
    {
        if( panel )
            panel->keepCurrentValues();
    }

    if( p_intf->p_mi )
    {
        p_intf->p_mi->reloadPrefs();
        p_intf->p_mi->reloadFromSettings();
    }

    askToRestart();

    m_isClosing = true;
    QVLCDialog::reject();
}

void PrefsDialog::askToRestart()
{
    QMessageBox question( this );
    question.setWindowTitle( qtr( "Restart Required" ) );
    question.setText( qtr( "VLC needs to be restarted for the reset to take full effect.\n\nRestart now?" ) );
    question.setStandardButtons( QMessageBox::Yes | QMessageBox::No );
    question.setDefaultButton( QMessageBox::Yes );

    if( question.exec() != QMessageBox::Yes )
    {
        // User chose not to restart - clear the flag
        p_intf->preferencesResetPending = false;
        return;
    }

    connect( qApp, &QCoreApplication::aboutToQuit, qApp, []()
    {
        QProcess::startDetached( QCoreApplication::applicationFilePath(), {} );
    } );

    if( p_intf->p_mi )
        emit p_intf->p_mi->askToQuit();
}

void PrefsDialog::expertTableFilterChanged()
{
    expert_table->filter( expert_table_filter->text(), expert_table_filter_modified->isChecked() );
}

void PrefsDialog::onlyLoadedToggled()
{
    advanced_tree->setLoadedOnly( current_filter->isChecked() );
}
