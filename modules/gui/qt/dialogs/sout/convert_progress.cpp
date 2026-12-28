/*****************************************************************************
 * Copyright (C) 2025 VLC authors and VideoLAN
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

#include "dialogs/sout/convert_progress.hpp"

#include "player/player_controller.hpp"
#include "playlist/playlist_controller.hpp"
#include "dialogs/dialogs/dialogmodel.hpp"

#include <QBoxLayout>
#include <QDialogButtonBox>
#include <QFrame>
#include <QLabel>
#include <QLocale>
#include <QProgressBar>
#include <QPushButton>
#include <QScrollArea>
#include <QStyle>

#include <vlc_playlist.h>

#include <algorithm>
#include <cmath>

namespace {

constexpr int PROGRESS_STEPS = 1000;

// the first seconds say nothing about the rest
constexpr int MIN_ELAPSED = 3000;
constexpr double MIN_PROGRESS = 0.01;

}

ConvertProgressDialog::ConvertProgressDialog( QWindow *parent, qt_intf_t *_p_intf )
    : QVLCDialog( parent, _p_intf )
{
    setWindowTitle( qtr( "Convert" ) );
    setWindowRole( "vlc-convert-progress" );

    const auto box = new QFrame;
    m_layout = new QVBoxLayout( box );
    m_layout->setContentsMargins( 16, 16, 16, 16 );
    m_layout->setSpacing( 24 );
    m_layout->addStretch();

    const auto area = new QScrollArea;
    area->setProperty( "settingsBox", true );
    area->setWidgetResizable( true );
    area->setHorizontalScrollBarPolicy( Qt::ScrollBarAlwaysOff );
    area->setWidget( box );

    m_folder = new QLabel;
    m_folder->setProperty( "small", true );
    m_folder->setTextFormat( Qt::PlainText );
    m_folder->setWordWrap( true );

    m_button = new QPushButton;
    m_button->setAutoDefault( false );
    connect( m_button, &QPushButton::clicked, this, &ConvertProgressDialog::cancel );

    const auto buttonBox = new QDialogButtonBox;
    buttonBox->addButton( m_button, QDialogButtonBox::RejectRole );

    const auto layout = new QVBoxLayout( this );
    layout->setContentsMargins( 24, 20, 24, 20 );
    layout->setSpacing( 16 );
    layout->addWidget( area, 1 );
    layout->addWidget( m_folder );
    layout->addWidget( buttonBox );

    connect( THEMIM, &PlayerController::inputChanged, this, &ConvertProgressDialog::onInputChanged );
    connect( THEMIM, &PlayerController::positionChanged, this, &ConvertProgressDialog::onPositionChanged );
    connect( THEMIM, &PlayerController::currentMediaStopping, this, &ConvertProgressDialog::onStopping );

    if( const auto errors = DialogErrorModel::getInstance() )
        connect( errors, &DialogErrorModel::countChanged, this, &ConvertProgressDialog::onError );

    updateButton();
    resize( 504, 320 );
}

void ConvertProgressDialog::addFile( const SharedInputItem &item, const QString &name, const QString &folder )
{
    if( !isRunning() )
        clear();

    File file;
    file.item = item;
    file.name = name;

    file.row = new QWidget;

    const auto title = new QLabel;
    title->setTextFormat( Qt::PlainText );
    title->setToolTip( name );
    title->setText( title->fontMetrics().elidedText( name, Qt::ElideMiddle, 280 ) );
    file.status = new QLabel;

    file.progress = new QProgressBar;
    file.progress->setRange( 0, PROGRESS_STEPS );
    file.progress->setTextVisible( false );
    file.progress->setProperty( "thin", true );
    file.progress->setAccessibleName( name );

    file.reason = new QLabel;
    file.reason->setProperty( "small", true );
    file.reason->setTextFormat( Qt::PlainText );
    file.reason->setWordWrap( true );
    file.reason->hide();

    const auto texts = new QHBoxLayout;
    texts->addWidget( title, 1 );
    texts->addWidget( file.status );

    const auto rowLayout = new QVBoxLayout( file.row );
    rowLayout->setContentsMargins( 0, 0, 0, 0 );
    rowLayout->setSpacing( 8 );
    rowLayout->addLayout( texts );
    rowLayout->addWidget( file.progress );
    rowLayout->addWidget( file.reason );

    // the last one is the stretch
    m_layout->insertWidget( m_layout->count() - 1, file.row );

    m_folder->setText( folder );

    m_files.append( file );
    updateFile( m_files.last() );
    updateButton();
}

bool ConvertProgressDialog::isRunning() const
{
    return std::any_of( m_files.cbegin(), m_files.cend(), []( const File &file ) {
        return file.state == Waiting || file.state == Running;
    } );
}

QString ConvertProgressDialog::currentFile() const
{
    for( const File &file : m_files )
        if( file.state == Running )
            return file.position > 0. ? QStringLiteral( "%1, %2" ).arg( file.name, percentage( file ) ) : file.name;

    for( const File &file : m_files )
        if( file.state == Waiting )
            return file.name;

    return {};
}

void ConvertProgressDialog::clear()
{
    for( const File &file : m_files )
        delete file.row;
    m_files.clear();
}

void ConvertProgressDialog::onInputChanged()
{
    const input_item_t *current = THEMIM->getInput();

    for( File &file : m_files )
    {
        if( file.state == Waiting && file.item.get() == current )
        {
            file.state = Running;
            updateFile( file );
        }
    }
}

void ConvertProgressDialog::onPositionChanged( double position )
{
    const input_item_t *current = THEMIM->getInput();

    for( File &file : m_files )
    {
        if( file.state != Running || file.item.get() != current )
            continue;

        if( !file.timer.isValid() )
        {
            file.timer.start();
            file.startPosition = position;
        }
        file.position = position;
        updateFile( file );
    }
}

void ConvertProgressDialog::onStopping( const SharedInputItem &item, bool completed )
{
    for( File &file : m_files )
    {
        if( file.item != item || file.state == Done || file.state == Failed )
            continue;

        file.state = completed && file.error.isEmpty() ? Done : Failed;
        updateFile( file );
        // playing it again would convert it again
        removeFromQueue( item );
    }
    updateButton();
}

void ConvertProgressDialog::onError()
{
    const auto errors = DialogErrorModel::getInstance();
    const QModelIndex index = errors->index( errors->count() - 1, 0 );
    if( !index.isValid() )
        return;

    // the errors of other things don't matter for the file
    if( errors->data( index, DialogErrorModel::DIALOG_TITLE ).toString() != qtr( "Streaming / Transcoding failed" ) )
        return;

    const auto file = std::find_if( m_files.begin(), m_files.end(), []( const File &f ) {
        return f.state == Running;
    } );
    if( file == m_files.end() || !file->error.isEmpty() )
        return;

    file->error = errors->data( index, DialogErrorModel::DIALOG_TEXT ).toString();

    // The file can't be written, for example because the disk is full: the rest would be lost.
    // Other errors can be about the subtitles alone, so the conversion goes on.
    if( file->error.startsWith( file->name + QLatin1Char( ':' ) ) )
    {
        file->state = Failed;
        const SharedInputItem item = file->item;
        const bool last = !isRunning();
        if( last )
            THEMPL->stop();
        // the next file starts when the current one is removed
        removeFromQueue( item );
        updateButton();
    }
    updateFile( *file );
}

void ConvertProgressDialog::cancel()
{
    if( isRunning() )
    {
        const input_item_t *current = THEMIM->getInput();

        for( File &file : m_files )
        {
            if( file.state != Waiting && file.state != Running )
                continue;

            file.state = Failed;
            if( file.item.get() == current )
                THEMPL->stop();
            removeFromQueue( file.item );
        }
        clear();
        updateButton();
    }

    hide();
}

void ConvertProgressDialog::removeFromQueue( const SharedInputItem &item )
{
    vlc_playlist_t *playlist = THEMPL->getPlaylist().m_playlist;

    vlc_playlist_Lock( playlist );
    const ssize_t index = vlc_playlist_IndexOfMedia( playlist, item.get() );
    if( index >= 0 )
        vlc_playlist_RemoveOne( playlist, index );
    vlc_playlist_Unlock( playlist );
}

QString ConvertProgressDialog::percentage( const File &file )
{
    return qtr( "%1%" ).arg( QLocale().toString( static_cast<int>( file.position * 100 ) ) );
}

void ConvertProgressDialog::updateFile( File &file )
{
    QString status;
    int value = 0;

    switch( file.state )
    {
        case Waiting:
            status = qtr( "Waiting" );
            break;
        case Running:
        {
            value = qRound( file.position * PROGRESS_STEPS );
            status = percentage( file );

            const double progress = file.position - file.startPosition;
            if( file.timer.isValid() && file.timer.elapsed() > MIN_ELAPSED && progress > MIN_PROGRESS )
            {
                const double left = file.timer.elapsed() * ( 1. - file.position ) / progress;
                const int minutes = std::max( 1, static_cast<int>( std::ceil( left / 60000. ) ) );
                status = qtr( "%1, %2 min left" ).arg( status, QLocale().toString( minutes ) );
            }
            break;
        }
        case Done:
            value = PROGRESS_STEPS;
            status = qtr( "Done" );
            break;
        case Failed:
            value = qRound( file.position * PROGRESS_STEPS );
            status = qtr( "Error" );
            break;
    }

    // the length is not known: never invent a percentage
    const bool unknown = file.state == Running && file.position <= 0.;
    file.progress->setRange( 0, unknown ? 0 : PROGRESS_STEPS );
    file.progress->setValue( value );
    file.status->setText( unknown ? QString() : status );
    // the name is above it already
    const QString name = file.name + QLatin1String( ": " );
    file.reason->setText( file.error.startsWith( name ) ? file.error.mid( name.size() ) : file.error );
    file.reason->setVisible( !file.error.isEmpty() );

    const auto setProperty = [&file]( const char *name, bool enabled )
    {
        if( file.status->property( name ).toBool() == enabled )
            return;
        file.status->setProperty( name, enabled );
        file.status->style()->unpolish( file.status );
        file.status->style()->polish( file.status );
    };
    setProperty( "success", file.state == Done );
    setProperty( "danger", file.state == Failed );
    setProperty( "secondary", file.state == Waiting || file.state == Running );
}

void ConvertProgressDialog::updateButton()
{
    m_button->setText( isRunning() ? qtr( "Cancel" ) : qtr( "Close" ) );
}
