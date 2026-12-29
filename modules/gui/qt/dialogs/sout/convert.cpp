/*****************************************************************************
 * convert.cpp : Conversion dialogs
 ****************************************************************************
 * Copyright (C) 2009 the VideoLAN team
 *
 * Authors: Jean-Baptiste Kempf <jb (at) videolan.org>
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

#include "dialogs/sout/sout.hpp"
#include "dialogs/sout/convert.hpp"
#include "dialogs/dialogs_provider.hpp"
#include "dialogs/sout/profile_selector.hpp"
#include "dialogs/sout/sout_widgets.hpp"
#include "maininterface/mainctx.hpp"

#include "util/qt_dirs.hpp"

#include <QBoxLayout>
#include <QButtonGroup>
#include <QGridLayout>
#include <QDir>
#include <QFileInfo>
#include <QLabel>
#include <QLineEdit>
#include <QPushButton>
#include <QRadioButton>
#include <QGroupBox>
#include <QDialogButtonBox>
#include <QFileDialog>
#include <QCheckBox>

#define urlToDisplayString(filestr) toNativeSeparators(QUrl(filestr).toDisplayString(\
    QUrl::RemovePassword | QUrl::PreferLocalFile | QUrl::NormalizePathSegments ))

ConvertDialog::ConvertDialog( QWindow *parent, qt_intf_t *_p_intf,
                              const QStringList& inputMRLs )
              : QVLCDialog( parent, _p_intf ),
                singleFileSelected( inputMRLs.length() == 1 )
{
    setWindowTitle( qtr( "Convert" ) );
    setWindowRole( "vlc-convert" );

    QVBoxLayout *mainLayout = new QVBoxLayout( this );
    mainLayout->setContentsMargins( 24, 20, 24, 20 );
    mainLayout->setSpacing( 16 );
    SoutInputBox *inputBox = new SoutInputBox( this );
    incomingMRLs = &inputMRLs;

    if(singleFileSelected)
    {
        inputBox->setMRL( inputMRLs[0] );
    }
    else
    {
        inputBox->setMRL( qtr( "Multiple files selected." ) );
    }
    mainLayout->addWidget( inputBox );

    /**
     * Destination
     **/
    QGroupBox *destBox = new QGroupBox( qtr( "Destination" ) );
    QGridLayout *destLayout = new QGridLayout( destBox );

    QLabel *destLabel = new QLabel( qtr( "Destination file:" ) );
    destLayout->addWidget( destLabel, 0, 0, 1, -1 );

    fileLine = new QLineEdit;
    fileLine->setMinimumWidth( 300 );
    fileLine->setFocus( Qt::ActiveWindowFocusReason );
    fileLine->setReadOnly(true);
    destLabel->setBuddy( fileLine );
    // You can set a specific name for only one file.
    if(singleFileSelected)
    {
        QPushButton *fileSelectButton = new QPushButton( qtr( "Browse" ) );
        destLayout->addWidget( fileSelectButton, 1, 1 );
        BUTTONACT( fileSelectButton, &ConvertDialog::fileBrowse );
    }

    // but multiple files follow a naming convention
    else
    {
        fileLine->setText( qtr( "Multiple Files Selected." ) );
        fileLine->setReadOnly(true);
        fileLine->setToolTip( qtr( "Files will be placed in the same directory "
                "with the same name." ) );

        appendBox = new QCheckBox( qtr( "Append '-converted' to filename" ) );
        destLayout->addWidget( appendBox, 2, 0, 1, -1 );
    }
    destLayout->addWidget( fileLine, 1, 0 );

    /* Profile Editor */
    QGroupBox *settingBox = new QGroupBox( qtr( "Settings" ) );
    QVBoxLayout *settingLayout = new QVBoxLayout( settingBox );
    settingLayout->setSpacing( 12 );

    QRadioButton *convertRadio = new QRadioButton( qtr( "Convert" ) );
    dumpRadio = new QRadioButton( qtr( "Dump raw input" ) );
    QButtonGroup *buttonGroup = new QButtonGroup(this);
    buttonGroup->addButton( convertRadio );
    buttonGroup->addButton( dumpRadio );
    convertRadio->setChecked( true );

    settingLayout->addWidget( convertRadio );

    QWidget *convertPanel = new QWidget( this );
    QVBoxLayout *convertLayout = new QVBoxLayout( convertPanel );
    convertLayout->setContentsMargins( 0, 0, 0, 0 );
    convertLayout->setSpacing( 12 );

    profile = new VLCProfileSelector( this );
    convertLayout->addWidget( profile );

    displayBox = new QCheckBox( qtr( "Display the output" ) );
    displayBox->setToolTip( qtr( "This displays the resulting media, but can "
                               "slow things down." ) );
    deinterBox = new QCheckBox( qtr( "Deinterlace" ) );

    QHBoxLayout *optionsLayout = new QHBoxLayout;
    optionsLayout->setSpacing( 16 );
    optionsLayout->addWidget( displayBox );
    optionsLayout->addWidget( deinterBox );
    optionsLayout->addStretch();
    convertLayout->addLayout( optionsLayout );

    settingLayout->addWidget( convertPanel );

    settingLayout->addWidget( dumpRadio );

    mainLayout->addWidget( settingBox );
    mainLayout->addWidget( destBox );
    mainLayout->addStretch();

    /* Buttons */
    okButton = new QPushButton( qtr( "&Start" ) );
    QPushButton *cancelButton = new QPushButton( qtr( "&Cancel" ) );
    QDialogButtonBox *buttonBox = new QDialogButtonBox;

    okButton->setDefault( true );
    buttonBox->addButton( okButton, QDialogButtonBox::AcceptRole );
    buttonBox->addButton( cancelButton, QDialogButtonBox::RejectRole );

    mainLayout->addWidget( buttonBox );
    setMinimumWidth( 620 );

    connect( buttonBox, &QDialogButtonBox::accepted, this, &ConvertDialog::accept );
    connect( buttonBox, &QDialogButtonBox::rejected, this, &ConvertDialog::reject );

    connect( convertRadio, &QRadioButton::toggled, convertPanel, &QWidget::setEnabled );
    connect( profile, &VLCProfileSelector::optionsChanged, this, &ConvertDialog::setDestinationFileExtension );
    connect( fileLine, &QLineEdit::editingFinished, this, &ConvertDialog::setDestinationFileExtension );
    connect( fileLine, &QLineEdit::textChanged, this, &ConvertDialog::validate );
    connect( dumpRadio, &QRadioButton::toggled, this, &ConvertDialog::suggestDestination );

    suggestDestination();

    validate();
}

