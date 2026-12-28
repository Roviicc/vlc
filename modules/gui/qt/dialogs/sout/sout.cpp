/*****************************************************************************
 * sout.cpp : Stream output dialog ( old-style )
 ****************************************************************************
 * Copyright (C) 2007-2009 the VideoLAN team
 *
 *
 * Authors: Clément Stenac <zorglub@videolan.org>
 *          Jean-Baptiste Kempf <jb@videolan.org>
 *
 * This program is free software; you can redistribute it and/or modify
 * it under the terms of the GNU General Public License as published by
 * the Free Software Foundation; either version 2 of the License, or
 * ( at your option ) any later version.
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

#include "dialogs/sout/sout.hpp"
#include "util/qt_dirs.hpp"
#include "dialogs/sout/profile_selector.hpp"
#include "dialogs/sout/sout_widgets.hpp"
#include "widgets/native/qvlcframe.hpp"
#include "util/colorizedsvgicon.hpp"

#include <QCheckBox>
#include <QComboBox>
#include <QDialogButtonBox>
#include <QFrame>
#include <QGroupBox>
#include <QHBoxLayout>
#include <QLabel>
#include <QLineEdit>
#include <QPushButton>
#include <QScreen>
#include <QScrollArea>
#include <QString>
#include <QTextEdit>
#include <QToolButton>
#include <QVBoxLayout>
#include <QWindow>

#include <algorithm>
#include <cassert>

SoutDialog::SoutDialog( QWindow *parent, qt_intf_t *_p_intf, const QString& inputChain )
    : QVLCDialog( parent, _p_intf )
{
    setWindowTitle( qtr( "Stream Output" ) );
    setWindowRole( "vlc-stream-output" );

    const auto content = new QWidget;
    const auto contentLayout = new QVBoxLayout( content );
    contentLayout->setContentsMargins( 24, 20, 24, 20 );
    contentLayout->setSpacing( 16 );

    // there is no source when only the output is chosen
    if( !inputChain.isEmpty() )
        contentLayout->addWidget( new SoutInputBox( this, inputChain ) );
    contentLayout->addWidget( createDestinations() );
    contentLayout->addWidget( createTranscoding() );
    contentLayout->addWidget( createOptions() );
    contentLayout->addStretch();

    const auto area = new QScrollArea;
    area->setFrameStyle( QFrame::NoFrame );
    area->setWidgetResizable( true );
    area->setHorizontalScrollBarPolicy( Qt::ScrollBarAlwaysOff );
    area->setWidget( content );

    const auto line = new QFrame;
    line->setFrameShape( QFrame::HLine );

    const auto buttonBox = new QDialogButtonBox;
    buttonBox->setContentsMargins( 24, 14, 24, 14 );
    const auto streamButton = buttonBox->addButton( qtr( "Stream" ), QDialogButtonBox::AcceptRole );
    buttonBox->addButton( qtr( "Cancel" ), QDialogButtonBox::RejectRole );
    connect( buttonBox, &QDialogButtonBox::accepted, this, &SoutDialog::accept );
    connect( buttonBox, &QDialogButtonBox::rejected, this, &SoutDialog::reject );

    const auto layout = new QVBoxLayout( this );
    layout->setContentsMargins( 0, 0, 0, 0 );
    layout->setSpacing( 0 );
    layout->addWidget( area, 1 );
    layout->addWidget( line );
    layout->addWidget( buttonBox );

    connect( m_allStreams, &QCheckBox::toggled, this, &SoutDialog::updateChain );
    connect( m_localOutput, &QCheckBox::toggled, this, &SoutDialog::updateChain );
    connect( m_transcode, &QCheckBox::toggled, this, &SoutDialog::updateChain );
    connect( m_transcode, &QCheckBox::toggled, m_profile, &QWidget::setEnabled );
    connect( m_profile, &VLCProfileSelector::optionsChanged, this, &SoutDialog::updateChain );

    // without a destination nothing would happen, but the text can be written by hand
    connect( m_chainEdit, &QTextEdit::textChanged, this, [this, streamButton]()
    {
        const bool hasDestination = m_localOutput->isChecked()
            || std::any_of( m_destinations.cbegin(), m_destinations.cend(), [this]( VirtualDestBox *box ) {
                   return !box->getMRL( m_profile->getMux() ).isEmpty();
               } );
        streamButton->setEnabled( hasDestination || m_chainEdit->toPlainText() != chain );
    } );

    updateChain();

    resize( QSize( 660, 760 ).boundedTo( screen()->availableSize() ) );
}

QWidget *SoutDialog::createDestinations()
{
    const auto box = new QGroupBox( qtr( "Destination Setup" ) );

    const auto help = new QLabel( qtr( "Add destinations following the streaming methods you need. Be sure to check "
                                       "with transcoding that the format is compatible with the method used." ) );
    help->setProperty( "secondary", true );
    help->setWordWrap( true );

    m_newDestination = new QComboBox;
    m_newDestination->addItem( qtr( "File" ) );
    m_newDestination->addItem( "HTTP" );
    m_newDestination->addItem( "MS-WMSP (MMSH)" );
    m_newDestination->addItem( "RTSP" );
    m_newDestination->addItem( "SRT / MPEG Transport Stream" );
    m_newDestination->addItem( "RIST / MPEG Transport Stream" );
    m_newDestination->addItem( "RTP / MPEG Transport Stream" );
    m_newDestination->addItem( "RTP Audio/Video Profile" );
    m_newDestination->addItem( "UDP (legacy)" );
    m_newDestination->addItem( "Icecast" );

    const auto label = new QLabel( qtr( "New destination" ) );
    label->setBuddy( m_newDestination );

    const auto addButton = new QPushButton( qtr( "Add" ) );
    addButton->setAutoDefault( false );
    addButton->setIcon( ColorizedSvgIcon::colorizedIconForWidget( ":/menu/add.svg", addButton ) );
    BUTTONACT( addButton, &SoutDialog::addDest );

    const auto newLayout = new QHBoxLayout;
    newLayout->setSpacing( 12 );
    newLayout->addWidget( m_newDestination, 1 );
    newLayout->addWidget( addButton );

    m_destinationsLayout = new QVBoxLayout;
    m_destinationsLayout->setSpacing( 12 );

    m_localOutput = new QCheckBox( qtr( "Display locally" ) );

    const auto layout = new QVBoxLayout( box );
    layout->addWidget( help );
    layout->addSpacing( 4 );
    layout->addWidget( label );
    layout->addLayout( newLayout );
    layout->addLayout( m_destinationsLayout );
    layout->addSpacing( 4 );
    layout->addWidget( m_localOutput );
    return box;
}

QWidget *SoutDialog::createTranscoding()
{
    const auto box = new QGroupBox( qtr( "Transcoding Options" ) );

    m_transcode = new QCheckBox( qtr( "Activate Transcoding" ) );
    m_transcode->setChecked( true );
    m_profile = new VLCProfileSelector( box );

    const auto layout = new QVBoxLayout( box );
    layout->setSpacing( 12 );
    layout->addWidget( m_transcode );
    layout->addWidget( m_profile );
    return box;
}

QWidget *SoutDialog::createOptions()
{
    const auto box = new QGroupBox( qtr( "Option Setup" ) );

    m_allStreams = new QCheckBox( qtr( "Stream all elementary streams" ) );

    m_chainEdit = new QTextEdit;
    m_chainEdit->setAcceptRichText( false );
    m_chainEdit->setTabChangesFocus( true );
    m_chainEdit->setFixedHeight( 72 );
    m_chainEdit->setToolTip( qtr( "Stream output string.\n"
                "This is automatically generated "
                 "when you change the above settings,\n"
                 "but you can change it manually." ) ) ;

    const auto label = new QLabel( qtr( "Generated stream output string" ) );
    label->setBuddy( m_chainEdit );

    const auto layout = new QVBoxLayout( box );
    layout->addWidget( m_allStreams );
    layout->addSpacing( 4 );
    layout->addWidget( label );
    layout->addWidget( m_chainEdit );
    return box;
}

void SoutDialog::addDest( )
{
    VirtualDestBox *db;
    QString caption;

    switch( m_newDestination->currentIndex() )
    {
        case 0:
            db = new FileDestBox( this, p_intf );
            caption = qtr( "File" );
            break;
        case 1:
            db = new HTTPDestBox( this );
            caption = qfu( "HTTP" );
            break;
        case 2:
            db = new MMSHDestBox( this );
            caption = qfu( "WMSP" );
            break;
        case 3:
            db = new RTSPDestBox( this );
            caption = qfu( "RTSP" );
            break;
        case 4:
            db = new SRTDestBox( this, "ts" );
            caption = "SRT/TS";
            break;
        case 5:
            db = new RISTDestBox( this, "ts" );
            caption = "RIST/TS";
            break;
        case 6:
            db = new RTPDestBox( this, "ts" );
            caption = "RTP/TS";
            break;
        case 7:
            db = new RTPDestBox( this );
            caption = "RTP/AVP";
            break;
        case 8:
            db = new UDPDestBox( this );
            caption = "UDP";
            break;
        case 9:
            db = new ICEDestBox( this );
            caption = "Icecast";
            break;
        default:
            vlc_assert_unreachable();
            return;
    }

    const auto title = new QLabel( caption );
    title->setProperty( "strong", true );

    const auto removeButton = new QToolButton;
    removeButton->setIcon( ColorizedSvgIcon::colorizedIconForWidget( ":/menu/search_clear.svg", removeButton ) );
    removeButton->setFocusPolicy( Qt::StrongFocus );
    removeButton->setToolTip( qtr( "Remove" ) );
    removeButton->setAccessibleName( QStringLiteral( "%1, %2" ).arg( qtr( "Remove" ), caption ) );

    const auto header = new QHBoxLayout;
    header->addWidget( title, 1 );
    header->addWidget( removeButton );

    const auto destination = new QFrame;
    destination->setProperty( "settingsBox", true );
    const auto layout = new QVBoxLayout( destination );
    layout->setContentsMargins( 12, 8, 12, 12 );
    layout->addLayout( header );
    layout->addWidget( db );
    m_destinationsLayout->addWidget( destination );
    m_destinations.append( db );

    connect( removeButton, &QToolButton::clicked, this, [this, db, destination]()
    {
        m_destinations.removeOne( db );
        destination->hide();
        destination->deleteLater();
        updateChain();
    } );
    connect( db, &VirtualDestBox::mrlUpdated, this, &SoutDialog::updateChain );

    // the first field is the next thing to fill
    if( const auto field = db->findChild<QLineEdit *>() )
        field->setFocus();
    updateChain();
}

void SoutDialog::done( int r )
{
    chain = m_chainEdit->toPlainText();
    QVLCDialog::done( r );
}

void SoutDialog::updateChain()
{
    QString qs_mux = m_profile->getMux();

    SoutChain smrl( ":sout=#" );
    if( !m_profile->getTranscode().to_string().isEmpty() && m_transcode->isChecked() )
    {
        smrl.begin( m_profile->getTranscode().to_string() );
        smrl.end();
    }

    bool multi = false;

    if( m_destinations.count() >= 2 ||
        ( m_destinations.count() == 1 && m_localOutput->isChecked() ) )
        multi = true;

    if( multi )
        smrl.begin( "duplicate" );

    for( VirtualDestBox *vdb : m_destinations )
    {
        QString tempMRL = vdb->getMRL( qs_mux );
        if( tempMRL.isEmpty() ) continue;

        if( multi )
            smrl.option( "dst", tempMRL, true );
        else
        {
            smrl.begin( tempMRL);
            smrl.end();
        }
    }
    if( m_localOutput->isChecked() )
    {
        if( multi )
            smrl.option( "dst", "display" );
        else
        {
            smrl.begin( "display" );
            smrl.end();
        }
    }

    if ( multi ) smrl.end();

    chain = smrl.to_string();

    if( m_allStreams->isChecked() )
        chain.append( " :sout-all" );
    else
        chain.append( " :no-sout-all" );

    chain.append( " :sout-keep" );

    m_chainEdit->setPlainText( chain );
}
