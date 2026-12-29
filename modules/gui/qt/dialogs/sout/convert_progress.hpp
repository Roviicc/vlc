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

#ifndef QVLC_CONVERT_PROGRESS_H_
#define QVLC_CONVERT_PROGRESS_H_ 1

#include <QElapsedTimer>
#include <QList>

#include "util/shared_input_item.hpp"
#include "widgets/native/qvlcframe.hpp"

class QLabel;
class QProgressBar;
class QPushButton;
class QVBoxLayout;

/// The files which are converted, one after the other, by the play queue
class ConvertProgressDialog : public QVLCDialog
{
    Q_OBJECT

public:
    ConvertProgressDialog( QWindow *parent, qt_intf_t *p_intf );

    /// @p item is played to convert the file @p name, into the folder @p folder
    void addFile( const SharedInputItem &item, const QString &name, const QString &folder );

    bool isRunning() const;
    /// the file which is being converted, and how far it is
    QString currentFile() const;

private slots:
    void onInputChanged();
    void onPositionChanged( double position );
    void onStopping( const SharedInputItem &item, bool completed );
    void onError();
    void cancel();

private:
    enum State { Waiting, Running, Done, Failed };

    struct File
    {
        SharedInputItem item;
        QString name;
        State state = Waiting;
        /// why it failed, the file is not complete then
        QString error;
        double position = 0.;
        QElapsedTimer timer;
        double startPosition = 0.;

        QWidget *row = nullptr;
        QLabel *status = nullptr;
        QProgressBar *progress = nullptr;
        QLabel *reason = nullptr;
    };

    void clear();
    void updateFile( File &file );
    void updateButton();
    void removeFromQueue( const SharedInputItem &item );
    static QString percentage( const File &file );

    QList<File> m_files;

    QVBoxLayout *m_layout;
    QLabel *m_folder;
    QPushButton *m_button;
};

#endif
