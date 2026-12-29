/*****************************************************************************
 * validators.cpp : Custom Input validators
 ****************************************************************************
 * Copyright (C) 2006-2013 the VideoLAN team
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

#include "validators.hpp"
#include "drive_path.hpp"

#include <QUrl>
#include <QFileInfo>
#include <QRegularExpression>
#include <QSet>

QValidator::State UrlValidator::validate( QString& str, int& ) const
{
    if( str.startsWith( ' ' ) || str.endsWith( ' ' ) )
        return QValidator::Invalid;

    if ( str.isEmpty() )
        return QValidator::Intermediate;

    if ( !drivePathToUri( str.trimmed() ).isEmpty() )
        return QValidator::Acceptable;

    QUrl url( str );
    if ( url.scheme().isEmpty() )
        return QValidator::Intermediate;

    return ( url.isValid() ) ? QValidator::Acceptable : QValidator::Intermediate;
}

void UrlValidator::fixup( QString & input ) const
{
    input = input.trimmed();
    QUrl fixed( input, QUrl::TolerantMode );
    input = fixed.toString();
}

namespace
{

/// what comes before "://", empty if there is none
QString schemeOf( const QString& address )
{
    const auto end = address.indexOf( QLatin1String( "://" ) );
    return end > 0 ? address.left( end ).toLower() : QString();
}

/// These ones don't need anything after the scheme
bool isDevice( const QString& scheme )
{
    static const QSet<QString> devices {
        "atsc", "bluray", "cdda", "cqam", "decklink", "dshow", "dv", "dvb", "dvb-c", "dvb-s",
        "dvb-s2", "dvb-t", "dvb-t2", "dvd", "dvda", "dvdnav", "dvdread", "dvdsimple", "fd",
        "jack", "linsys-sdi", "pulse", "alsa", "oss", "qtsound", "avcapture", "screen", "sdi",
        "shm", "v4l2", "vcd", "vcdx", "vlc", "window", "rtp", "udp", "usdigital", "isdbt"
    };
    return devices.contains( scheme );
}

}

bool UrlValidator::canOpen( const QString& address )
{
    const QString text = address.trimmed();
    if ( text.isEmpty() )
        return false;

    const QString drivePath = drivePathToUri( text );
    if ( !drivePath.isEmpty() )
        return QFileInfo::exists( QUrl( drivePath ).toLocalFile() );

    const QString scheme = schemeOf( text );
    if ( scheme.isEmpty() )
        return QFileInfo::exists( text ) || QUrl( text ).isLocalFile();

    return isDevice( scheme ) || text.length() > scheme.length() + 3;
}

QString UrlValidator::error( const QString& address )
{
    const QString text = address.trimmed();
    if ( text.isEmpty() )
        return {};

    const QString scheme = schemeOf( text );
    if ( !canOpen( text ) )
        return scheme.isEmpty() ? qtr( "An address starts with http://, https:// or rtsp://" )
                                : qtr( "Write the rest of the address" );

    // The modules are free to handle anything, only warn about the usual typing mistakes
    static const QRegularExpression typo( QStringLiteral( "^(h?t{0,3}ps?|h+t{1,3}p*s*|rt?s?p)$" ) );
    static const QSet<QString> known { "http", "https", "rtsp", "rtp", "tcp", "ftp", "ftps", "httplive" };
    if ( !scheme.isEmpty() && !known.contains( scheme ) && typo.match( scheme ).hasMatch() )
        return qtr( "An address starts with http://, https:// or rtsp://" );

    return {};
}
