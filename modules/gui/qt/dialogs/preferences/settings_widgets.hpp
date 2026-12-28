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

#ifndef VLC_QT_SETTINGS_WIDGETS_HPP
#define VLC_QT_SETTINGS_WIDGETS_HPP

#include <QFrame>
#include <QList>
#include <QPointer>
#include <QVariant>
#include <QWidget>

class ConfigControl;
class QAbstractButton;
class QBoxLayout;
class QLabel;
class QRadioButton;
class QScrollArea;
class SettingsSection;

/**
 * One setting: its name, an optional explanation, and its controls at the end.
 *
 * A check box is displayed as a switch.
 * The row is visible as long as one of its controls is not hidden.
 */
class SettingsRow : public QWidget
{
    Q_OBJECT

public:
    /// the name is the text of the label, or the one of the first control without a label
    SettingsRow( QLabel *label, const QList<QWidget *> &controls, QWidget *parent = nullptr );

    /// creates the row of an option, returns null if the control has nothing to display
    static SettingsRow *fromControl( ConfigControl *control );

    QString title() const;
    void setTitle( const QString &title );
    void setDescription( const QString &description );
    /// where the setting is, it replaces the description in the results of a search
    void setContext( const QString &context );

    void setConfigControl( ConfigControl *control );
    ConfigControl *configControl() const;
    /// the names of the options, a row can have several ones
    QStringList optionNames() const;
    /// tells the option of a control which has no ConfigControl
    static constexpr const char *OPTION_PROPERTY = "configOption";

    bool matches( const QString &pattern ) const;

    /// the current values become the ones to compare with
    void storeInitialValue();
    bool isModified() const;
    /// greater than the one of any setting which was edited before, 0 if never edited
    quint64 lastEdit() const { return m_lastEdit; }
    static quint64 nextEdit();

    /// put the row in another section for a while, takeBack() puts it back
    void lend( SettingsSection *section );
    void takeBack();

    void setSection( SettingsSection *section ) { m_section = section; }

protected:
    bool eventFilter( QObject *watched, QEvent *event ) override;
    void paintEvent( QPaintEvent *event ) override;
    void mouseReleaseEvent( QMouseEvent *event ) override;
    void enterEvent( QEnterEvent *event ) override;
    void leaveEvent( QEvent *event ) override;

private slots:
    void edited();

private:
    QVariantList value() const;
    void addControl( QWidget *control, int count );
    void updateVisibility();
    void updateEnabled();
    void updateDescription();
    void paintSwitch( QAbstractButton *button ) const;
    /// the control which is used when the row is clicked
    QAbstractButton *clickTarget() const;

    QLabel *m_label = nullptr;
    QLabel *m_descriptionLabel = nullptr;
    QString m_description;
    QString m_context;
    QList<QWidget *> m_controls;
    QPointer<ConfigControl> m_configControl;
    QVariantList m_initialValue;
    quint64 m_lastEdit = 0;
    QPointer<SettingsSection> m_section;
    int m_lentFrom = -1;
};

/// A title and a box with rows. It is hidden when it has no visible row.
class SettingsSection : public QWidget
{
    Q_OBJECT

public:
    explicit SettingsSection( const QString &title = {}, QWidget *parent = nullptr );

    SettingsRow *add( SettingsRow *row );
    SettingsRow *add( QLabel *label, const QList<QWidget *> &controls );
    /// a check box or a button, which has its own text
    SettingsRow *add( QAbstractButton *button );

    /// a button beside the title
    void setAction( QWidget *action );
    /// a widget between the title and the box
    void addAboveBox( QWidget *widget );

    int indexOf( SettingsRow *row ) const;
    void insert( int index, SettingsRow *row );
    void remove( SettingsRow *row );
    bool isFirstVisible( const SettingsRow *row ) const;

    QList<SettingsRow *> rows() const;

protected:
    bool eventFilter( QObject *watched, QEvent *event ) override;

private:
    void updateVisibility();

    QLabel *m_title = nullptr;
    QBoxLayout *m_header = nullptr;
    QBoxLayout *m_layout = nullptr;
    QFrame *m_box = nullptr;
    QBoxLayout *m_boxLayout = nullptr;
    QList<QWidget *> m_aboveBox;
};

/// Sections in a column which scrolls
class SettingsPage : public QWidget
{
    Q_OBJECT

public:
    static constexpr int COLUMN_WIDTH = 760;
    static constexpr int SIDE_MARGIN = 24;

    explicit SettingsPage( QWidget *parent = nullptr );

    QString title() const { return m_title; }

    SettingsSection *addSection( const QString &title = {} );
    void addWidget( QWidget *widget );
    void clear();

    /// every setting of the page, wherever they are displayed now
    QList<SettingsRow *> rows() const;
    void storeInitialValues();
    virtual bool isModified() const;
    /// the name of what was modified
    virtual QStringList modifiedTitles() const;

    QScrollArea *scrollArea() const { return m_scrollArea; }

protected:
    void setTitle( const QString &title ) { m_title = title; }

private:
    QString m_title;
    QScrollArea *m_scrollArea;
    QBoxLayout *m_column;
    QList<QPointer<SettingsRow>> m_rows;
    QList<QPointer<SettingsSection>> m_sections;

    friend class SettingsSection;
};

/// A choice which is displayed with a picture
class SettingsCard : public QFrame
{
    Q_OBJECT

public:
    enum Picture { Modern, Classic, Skin };

    SettingsCard( Picture picture, QRadioButton *button, QWidget *parent = nullptr );

protected:
    void paintEvent( QPaintEvent *event ) override;
    void mouseReleaseEvent( QMouseEvent *event ) override;
    void enterEvent( QEnterEvent *event ) override;
    void leaveEvent( QEvent *event ) override;
    bool eventFilter( QObject *watched, QEvent *event ) override;

private:
    void paintPicture( QPainter &painter, const QRectF &rect ) const;

    Picture m_picture;
    QRadioButton *m_button;
};

/// How the subtitles look like
class SubtitlePreview : public QWidget
{
    Q_OBJECT

public:
    explicit SubtitlePreview( QWidget *parent = nullptr );

    struct Look
    {
        QString font;
        int scale = 100; // percentage
        QColor color;
        int outline = 0; // percentage of the size
        QColor outlineColor;
        bool hasShadow = false;
        bool hasBackground = false;
    };

    void setLook( const Look &look );

protected:
    void paintEvent( QPaintEvent *event ) override;

private:
    Look m_look;
};

#endif // VLC_QT_SETTINGS_WIDGETS_HPP