void ConvertDialog::fileBrowse()
{
    QString fileExtension = ( ! profile->isEnabled() ) ? QStringLiteral(".*") : QStringLiteral(".") + profile->getMux();

    const QUrl selected = QFileDialog::getSaveFileUrl( this, qtr( "Save file..." ),
        outgoingMRL.isEmpty() ? p_intf->p_mi->getDialogFilePath() : outgoingMRL,
        QString( "%1 (*%2);;%3 (*.*)" ).arg( qtr( "Containers" ) )
            .arg( fileExtension ).arg( qtr("All") ), 0, QFileDialog::DontConfirmOverwrite );
    // cancelled, the previous choice stays
    if( selected.isEmpty() )
        return;

    suggested = false;
    outgoingMRL = selected;
    fileLine->setText( urlToDisplayString( outgoingMRL ) );
    setDestinationFileExtension();

    // never write into the file which is being read
    if( outgoingMRL.isLocalFile() && outgoingMRL.toLocalFile() == QUrl( incomingMRLs->first() ).toLocalFile() )
    {
        outgoingMRL = QUrl::fromLocalFile( convertedName( outgoingMRL.toLocalFile(), true ) );
        fileLine->setText( urlToDisplayString( outgoingMRL ) );
    }
}

QString ConvertDialog::outputFile( const QString& input ) const
{
    // Only one file, use the destination provided
    if( singleFileSelected )
        return outgoingMRL.isLocalFile() ? outgoingMRL.toLocalFile() : fileLine->text();

    // Multiple, use the convention.
    // Remove the file:// from the front of our MRL
    return convertedName( QUrl( input ).toLocalFile(), appendBox->isChecked() );
}

