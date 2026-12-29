/*****************************************************************************
 * Copyright (C) 2025 the VideoLAN team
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

#ifndef DRIVE_PATH_HPP
#define DRIVE_PATH_HPP

#include <QString>
#include <QUrl>

/**
 * A path of Windows (C:\film.mp4, or C:/film.mp4) looks like an address with
 * the scheme "c". There is no scheme of one letter, it is always a file.
 * @return the address of the file, empty if the text isn't such a path
 */
inline QString drivePathToUri(QString text)
{
    // "Copy as path" of Windows adds them
    if (text.size() > 2 && text.startsWith(QLatin1Char('"')) && text.endsWith(QLatin1Char('"')))
        text = text.sliced(1, text.size() - 2);

    if (text.size() < 3 || text[1] != QLatin1Char(':') || text[0].unicode() > 127 || !text[0].isLetter())
        return {};

    QString path;
    if (text[2] == QLatin1Char('\\'))
        path = text;
    else if (text[2] == QLatin1Char('/') || text.mid(2, 3).compare(QLatin1String("%5C"), Qt::CaseInsensitive) == 0)
        path = QUrl::fromPercentEncoding(text.toUtf8()); // it was already read as an address
    else
        return {};

    path[0] = path[0].toUpper();
    path.replace(QLatin1Char('\\'), QLatin1Char('/'));
    return QUrl::fromLocalFile(path).toString(QUrl::FullyEncoded);
}

#endif // DRIVE_PATH_HPP
