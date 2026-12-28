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

#ifdef HAVE_CONFIG_H
# include "config.h"
#endif

#include "firstrunwizard.hpp"

#include "dialogs/preferences/settings_widgets.hpp"
#include "maininterface/mainctx.hpp"
#include "medialibrary/medialib.hpp"
#include "medialibrary/mlfoldersmodel.hpp"
#include "util/colorizedsvgicon.hpp"
#include "widgets/native/mlfolderseditor.hpp"

#include <QCheckBox>
#include <QDialogButtonBox>
#include <QDir>
#include <QFileDialog>
#include <QFrame>
#include <QHBoxLayout>
#include <QLabel>
#include <QPushButton>
#include <QScrollArea>
#include <QStackedWidget>
#include <QVBoxLayout>

#include <vlc_configuration.h>
#include <vlc_url.h>
#include <vlc_cxx_helpers.hpp>

namespace {

QLabel *createTitle( const QString &text )
{
    const auto title = new QLabel( text );
    title->setProperty( "title", true );
    title->setWordWrap( true );
    return title;
}

/// the content scrolls when the window is small
QWidget *createPage( QLayout *layout )
{
    layout->setContentsMargins( 0, 0, 24, 0 );
    layout->setSpacing( 20 );

    const auto content = new QWidget;
    content->setLayout( layout );

    const auto area = new QScrollArea;
    area->setFrameStyle( QFrame::NoFrame );
    area->setWidgetResizable( true );
    area->setHorizontalScrollBarPolicy( Qt::ScrollBarAlwaysOff );
    area->setFocusPolicy( Qt::NoFocus );
    area->setWidget( content );
    return area;
}

}

FirstRunWizard::FirstRunWizard( qt_intf_t *_p_intf )
    : QVLCDialog( static_cast<QWindow *>( nullptr ), _p_intf )
{
    setWindowTitle( qtr( "Welcome" ) );
    setWindowRole( "vlc-welcome" );
    setWindowModality( Qt::WindowModal );

    const auto cone = new QLabel;
    {
        constexpr int CONE_SIZE = 88;
        QPixmap pixmap( ":/logo/vlc256.png" );
        pixmap = pixmap.scaledToHeight( CONE_SIZE * devicePixelRatio(), Qt::SmoothTransformation );
        pixmap.setDevicePixelRatio( devicePixelRatio() );
        cone->setPixmap( pixmap );
    }

    const auto welcome = new QLabel( qtr( "Welcome" ) );
    welcome->setProperty( "pageTitle", true );

    const auto side = new QVBoxLayout;
    side->setSpacing( 12 );
    side->addWidget( cone );
    side->addWidget( welcome );
    side->addStretch();

    m_pages = new QStackedWidget;
    m_pages->addWidget( createPrivacyPage() );
    if( p_intf->p_mi && p_intf->p_mi->getMediaLibrary() )
        m_pages->addWidget( createFolderPage() );

    const auto content = new QHBoxLayout;
    content->setContentsMargins( 48, 40, 24, 16 );
    content->setSpacing( 56 );
    content->addLayout( side );
    content->addWidget( m_pages, 1 );

    const auto line = new QFrame;
    line->setFrameShape( QFrame::HLine );

    m_backButton = new QPushButton( qtr( "Back" ) );
    m_nextButton = new QPushButton;
    m_nextButton->setDefault( true );

    const auto buttons = new QDialogButtonBox;
    buttons->setContentsMargins( 48, 14, 48, 14 );
    buttons->addButton( m_backButton, QDialogButtonBox::RejectRole );
    buttons->addButton( m_nextButton, QDialogButtonBox::AcceptRole );
    connect( m_backButton, &QPushButton::clicked, this, [this]() { showPage( PRIVACY_PAGE ); } );
    connect( m_nextButton, &QPushButton::clicked, this, &FirstRunWizard::next );

    const auto layout = new QVBoxLayout( this );
    layout->setContentsMargins( 0, 0, 0, 0 );
    layout->setSpacing( 0 );
    layout->addLayout( content, 1 );
    layout->addWidget( line );
    layout->addWidget( buttons );

    resize( 940, 600 );
    showPage( PRIVACY_PAGE );
}