QString ConvertDialog::convertedName( const QString& input, bool append ) const
{
    const QFileInfo info( input );
    const auto path = [&info]( const QString& suffix, const QString& extension )
    {
        const QString name = info.completeBaseName() + suffix;
        return info.dir().filePath( extension.isEmpty() ? name : name + u'.' + extension );
    };

    // the raw input keeps its extension
    const QString extension = dumpRadio->isChecked() ? info.suffix() : profile->getMux();
    const QString output = path( append ? QStringLiteral( "-converted" ) : QString(), extension );

    // never write into the file which is being read
    return ( output == info.filePath() ) ? path( QStringLiteral( "-converted" ), extension ) : output;
}

void ConvertDialog::accept()
{
    mrls.clear();
    outputFiles.clear();

    QStringList existing;
    for( const QString& input : *incomingMRLs )
    {
        const QString output = outputFile( input );
        outputFiles.append( output );
        if( QFileInfo::exists( output ) )
            existing.append( output );
    }

    // ask now, not once the conversion is started
    if( !existing.isEmpty()
        && !THEDP->confirmDestruction( qtr( "The output file already exists." ),
                                       toNativeSeparators( existing.join( u'\n' ) ), qtr( "Overwrite" ) ) )
        return;

    hide();

    for(int i = 0; i < incomingMRLs->length(); i++)
    {
        SoutChain mrl;

        if( dumpRadio->isChecked() )
        {
            mrl.header(" :demux=dump :demuxdump-file=" + outputFiles.at(i));
        }
        else
        {
            mrl = profile->getTranscode();
            mrl.header( " :sout=#" + mrl.getHeader() );
            if( deinterBox->isChecked() )
            {
                mrl.option("deinterlace");
            }

            const QString newFileName = outputFiles.at(i);

            mrl.end();
            SoutModule dstModule("std");
            SoutModule file("file");
            // unless the user agreed, and in case it was created in the meantime
            if( !existing.contains( newFileName ) )
                file.option("no-overwrite");
            dstModule.option("access", file);
            dstModule.option("mux", profile->getMux());
            dstModule.option("dst", newFileName);

            if( displayBox->isChecked() )
            {
                SoutModule duplicate("duplicate");
                duplicate.option("dst", "display");
                duplicate.option("dst", dstModule);
                mrl.module(duplicate);
            }
            else
            {
                mrl.module(dstModule);
            }
        }
        msg_Dbg( p_intf, "Transcode chain: %s", qtu( mrl.to_string() ) );
        mrls.append(mrl.to_string());
    }

    QVLCDialog::accept();
}

void ConvertDialog::suggestDestination()
{
    if( !singleFileSelected || !suggested )
        return;

    // next to the file, a stream has no folder
    const QUrl input( incomingMRLs->first() );
    if( !input.isLocalFile() )
        return;

    outgoingMRL = QUrl::fromLocalFile( convertedName( input.toLocalFile(), false ) );
    fileLine->setText( urlToDisplayString( outgoingMRL ) );
}

void ConvertDialog::setDestinationFileExtension()
{
    suggestDestination();

    if( !outgoingMRL.isEmpty() && profile->isEnabled() &&
        !outgoingMRL.fileName().contains( u'.' ) )
    {
        const QString extension = "." + profile->getMux();
        outgoingMRL.setPath( outgoingMRL.path() + extension );
        fileLine->setText( urlToDisplayString( outgoingMRL ) );
    }
}

void ConvertDialog::validate()
{
    okButton->setEnabled( !fileLine->text().isEmpty() );
}
