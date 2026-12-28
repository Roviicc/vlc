/*****************************************************************************
 * Copyright (C) 2024 VLC authors and VideoLAN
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

#include "../maininterface/navigationmodel.hpp"
#include "vlc_stub_modules.hpp"

#include <memory>

#include <QCoreApplication>
#include <QTest>
#include <QAbstractItemModelTester>
#include <QSignalSpy>

class TestVLCNavigationModel : public QObject
{
    Q_OBJECT

private:
    QVariant get(int row, NavigationModel::Roles role) const
    {
        return m_model->data(m_model->index(row), role);
    }

    QStringList column(NavigationModel::Roles role) const
    {
        QStringList ret;
        for (int i = 0; i < m_model->rowCount(); ++i)
            ret.push_back(get(i, role).toString());
        return ret;
    }

    void initWithMedialib(bool hasMedialib)
    {
        m_model->classBegin();
        m_model->setHasMedialib(hasMedialib);
        m_model->componentComplete();
    }

private slots:
    void initTestCase() {
        m_env = std::make_unique<VLCTestingEnv>();
        QVERIFY(m_env->init());
    }

    void cleanupTestCase() {
        m_env.reset();
    }

    void init() {
        m_model = std::make_unique<NavigationModel>();
        new QAbstractItemModelTester(m_model.get(), m_model.get());
    }

    void cleanup() {
        m_model.reset();
    }

    void testEveryPageIsVisible() {
        initWithMedialib(true);
        const QStringList expected {
            "Home", "Videos", "Playlists", "Browse",
            "Artists", "Albums", "Tracks", "Genres",
            "Services", "URL"
        };
        QCOMPARE(column(NavigationModel::TITLE), expected);
    }

    void testNoMedialib() {
        initWithMedialib(false);
        const QStringList expected { "Home", "Browse", "Services", "URL" };
        QCOMPARE(column(NavigationModel::TITLE), expected);
    }

    void testSections() {
        initWithMedialib(true);
        const QStringList expected {
            "", "", "", "",
            "Music", "Music", "Music", "Music",
            "Discover", "Discover"
        };
        QCOMPARE(column(NavigationModel::SECTION), expected);
    }

    void testUri() {
        initWithMedialib(true);
        QCOMPARE(get(0, NavigationModel::URI).toStringList(), QStringList({"home"}));
        QCOMPARE(get(2, NavigationModel::URI).toStringList(), QStringList({"playlists"}));
        QCOMPARE(get(5, NavigationModel::URI).toStringList(), QStringList({"music", "albums"}));
        QCOMPARE(get(9, NavigationModel::URI).toStringList(), QStringList({"discover", "url"}));
    }

    void testUriAreUnique() {
        initWithMedialib(true);
        QSet<QStringList> uris;
        for (int i = 0; i < m_model->rowCount(); ++i)
            uris.insert(get(i, NavigationModel::URI).toStringList());
        QCOMPARE(uris.size(), m_model->rowCount());
    }

    void testIcons() {
        initWithMedialib(true);
        for (int i = 0; i < m_model->rowCount(); ++i)
        {
            QCOMPARE(get(i, NavigationModel::ICON).toString().size(), 1);
            QCOMPARE(get(i, NavigationModel::ICON_SELECTED).toString().size(), 1);
            QVERIFY(get(i, NavigationModel::ICON) != get(i, NavigationModel::ICON_SELECTED));
        }
    }

    void testMedialibChange() {
        initWithMedialib(false);
        QSignalSpy resetSpy(m_model.get(), &QAbstractItemModel::modelReset);
        QSignalSpy changedSpy(m_model.get(), &NavigationModel::hasMedialibChanged);

        m_model->setHasMedialib(true);
        QCOMPARE(m_model->rowCount(), 10);
        QCOMPARE(resetSpy.size(), 1);
        QCOMPARE(changedSpy.size(), 1);

        //same value, nothing to update
        m_model->setHasMedialib(true);
        QCOMPARE(resetSpy.size(), 1);
        QCOMPARE(changedSpy.size(), 1);
    }

    void testOutOfBounds() {
        initWithMedialib(true);
        QVERIFY(!get(10, NavigationModel::TITLE).isValid());
        QVERIFY(!get(-1, NavigationModel::TITLE).isValid());
    }

private:
    std::unique_ptr<VLCTestingEnv> m_env;
    std::unique_ptr<NavigationModel> m_model;
};

QTEST_GUILESS_MAIN(TestVLCNavigationModel)
#include "test_navigation_model.moc"
