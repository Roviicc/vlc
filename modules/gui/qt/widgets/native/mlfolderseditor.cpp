/*****************************************************************************
 * roundimage.cpp: Custom widgets
 ****************************************************************************
 * Copyright (C) 2021 the VideoLAN team
 *
 * Authors: Prince Gupta <guptaprince8832@gmail.com>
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

#include "mlfolderseditor.hpp"
#include "medialibrary/mlhelper.hpp"
#include "util/colorizedsvgicon.hpp"

#include <QBoxLayout>
#include <QHeaderView>
#include <QMessageBox>
#include <QToolButton>

namespace {

constexpr int ROW_HEIGHT = 48;
constexpr int BUTTON_SIZE = 32;

}

MLFoldersEditor::MLFoldersEditor(QWidget *parent)
    : QTableWidget(0, 3, parent)
{
    setHorizontalHeaderLabels({ qtr("Path"), qtr("Reload"), qtr("Remove") });
    horizontalHeader()->setMinimumSectionSize( BUTTON_SIZE + 8 );
    horizontalHeader()->setSectionResizeMode( QHeaderView::Fixed );
    horizontalHeader()->setSectionResizeMode( 0 , QHeaderView::Stretch );
    horizontalHeader()->resizeSection( 1, BUTTON_SIZE + 8 );
    horizontalHeader()->resizeSection( 2, BUTTON_SIZE + 8 );
    horizontalHeader()->hide();
    verticalHeader()->setDefaultSectionSize( ROW_HEIGHT );
    verticalHeader()->hide();

    // the folders are a list with buttons, there is nothing to select in it
    setShowGrid( false );
    setSelectionMode( NoSelection );
    setFocusPolicy( Qt::NoFocus );
    setTabKeyNavigation( false );
    setTextElideMode( Qt::ElideMiddle );
    setIconSize( QSize( 20, 20 ) );
    setVerticalScrollBarPolicy( Qt::ScrollBarAlwaysOff );
    setHorizontalScrollBarPolicy( Qt::ScrollBarAlwaysOff );
    setProperty( "settingsBox", true );
    updateHeight();
}

void MLFoldersEditor::setMLFoldersModel(MLFoldersBaseModel *foldersModel)
{
    if (m_foldersModel)
        disconnect(m_foldersModel, nullptr, this, nullptr);

    m_foldersModel = foldersModel;
    m_newEntries.clear();
    m_removeEntries.clear();

    resetFolders();

    connect(m_foldersModel, &QAbstractItemModel::modelReset, this, &MLFoldersEditor::resetFolders);
    connect(m_foldersModel, &QAbstractItemModel::rowsInserted, this, &MLFoldersEditor::resetFolders);
    connect(m_foldersModel, &QAbstractItemModel::rowsRemoved, this, &MLFoldersEditor::resetFolders);
    connect(m_foldersModel, &QAbstractItemModel::rowsMoved, this, &MLFoldersEditor::resetFolders);
    connect(m_foldersModel, &MLFoldersBaseModel::operationFailed, this, &MLFoldersEditor::handleOpFailure );
}

void MLFoldersEditor::add(const QUrl &mrl)
{
    m_newEntries.push_back(mrl);
    newRow(mrl);
}

bool MLFoldersEditor::contains(const QUrl &url)
{
    for ( const auto &newEntry : m_newEntries )
    {
        if ( newEntry.isLocalFile() && url.isLocalFile() )
        {
            if ( newEntry.matches( url, QUrl::StripTrailingSlash | QUrl::NormalizePathSegments ))
                return true;
        }
        else if ( newEntry.matches( url, QUrl::NormalizePathSegments ))
            return true;
    }
    return false;
}

void MLFoldersEditor::commit()
{
    for ( const auto &removeEntry : m_removeEntries )
        m_foldersModel->remove( removeEntry );

    for ( const auto &newEntry : m_newEntries )
        m_foldersModel->add( newEntry );

    m_removeEntries.clear();
    m_newEntries.clear();
}

void MLFoldersEditor::handleOpFailure(int operation, const QUrl &url)
{
    const QString entryPoint = urlToDisplayString(url);

    QString msg;
    switch (operation)
    {
    case MLFoldersBaseModel::Add:
        msg = qtr("Failed to add \"%1\"").arg( entryPoint );
        break;
    case MLFoldersBaseModel::Remove:
        msg = qtr("Failed to remove \"%1\"").arg( entryPoint );
        break;
    case MLFoldersBaseModel::Ban:
        msg = qtr("Failed to ban \"%1\"").arg( entryPoint );
        break;
    case MLFoldersBaseModel::Unban:
        msg = qtr("Failed to unban \"%1\"").arg( entryPoint );
        break;
    }

    QMessageBox::warning( this, qtr( "Media Library" ), msg );
}

void MLFoldersEditor::resetFolders()
{
    setRowCount(0);
    updateHeight();

    for ( int i = 0; i < m_foldersModel->rowCount(); ++i )
    {
        const auto url = m_foldersModel->data(m_foldersModel->index(i), MLFoldersBaseModel::MRL).toUrl();
        if (!m_removeEntries.contains(url))
            newRow(url);
    }

    for ( const auto &newEntry : m_newEntries )
        newRow(newEntry);

}

void MLFoldersEditor::updateHeight()
{
    // the page scrolls, not the list
    setFixedHeight( rowCount() * ROW_HEIGHT + 2 );
    setVisible( rowCount() > 0 );
}

void MLFoldersEditor::newRow(const QUrl &mrl)
{
    const int row = rowCount();
    setRowCount(row + 1);

    const QString text = urlToDisplayString(mrl);
    auto col1 = new QTableWidgetItem( text );
    col1->setData(Qt::UserRole, mrl);
    col1->setFlags( Qt::ItemIsEnabled | Qt::ItemIsSelectable );
    col1->setIcon( ColorizedSvgIcon::colorizedIconForWidget( ":/menu/folder.svg", this ) );
    col1->setToolTip( text );
    setItem( row, 0, col1 );

    auto buttonCol = [&, this] (const int col, const QString &icon, const QString &accessibleName
                                , std::function<void (MLFoldersEditor *editor, int row)> action)
    {
        QWidget *wid = new QWidget( this );
        QBoxLayout* layout = new QBoxLayout( QBoxLayout::LeftToRight , wid );
        layout->setContentsMargins( 0, 0, 0, 0 );

        QToolButton *pb = new QToolButton( wid );
        pb->setIcon( ColorizedSvgIcon::colorizedIconForWidget( icon, pb ) );
        pb->setIconSize( QSize( 16, 16 ) );
        pb->setFixedSize( BUTTON_SIZE, BUTTON_SIZE );
        pb->setFocusPolicy( Qt::StrongFocus );
        pb->setToolTip( accessibleName );
        pb->setAccessibleName( QStringLiteral( "%1, %2" ).arg( accessibleName, text ) );

        layout->addWidget( pb , 0, Qt::AlignCenter );
        connect( pb, &QToolButton::clicked, this, [this, col1, action]()
        {
            action(this, col1->row());
        });

        setCellWidget( row, col, wid );
    };

    buttonCol( 1, ":/menu/sync.svg", qtr("Reload"), &MLFoldersEditor::reloadUrl );

    buttonCol( 2, ":/menu/search_clear.svg", qtr("Remove"), &MLFoldersEditor::markRemoved );

    updateHeight();
}

QUrl MLFoldersEditor::url(int row)
{
    const QTableWidgetItem *col1 = item(row, 0);
    return col1->data( Qt::UserRole ).toUrl();
}

void MLFoldersEditor::markRemoved(int row)
{
    const QUrl mrl = url( row );
    const auto index = m_newEntries.indexOf( mrl );
    if ( index == -1 )
        m_removeEntries.push_back( mrl );
    else
        m_newEntries.remove( index );

    removeRow( row );
    updateHeight();
}

void MLFoldersEditor::reloadUrl(int row)
{
    const QUrl mrl = url( row );
    if ( m_newEntries.contains(mrl)
        || m_removeEntries.contains(mrl) )
        return;

    m_foldersModel->reload( row );
}
