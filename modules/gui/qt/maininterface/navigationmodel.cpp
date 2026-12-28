/*****************************************************************************
 * Copyright (C) 2024 VLC authors and VideoLAN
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

#include "navigationmodel.hpp"
#include "qt.hpp"
#include "style/vlcicons.hpp"

struct NavigationEntry
{
    QString name;
    QStringList uri;
    QString section;
    QChar icon;
    QChar iconSelected;
};

class NavigationModelPrivate
{
public:
    void initializeModel()
    {
        m_entries.clear();

        const QString main;
        const QString music = qtr("Music");
        const QString discover = qtr("Discover");

        m_entries.push_back({ qtr("Home"), {"home"}, main,
                              VLCIcons::home, VLCIcons::home_filled });
        if (m_hasMedialib)
        {
            m_entries.push_back({ qtr("Videos"), {"video"}, main,
                                  VLCIcons::video, VLCIcons::video_filled });
            m_entries.push_back({ qtr("Playlists"), {"playlists"}, main,
                                  VLCIcons::playlist, VLCIcons::playlist_filled });
        }
        m_entries.push_back({ qtr("Browse"), {"network"}, main,
                              VLCIcons::folder, VLCIcons::folder_filled });

        if (m_hasMedialib)
        {
            m_entries.push_back({ qtr("Artists"), {"music", "artists"}, music,
                                  VLCIcons::artist, VLCIcons::artist_filled });
            m_entries.push_back({ qtr("Albums"), {"music", "albums"}, music,
                                  VLCIcons::album, VLCIcons::album_filled });
            m_entries.push_back({ qtr("Tracks"), {"music", "tracks"}, music,
                                  VLCIcons::music, VLCIcons::music_filled });
            m_entries.push_back({ qtr("Genres"), {"music", "genres"}, music,
                                  VLCIcons::genre, VLCIcons::genre_filled });
        }

        m_entries.push_back({ qtr("Services"), {"discover", "services"}, discover,
                              VLCIcons::service, VLCIcons::service_filled });
        m_entries.push_back({ qtr("URL"), {"discover", "url"}, discover,
                              VLCIcons::link, VLCIcons::link_filled });
    }

    std::vector<NavigationEntry> m_entries;
    bool m_hasMedialib = false;
    bool m_complete = false;
};

NavigationModel::NavigationModel(QObject *parent)
    : QAbstractListModel(parent)
    , d_ptr(new NavigationModelPrivate())
{
}

NavigationModel::~NavigationModel() = default;

QHash<int,QByteArray> NavigationModel::roleNames() const
{
    return {
        {TITLE, QByteArrayLiteral("title") },
        {URI, QByteArrayLiteral("uri") },
        {SECTION, QByteArrayLiteral("section") },
        // `icon` is a final property of the buttons:
        {ICON, QByteArrayLiteral("icon_alias") },
        {ICON_SELECTED, QByteArrayLiteral("icon_selected") },
    };
}

QVariant NavigationModel::data(const QModelIndex &index, int role) const
{
    Q_D(const NavigationModel);

    if (!checkIndex(index, CheckIndexOption::IndexIsValid))
        return {};

    const NavigationEntry& entry = d->m_entries[index.row()];
    switch (role)
    {
    case TITLE:
        return entry.name;
    case URI:
        return entry.uri;
    case SECTION:
        return entry.section;
    case ICON:
        return QString(entry.icon);
    case ICON_SELECTED:
        return QString(entry.iconSelected);
    default:
        return {};
    }
}

int NavigationModel::rowCount(const QModelIndex &parent) const
{
    Q_D(const NavigationModel);
    return parent.isValid() ? 0 : static_cast<int>(d->m_entries.size());
}

//QML parser status

void NavigationModel::classBegin()
{
}

void NavigationModel::componentComplete()
{
    Q_D(NavigationModel);
    beginResetModel();
    d->initializeModel();
    d->m_complete = true;
    endResetModel();
}

//properties

bool NavigationModel::hasMedialib() const
{
    Q_D(const NavigationModel);
    return d->m_hasMedialib;
}

void NavigationModel::setHasMedialib(bool hasMedialib)
{
    Q_D(NavigationModel);
    if (d->m_hasMedialib == hasMedialib)
        return;

    d->m_hasMedialib = hasMedialib;
    if (d->m_complete)
    {
        beginResetModel();
        d->initializeModel();
        endResetModel();
    }
    emit hasMedialibChanged(hasMedialib);
}
