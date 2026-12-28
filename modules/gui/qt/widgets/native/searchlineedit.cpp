/*****************************************************************************
 * searchlineedit.cpp: Custom widgets
 ****************************************************************************
 * Copyright (C) 2006 the VideoLAN team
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

#ifdef HAVE_CONFIG_H
# include "config.h"
#endif

#include "searchlineedit.hpp"
#include "util/colorizedsvgicon.hpp"
#include "customwidgets.hpp"

#include <QAction>
#include <QKeySequence>
#include <QLabel>
#include <QStyle>

#include <vlc_intf_strings.h>

SearchLineEdit::SearchLineEdit( QWidget *parent ) : QLineEdit( parent )
{
    setPlaceholderText( qfut( I_PL_SEARCH ) );

    // the text begins next to the icon, whatever its own direction is
    if( isRightToLeft() )
        setAlignment( Qt::AlignRight | Qt::AlignAbsolute | Qt::AlignVCenter );

    addAction( ColorizedSvgIcon::colorizedIconForWidget( ":/menu/search.svg", this ), LeadingPosition );

    m_clearAction = addAction( ColorizedSvgIcon::colorizedIconForWidget( ":/menu/search_clear.svg", this ),
                               TrailingPosition );
    m_clearAction->setToolTip( qfu(vlc_pgettext("Tooltip|Clear", "Clear")) );
    m_clearAction->setVisible( false );

    connect( m_clearAction, &QAction::triggered, this, &QLineEdit::clear );
    connect( this, &QLineEdit::textChanged, this, [this]( const QString &text )
    {
        m_clearAction->setVisible( !text.isEmpty() );
        updateHint();
    } );
}

void SearchLineEdit::setShortcutHint( const QKeySequence &shortcut )
{
    if( !m_hint )
    {
        m_hint = new QLabel( this );
        m_hint->setProperty( "small", true );
        m_hint->setAttribute( Qt::WA_TransparentForMouseEvents );
    }
    m_hint->setText( shortcut.toString( QKeySequence::NativeText ) );
    updateHint();
}

void SearchLineEdit::updateHint()
{
    if( !m_hint )
        return;

    m_hint->setVisible( text().isEmpty() );
    m_hint->ensurePolished();
    m_hint->adjustSize();

    const QRect area = rect().adjusted( 10, 0, -10, 0 );
    m_hint->setGeometry( QStyle::alignedRect( layoutDirection(), Qt::AlignVCenter | Qt::AlignRight,
                                              m_hint->size(), area ) );
}

void SearchLineEdit::resizeEvent( QResizeEvent *event )
{
    QLineEdit::resizeEvent( event );
    updateHint();
}