QWidget *FirstRunWizard::createPrivacyPage()
{
    const auto policy = new QLabel( qtr( "<p>In order to protect your privacy, <i>VLC media player</i> "
        "does <b>not</b> collect personal data or transmit them, "
        "not even in anonymized form, to anyone."
        "</p>\n"
        "<p>Nevertheless, <i>VLC</i> is able to automatically retrieve "
        "information about the media in your play queue from third party "
        "Internet-based services. This includes cover art, track names, "
        "artist names and other meta-data."
        "</p>\n"
        "<p>Consequently, this may entail identifying some of your media files to third party "
        "entities. Therefore the <i>VLC</i> developers require your express "
        "consent for the media player to access the Internet automatically."
        "</p>\n" ) );
    policy->setTextFormat( Qt::RichText );
    policy->setWordWrap( true );

    // off until someone says yes
    m_networkAccess = new QCheckBox( qtr( "Allow metadata network access" ) );

    const auto section = new SettingsSection;
    section->add( m_networkAccess );

    const auto layout = new QVBoxLayout;
    layout->addWidget( createTitle( qtr( "Privacy and Network Access Policy" ) ) );
    layout->addWidget( policy );
    layout->addWidget( section );
    layout->addStretch();
    return createPage( layout );
}

QWidget *FirstRunWizard::createFolderPage()
{
    const auto model = new MLFoldersModel( this );
    model->setCtx( p_intf->p_mi );

    m_folders = new MLFoldersEditor;
    m_folders->setMLFoldersModel( model );

    const auto add = new QPushButton( qtr( "Add scanned folder" ) );
    add->setIcon( ColorizedSvgIcon::colorizedIconForWidget( ":/menu/folder_add.svg", add ) );
    add->setAutoDefault( false );
    connect( add, &QPushButton::clicked, this, &FirstRunWizard::addFolder );

    const auto layout = new QVBoxLayout;
    layout->addWidget( createTitle( qtr( "Folders scanned by the Media Library" ) ) );
    layout->addWidget( m_folders );
    layout->addWidget( add, 0, Qt::AlignLeading );
    layout->addStretch();
    return createPage( layout );
}

void FirstRunWizard::showPage( int index )
{
    if( index == FOLDER_PAGE )
        addDefaultFolders();

    m_pages->setCurrentIndex( index );
    m_backButton->setVisible( index > 0 );
    m_nextButton->setText( index + 1 < m_pages->count() ? qtr( "Next" ) : qtr( "Finish" ) );
    m_nextButton->setFocus();
}

void FirstRunWizard::next()
{
    if( m_pages->currentIndex() + 1 < m_pages->count() )
    {
        showPage( m_pages->currentIndex() + 1 );
        return;
    }

    if( m_folders )
        m_folders->commit();
    finish( m_networkAccess->isChecked() );
    accept();
}

void FirstRunWizard::reject()
{
    finish( false );
    QVLCDialog::reject();
}

void FirstRunWizard::finish( bool allowNetwork )
{
    config_PutInt( "metadata-network-access", allowNetwork );
    config_PutInt( "qt-privacy-ask", 0 );

    assert( p_intf->p_mi );
    if( p_intf->p_mi->getMediaLibrary() )
        p_intf->p_mi->getMediaLibrary()->reload();

    p_intf->p_mi->reloadPrefs();
    config_SaveConfigFile( p_intf );
}

void FirstRunWizard::addFolder()
{
    const QUrl folder = QFileDialog::getExistingDirectoryUrl( this, qtr("Choose a folder to add to the Media Library"),
                                                              QUrl::fromLocalFile( QDir::homePath() ) );

    if( !folder.isEmpty() && !m_folders->contains( folder ) )
        m_folders->add( folder );
}

/// the folders of the system, unless there are already some
void FirstRunWizard::addDefaultFolders()
{
    if( m_folders->rowCount() || m_folders->isModified() )
        return;

    for( const auto target : { VLC_VIDEOS_DIR, VLC_MUSIC_DIR } )
    {
        const auto folder = vlc::wrap_cptr( config_GetUserDir( target ) );
        if( !folder )
            continue;
        const auto mrl = vlc::wrap_cptr( vlc_path2uri( folder.get(), nullptr ) );
        if( mrl && !m_folders->contains( QUrl( mrl.get() ) ) )
            m_folders->add( QUrl( mrl.get() ) );
    }
}
