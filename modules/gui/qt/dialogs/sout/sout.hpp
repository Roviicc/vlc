/*****************************************************************************
 * sout.hpp : Stream output dialog ( old-style, ala WX )
 ****************************************************************************
 * Copyright ( C ) 2006 the VideoLAN team
 *
 * Authors: Clément Stenac <zorglub@videolan.org>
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

#ifndef QVLC_SOUT_DIALOG_H_
#define QVLC_SOUT_DIALOG_H_ 1

#ifdef HAVE_CONFIG_H
# include "config.h"
#endif

#include <vlc_common.h> /* Gettext functions */

#include "widgets/native/qvlcframe.hpp"
#include "util/soutchain.hpp"

#include <QList>

class QCheckBox;
class QComboBox;
class QTextEdit;
class QVBoxLayout;
class VLCProfileSelector;
class VirtualDestBox;


class SoutDialog : public QVLCDialog
{
    Q_OBJECT
public:
    SoutDialog( QWindow* parent, qt_intf_t *, const QString& chain = "");
    virtual ~SoutDialog(){}

    QString getChain(){ return chain; }

    void done( int ) override;

private:
    QWidget *createDestinations();
    QWidget *createTranscoding();
    QWidget *createOptions();

    QString chain;

    QComboBox *m_newDestination;
    QVBoxLayout *m_destinationsLayout;
    QList<VirtualDestBox *> m_destinations;
    QCheckBox *m_localOutput;
    QCheckBox *m_transcode;
    VLCProfileSelector *m_profile;
    QCheckBox *m_allStreams;
    QTextEdit *m_chainEdit;

public slots:
    void updateChain();

private slots:
    void addDest();
};

#endif
