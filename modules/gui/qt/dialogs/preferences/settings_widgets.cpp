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

#ifdef HAVE_CONFIG_H
# include "config.h"
#endif

#include "settings_widgets.hpp"

#include "qt.hpp"
#include "preferences_widgets.hpp"
#include "style/designtokens.hpp"
#include "style/nativestyle.hpp"
#include "util/colorizedsvgicon.hpp"

#include <vlc_config_cat.h>

#include <QApplication>
#include <QAbstractButton>
#include <QAbstractSpinBox>
#include <QBoxLayout>
#include <QCheckBox>
#include <QComboBox>
#include <QEvent>
#include <QGridLayout>
#include <QGroupBox>
#include <QLabel>
#include <QLineEdit>
#include <QMetaProperty>
#include <QMouseEvent>
#include <QPainter>
#include <QPainterPath>
#include <QPushButton>
#include <QRadioButton>
#include <QScrollArea>
#include <QScrollBar>
#include <QSlider>
#include <QToolButton>
#include <QAbstractItemView>

namespace {

constexpr QSize SWITCH_SIZE { 40, 24 };
constexpr int ROW_HEIGHT = 52;
constexpr int FIELD_WIDTH = 264;
constexpr int NUMBER_WIDTH = 136;

QString withoutColon( QString text )
{
    text = text.trimmed();
    while( text.endsWith( ':' ) || text.endsWith( QChar( 0xFF1A ) ) )
    {
        text.chop( 1 );
        text = text.trimmed();
    }
    return text;
}

QString withoutMnemonic( const QString &text )
{
    QString result;
    for( int i = 0; i < text.size(); ++i )
    {
        if( text[i] == '&' && ++i >= text.size() )
            break;
        result.append( text[i] );
    }
    return result;
}

void collectWidgets( QLayout *layout, QList<QWidget *> &widgets )
{
    while( QLayoutItem *const item = layout->takeAt( 0 ) )
    {
        if( item->widget() )
            widgets.append( item->widget() );
        else if( item->layout() )
            collectWidgets( item->layout(), widgets );
        delete item;
    }
}

bool isSwitch( const QObject *control )
{
    return qobject_cast<const QCheckBox *>( control );
}

}

/*********************************************************************
 * SettingsRow
 *********************************************************************/

SettingsRow::SettingsRow( QLabel *label, const QList<QWidget *> &controls, QWidget *parent )
    : QWidget( parent )
    , m_label( label )
    , m_controls( controls )
{
    assert( !controls.isEmpty() );

    setSizePolicy( QSizePolicy::Preferred, QSizePolicy::Fixed );

    if( !m_label )
    {
        m_label = new QLabel( this );
        if( const auto button = qobject_cast<QAbstractButton *>( controls.front() ) )
        {
            m_label->setText( button->text() );
            m_label->setToolTip( button->toolTip() );
        }
    }

    m_label->setText( withoutColon( m_label->text() ) );
    m_label->setMinimumSize( 0, 0 );
    m_label->setWordWrap( true );
    m_label->setSizePolicy( QSizePolicy::Expanding, QSizePolicy::Preferred );
    m_label->setAlignment( Qt::AlignVCenter | Qt::AlignLeading );
    m_label->setBuddy( controls.front() );

    m_descriptionLabel = new QLabel( this );
    m_descriptionLabel->setProperty( "small", true );
    m_descriptionLabel->setWordWrap( true );
    m_descriptionLabel->hide();

    const auto texts = new QVBoxLayout;
    texts->setSpacing( 0 );
    texts->addStretch();
    texts->addWidget( m_label );
    texts->addWidget( m_descriptionLabel );
    texts->addStretch();

    QBoxLayout *layout;
    const bool isWide = qobject_cast<QGroupBox *>( controls.front() )
        || controls.front()->metaObject() == &QWidget::staticMetaObject;
    if( isWide )
    {
        layout = new QVBoxLayout( this );
        layout->setSpacing( 8 );
        layout->setContentsMargins( 16, 12, 16, 12 );
    }
    else
    {
        layout = new QHBoxLayout( this );
        layout->setSpacing( 8 );
        layout->setContentsMargins( 16, 7, 16, 7 );
        setMinimumHeight( ROW_HEIGHT );
    }
    layout->addLayout( texts, 1 );

    // the switches are aligned at the end
    for( QWidget *const control : controls )
    {
        if( !isSwitch( control ) )
            addControl( control, controls.count() );
    }
    for( QWidget *const control : controls )
    {
        if( isSwitch( control ) )
            addControl( control, controls.count() );
    }

    updateVisibility();
    updateEnabled();
}

void SettingsRow::addControl( QWidget *control, int count )
{
    const bool isExplicitlyHidden = control->isHidden() && control->testAttribute( Qt::WA_WState_ExplicitShowHide );

    if( isSwitch( control ) )
    {
        // the text stays, for the screen readers
        control->setProperty( "switch", true );
    }
    else if( qobject_cast<QComboBox *>( control ) )
    {
        control->setMinimumWidth( 0 );
        control->setFixedWidth( count > 1 ? ( FIELD_WIDTH - 8 ) / 2 : FIELD_WIDTH );
    }
    else if( qobject_cast<QLineEdit *>( control ) )
    {
        control->setMinimumWidth( 0 );
        // a path has more space beside its button
        const bool hasButton = qobject_cast<QPushButton *>( m_controls.last() );
        control->setFixedWidth( count == 1 ? FIELD_WIDTH : hasButton ? FIELD_WIDTH - 72 : ( FIELD_WIDTH - 8 ) / 2 );
    }
    else if( qobject_cast<QAbstractSpinBox *>( control ) )
        control->setFixedWidth( count > 1 ? 88 : NUMBER_WIDTH );
    else if( qobject_cast<QSlider *>( control ) )
        control->setFixedWidth( FIELD_WIDTH - 8 - 88 );
    else if( qobject_cast<QPushButton *>( control ) )
        control->setSizePolicy( QSizePolicy::Fixed, QSizePolicy::Fixed );

    if( control->focusPolicy() == Qt::WheelFocus )
        control->setFocusPolicy( Qt::StrongFocus );

    layout()->addWidget( control );
    if( const auto box = qobject_cast<QHBoxLayout *>( layout() ) )
        box->setAlignment( control, Qt::AlignVCenter );
    if( isExplicitlyHidden )
        control->hide();

    control->installEventFilter( this );

    const QMetaProperty property = control->metaObject()->userProperty();
    if( property.isValid() && property.hasNotifySignal() )
        connect( control, property.notifySignal(), this,
                 metaObject()->method( metaObject()->indexOfSlot( "edited()" ) ) );
}

SettingsRow *SettingsRow::fromControl( ConfigControl *control )
{
    if( qobject_cast<KeySelectorControl *>( control ) )
    {
        // a table with its own fields
        const auto keys = new QWidget;
        const auto layout = new QGridLayout( keys );
        layout->setContentsMargins( 0, 0, 0, 0 );
        control->insertInto( layout );

        const auto row = new SettingsRow( new QLabel( qfut( HOTKEYS_TITLE ) ), { keys } );
        row->setConfigControl( control );
        return row;
    }

    QWidget host;
    const auto grid = new QGridLayout( &host );
    control->insertInto( grid );

    QList<QWidget *> widgets;
    collectWidgets( grid, widgets );
    widgets.removeAll( nullptr );
    if( widgets.isEmpty() )
        return nullptr;

    QLabel *const label = qobject_cast<QLabel *>( widgets.front() );
    if( label )
        widgets.removeFirst();
    if( widgets.isEmpty() )
        return nullptr;

    QString title;
    if( const auto group = qobject_cast<QGroupBox *>( widgets.front() ) )
    {
        title = group->title();
        group->setTitle( {} );
        group->setFlat( true );
        group->layout()->setContentsMargins( 0, 0, 0, 0 );
    }

    const auto row = new SettingsRow( label, widgets );
    if( !title.isEmpty() )
        row->setTitle( title );
    row->setConfigControl( control );
    return row;
}

QString SettingsRow::title() const
{
    return withoutMnemonic( m_label->text() );
}

void SettingsRow::setTitle( const QString &title )
{
    m_label->setText( withoutColon( title ) );
}

void SettingsRow::setDescription( const QString &description )
{
    m_description = description;
    updateDescription();
}

void SettingsRow::setContext( const QString &context )
{
    m_context = context;
    updateDescription();
}

void SettingsRow::updateDescription()
{
    const QString text = m_context.isEmpty() ? m_description : m_context;
    m_descriptionLabel->setText( text );
    m_descriptionLabel->setVisible( !text.isEmpty() );
}

void SettingsRow::setConfigControl( ConfigControl *control )
{
    m_configControl = control;
    if( control )
        connect( control, &ConfigControl::changed, this, &SettingsRow::edited );
}

ConfigControl *SettingsRow::configControl() const
{
    return m_configControl;
}

QStringList SettingsRow::optionNames() const
{
    QStringList names;
    if( m_configControl && m_configControl->getType() != -1 )
        names.append( qfu( m_configControl->getName() ) );
    for( const QWidget *const control : m_controls )
    {
        const QString name = control->property( OPTION_PROPERTY ).toString();
        if( !name.isEmpty() && !names.contains( name ) )
            names.append( name );
    }
    return names;
}

bool SettingsRow::matches( const QString &pattern ) const
{
    if( title().contains( pattern, Qt::CaseInsensitive ) || m_description.contains( pattern, Qt::CaseInsensitive ) )
        return true;
    return !optionNames().filter( pattern, Qt::CaseInsensitive ).isEmpty();
}

QVariantList SettingsRow::value() const
{
    if( m_configControl )
        return { m_configControl->value() };

    QVariantList values;
    for( const QWidget *const control : m_controls )
        values.append( control->metaObject()->userProperty().read( control ) );
    return values;
}

void SettingsRow::storeInitialValue()
{
    m_initialValue = value();
    m_lastEdit = 0;
}

bool SettingsRow::isModified() const
{
    return !m_initialValue.isEmpty() && m_initialValue != value();
}

quint64 SettingsRow::nextEdit()
{
    static quint64 counter = 0;
    return ++counter;
}

void SettingsRow::edited()
{
    m_lastEdit = nextEdit();
}

void SettingsRow::lend( SettingsSection *section )
{
    assert( m_section );
    if( m_lentFrom == -1 )
        m_lentFrom = m_section->indexOf( this );
    m_section->remove( this );
    section->insert( -1, this );
}

void SettingsRow::takeBack()
{
    setContext( {} );
    if( m_lentFrom == -1 || !m_section )
        return;
    if( const auto section = qobject_cast<SettingsSection *>( parentWidget()->parentWidget() ) )
        section->remove( this );
    m_section->insert( m_lentFrom, this );
    m_lentFrom = -1;
}

void SettingsRow::updateVisibility()
{
    bool visible = false;
    for( const QWidget *const control : std::as_const( m_controls ) )
        visible = visible || !control->isHidden() || !control->testAttribute( Qt::WA_WState_ExplicitShowHide );
    // showing it before it is on its page would open a window
    if( !visible )
        hide();
    else if( testAttribute( Qt::WA_WState_ExplicitShowHide ) && isHidden() )
        show();
}

void SettingsRow::updateEnabled()
{
    const bool enabled = m_controls.front()->isEnabledTo( this );
    m_label->setEnabled( enabled );
    m_descriptionLabel->setEnabled( enabled );
}

QAbstractButton *SettingsRow::clickTarget() const
{
    const auto button = qobject_cast<QAbstractButton *>( m_controls.front() );
    return ( button && ( isSwitch( button ) || qobject_cast<QToolButton *>( button ) ) ) ? button : nullptr;
}

bool SettingsRow::eventFilter( QObject *watched, QEvent *event )
{
    QWidget *const control = qobject_cast<QWidget *>( watched );

    switch( event->type() )
    {
    case QEvent::ShowToParent:
    case QEvent::HideToParent:
        updateVisibility();
        break;
    case QEvent::EnabledChange:
        updateEnabled();
        break;
    case QEvent::Wheel:
        // scroll the page, do not change a value by accident
        if( !control->hasFocus() && !qobject_cast<QAbstractItemView *>( control ) )
        {
            event->ignore();
            return true;
        }
        break;
    case QEvent::Paint:
        if( isSwitch( control ) )
        {
            paintSwitch( static_cast<QAbstractButton *>( control ) );
            return true;
        }
        break;
    case QEvent::MouseButtonPress:
    case QEvent::MouseButtonDblClick:
        if( isSwitch( control ) && static_cast<QMouseEvent *>( event )->button() == Qt::LeftButton )
            return true;
        break;
    case QEvent::MouseButtonRelease:
        if( isSwitch( control ) && static_cast<QMouseEvent *>( event )->button() == Qt::LeftButton )
        {
            if( control->rect().contains( static_cast<QMouseEvent *>( event )->position().toPoint() ) )
                static_cast<QAbstractButton *>( control )->click();
            return true;
        }
        break;
    default:
        break;
    }

    return QWidget::eventFilter( watched, event );
}

void SettingsRow::paintSwitch( QAbstractButton *button ) const
{
    const auto &t = NativeStyle::tokens();
    const bool enabled = button->isEnabled();
    const bool on = button->isChecked();

    QPainter painter( button );
    painter.setRenderHint( QPainter::Antialiasing );

    const QRectF track( QPointF( 4, 4 ), SWITCH_SIZE );
    const bool atEnd = on != ( button->layoutDirection() == Qt::RightToLeft );

    if( button->hasFocus() )
    {
        painter.setPen( QPen( t.borderFocus, 2 ) );
        painter.setBrush( Qt::NoBrush );
        painter.drawRoundedRect( track.adjusted( -3, -3, 3, 3 ), 15, 15 );
    }

    if( on )
    {
        painter.setPen( Qt::NoPen );
        painter.setBrush( enabled ? ( underMouse() ? t.fillHover : t.fill ) : t.quietPressed );
        painter.drawRoundedRect( track, 12, 12 );
    }
    else
    {
        painter.setPen( QPen( enabled ? t.borderField : t.quietPressed, 1 ) );
        painter.setBrush( enabled && underMouse() ? t.quietHover : t.quiet );
        painter.drawRoundedRect( track.adjusted( 0.5, 0.5, -0.5, -0.5 ), 11.5, 11.5 );
    }

    const qreal size = 16;
    const qreal x = atEnd ? track.right() - 4 - size : track.left() + 4;
    painter.setPen( Qt::NoPen );
    painter.setBrush( on ? ( enabled ? t.onFill : t.bgWindow ) : ( enabled ? t.textSecondary : t.textDisabled ) );
    painter.drawEllipse( QRectF( x, track.center().y() - size / 2, size, size ) );
}

void SettingsRow::paintEvent( QPaintEvent * )
{
    const auto section = qobject_cast<SettingsSection *>( parentWidget() ? parentWidget()->parentWidget() : nullptr );
    if( !section )
        return;

    QPainter painter( this );
    if( !section->isFirstVisible( this ) )
        painter.fillRect( QRect( 0, 0, width(), 1 ), NativeStyle::tokens().borderSubtle );
}

void SettingsRow::mouseReleaseEvent( QMouseEvent *event )
{
    if( event->button() == Qt::LeftButton && rect().contains( event->position().toPoint() ) )
    {
        if( const auto button = clickTarget() )
        {
            if( button->isEnabled() )
            {
                button->setFocus( Qt::MouseFocusReason );
                button->click();
            }
        }
        else if( m_controls.front()->isEnabled() && m_controls.front()->focusPolicy() != Qt::NoFocus )
            m_controls.front()->setFocus( Qt::MouseFocusReason );
    }
    QWidget::mouseReleaseEvent( event );
}

void SettingsRow::enterEvent( QEnterEvent *event )
{
    if( const auto button = clickTarget() )
        button->update();
    QWidget::enterEvent( event );
}

void SettingsRow::leaveEvent( QEvent *event )
{
    if( const auto button = clickTarget() )
        button->update();
    QWidget::leaveEvent( event );
}

/*********************************************************************
 * SettingsSection
 *********************************************************************/

SettingsSection::SettingsSection( const QString &title, QWidget *parent )
    : QWidget( parent )
{
    setSizePolicy( QSizePolicy::Preferred, QSizePolicy::Fixed );

    m_layout = new QVBoxLayout( this );
    m_layout->setContentsMargins( 0, 0, 0, 0 );
    m_layout->setSpacing( 12 );

    m_header = new QHBoxLayout;
    m_header->setContentsMargins( 0, 0, 0, 0 );
    m_layout->addLayout( m_header );

    if( !title.isEmpty() )
    {
        m_title = new QLabel( title, this );
        m_title->setProperty( "sectionTitle", true );
        m_title->setWordWrap( true );
        m_header->addWidget( m_title, 1 );
    }

    m_box = new QFrame( this );
    m_box->setProperty( "settingsBox", true );
    m_layout->addWidget( m_box );

    m_boxLayout = new QVBoxLayout( m_box );
    m_boxLayout->setContentsMargins( 1, 1, 1, 1 );
    m_boxLayout->setSpacing( 0 );
    m_box->hide();
}

SettingsRow *SettingsSection::add( SettingsRow *row )
{
    row->setSection( this );
    insert( -1, row );

    for( QWidget *widget = parentWidget(); widget; widget = widget->parentWidget() )
    {
        if( const auto page = qobject_cast<SettingsPage *>( widget ) )
        {
            page->m_rows.append( row );
            break;
        }
    }
    return row;
}

SettingsRow *SettingsSection::add( QLabel *label, const QList<QWidget *> &controls )
{
    return add( new SettingsRow( label, controls ) );
}

SettingsRow *SettingsSection::add( QAbstractButton *button )
{
    return add( new SettingsRow( nullptr, { button } ) );
}

void SettingsSection::setAction( QWidget *action )
{
    m_header->addWidget( action );
}

void SettingsSection::addAboveBox( QWidget *widget )
{
    m_layout->insertWidget( m_layout->indexOf( m_box ), widget );
    m_aboveBox.append( widget );
    updateVisibility();
}

int SettingsSection::indexOf( SettingsRow *row ) const
{
    return m_boxLayout->indexOf( row );
}

void SettingsSection::insert( int index, SettingsRow *row )
{
    const bool isHidden = row->isHidden() && row->testAttribute( Qt::WA_WState_ExplicitShowHide );
    m_boxLayout->insertWidget( index, row );
    row->setVisible( !isHidden );
    row->installEventFilter( this );
    updateVisibility();
}

void SettingsSection::remove( SettingsRow *row )
{
    row->removeEventFilter( this );
    m_boxLayout->removeWidget( row );
    updateVisibility();
}

QList<SettingsRow *> SettingsSection::rows() const
{
    QList<SettingsRow *> rows;
    for( int i = 0; i < m_boxLayout->count(); ++i )
    {
        if( const auto row = qobject_cast<SettingsRow *>( m_boxLayout->itemAt( i )->widget() ) )
            rows.append( row );
    }
    return rows;
}

bool SettingsSection::isFirstVisible( const SettingsRow *row ) const
{
    for( const SettingsRow *const other : rows() )
    {
        if( !other->isHidden() )
            return other == row;
    }
    return true;
}

void SettingsSection::updateVisibility()
{
    bool hasRow = false;
    for( const SettingsRow *const row : rows() )
        hasRow = hasRow || !row->isHidden();

    m_box->setVisible( hasRow );
    setVisible( hasRow || !m_aboveBox.isEmpty() );
}

bool SettingsSection::eventFilter( QObject *watched, QEvent *event )
{
    if( event->type() == QEvent::ShowToParent || event->type() == QEvent::HideToParent )
    {
        updateVisibility();
        m_box->update();
    }
    return QWidget::eventFilter( watched, event );
}

/*********************************************************************
 * SettingsPage
 *********************************************************************/

SettingsPage::SettingsPage( QWidget *parent )
    : QWidget( parent )
{
    const auto layout = new QVBoxLayout( this );
    layout->setContentsMargins( 0, 0, 0, 0 );

    m_scrollArea = new QScrollArea( this );
    m_scrollArea->setFrameStyle( QFrame::NoFrame );
    m_scrollArea->setWidgetResizable( true );
    m_scrollArea->setHorizontalScrollBarPolicy( Qt::ScrollBarAlwaysOff );
    m_scrollArea->setFocusPolicy( Qt::NoFocus );
    layout->addWidget( m_scrollArea );

    const auto content = new QWidget;
    const auto contentLayout = new QHBoxLayout( content );
    contentLayout->setContentsMargins( SIDE_MARGIN, 8, SIDE_MARGIN, 24 );

    const auto column = new QWidget;
    column->setMaximumWidth( COLUMN_WIDTH );
    m_column = new QVBoxLayout( column );
    m_column->setContentsMargins( 0, 0, 0, 0 );
    m_column->setSpacing( 32 );
    m_column->addStretch();

    contentLayout->addStretch( 1 );
    contentLayout->addWidget( column, 1000 );
    contentLayout->addStretch( 1 );

    m_scrollArea->setWidget( content );

    // stay aligned with the title, which has no scroll bar
    connect( m_scrollArea->verticalScrollBar(), &QScrollBar::rangeChanged, this,
             [contentLayout, scrollBar = m_scrollArea->verticalScrollBar()]( int, int max )
    {
        const int extent = max > 0 ? scrollBar->sizeHint().width() : 0;
        QMargins margins( SIDE_MARGIN, 8, SIDE_MARGIN - extent, 24 );
        contentLayout->setContentsMargins( margins );
    } );

    // the scroll area only does it when the focus was already in the page
    connect( qApp, &QApplication::focusChanged, this, [this]( QWidget *old, QWidget *now )
    {
        if( now && now != old && m_scrollArea->widget()->isAncestorOf( now ) )
            m_scrollArea->ensureWidgetVisible( now, 0, SIDE_MARGIN );
    } );
}

SettingsSection *SettingsPage::addSection( const QString &title )
{
    const auto section = new SettingsSection( title );
    addWidget( section );
    section->hide(); // until it has something to display
    m_sections.append( section );
    return section;
}

void SettingsPage::addWidget( QWidget *widget )
{
    m_column->insertWidget( m_column->count() - 1, widget );
}

void SettingsPage::clear()
{
    for( const auto &section : std::as_const( m_sections ) )
        delete section.data();
    m_sections.clear();
    m_scrollArea->verticalScrollBar()->setValue( 0 );
}

QList<SettingsRow *> SettingsPage::rows() const
{
    QList<SettingsRow *> rows;
    for( const auto &row : m_rows )
    {
        if( row )
            rows.append( row );
    }
    return rows;
}

void SettingsPage::storeInitialValues()
{
    for( SettingsRow *const row : rows() )
        row->storeInitialValue();
}

bool SettingsPage::isModified() const
{
    for( const SettingsRow *const row : rows() )
    {
        if( row->isModified() )
            return true;
    }
    return false;
}

QStringList SettingsPage::modifiedTitles() const
{
    QStringList titles;
    for( const SettingsRow *const row : rows() )
    {
        if( row->isModified() )
            titles.append( row->title() );
    }
    return titles;
}

/*********************************************************************
 * SettingsCard
 *********************************************************************/

SettingsCard::SettingsCard( Picture picture, QRadioButton *button, QWidget *parent )
    : QFrame( parent )
    , m_picture( picture )
    , m_button( button )
{
    const bool isUnavailable = button->isHidden() && button->testAttribute( Qt::WA_WState_ExplicitShowHide );

    const auto layout = new QVBoxLayout( this );
    layout->setContentsMargins( 12, 12, 12, 8 );
    layout->setSpacing( 8 );
    layout->addSpacing( 120 );
    layout->addWidget( button );
    setToolTip( button->toolTip() );

    connect( button, &QRadioButton::toggled, this, qOverload<>( &QWidget::update ) );
    button->installEventFilter( this );
    // the choice may not be available
    if( isUnavailable )
        hide();
}

bool SettingsCard::eventFilter( QObject *watched, QEvent *event )
{
    // the card goes away with its choice
    if( event->type() == QEvent::HideToParent )
        hide();
    else if( event->type() == QEvent::ShowToParent )
        show();
    return QFrame::eventFilter( watched, event );
}

void SettingsCard::mouseReleaseEvent( QMouseEvent *event )
{
    if( event->button() == Qt::LeftButton && rect().contains( event->position().toPoint() ) )
    {
        m_button->setFocus( Qt::MouseFocusReason );
        m_button->click();
    }
}

void SettingsCard::enterEvent( QEnterEvent *event )
{
    update();
    QFrame::enterEvent( event );
}

void SettingsCard::leaveEvent( QEvent *event )
{
    update();
    QFrame::leaveEvent( event );
}

void SettingsCard::paintEvent( QPaintEvent * )
{
    const auto &t = NativeStyle::tokens();

    QPainter painter( this );
    painter.setRenderHint( QPainter::Antialiasing );

    const bool checked = m_button->isChecked();
    const qreal line = checked ? 2 : 1;
    painter.setPen( QPen( checked ? t.fill : ( underMouse() ? t.borderField : t.borderSubtle ), line ) );
    painter.setBrush( t.bgWindow );
    painter.drawRoundedRect( QRectF( rect() ).adjusted( line / 2, line / 2, -line / 2, -line / 2 ), 8, 8 );

    paintPicture( painter, QRectF( 12, 12, width() - 24, 116 ) );
}

void SettingsCard::paintPicture( QPainter &painter, const QRectF &rect ) const
{
    const auto &t = NativeStyle::tokens();

    const auto box = [&painter, &rect]( qreal x, qreal y, qreal w, qreal h, qreal radius, const QColor &color )
    {
        // in percentages of the picture
        painter.setPen( Qt::NoPen );
        painter.setBrush( color );
        painter.drawRoundedRect( QRectF( rect.x() + rect.width() * x / 100, rect.y() + rect.height() * y / 100,
                                         rect.width() * w / 100, rect.height() * h / 100 ), radius, radius );
    };

    painter.setPen( QPen( t.borderSubtle, 1 ) );
    painter.setBrush( t.bgSurface );
    painter.drawRoundedRect( rect.adjusted( 0.5, 0.5, -0.5, -0.5 ), 6, 6 );

    switch( m_picture )
    {
    case Modern:
        box( 5, 8, 20, 84, 4, t.quietHover );
        box( 32, 10, 22, 6, 3, t.text );
        for( int row = 0; row < 2; ++row )
            for( int column = 0; column < 3; ++column )
                box( 32 + column * 21.5, 25 + row * 26, 18.5, 21, 3, t.quietPressed );
        box( 41, 81, 44, 11, 6, t.fill );
        break;
    case Classic:
        for( int i = 0; i < 6; ++i )
            box( 5 + i * 12, 6, 8, 4, 2, t.borderField );
        box( 4, 16, 92, 58, 2, Qt::black );
        box( 4, 80, 92, 3, 1, t.quietPressed );
        box( 4, 80, 38, 3, 1, t.fill );
        for( int i = 0; i < 6; ++i )
            box( 4 + i * 7, 88, 4.5, 6, 3, t.borderField );
        break;
    case Skin:
        box( 20, 20, 60, 58, 14, t.borderField );
        box( 28, 30, 44, 18, 4, t.bgWindow );
        for( int i = 0; i < 5; ++i )
            box( 28 + i * 9.6, 58, 5.5, 9, 6, t.progress );
        break;
    }
}

/*********************************************************************
 * SubtitlePreview
 *********************************************************************/

SubtitlePreview::SubtitlePreview( QWidget *parent )
    : QWidget( parent )
{
    setFixedHeight( 120 );
    setAttribute( Qt::WA_OpaquePaintEvent, false );
}

void SubtitlePreview::setLook( const Look &look )
{
    m_look = look;
    update();
}

void SubtitlePreview::paintEvent( QPaintEvent * )
{
    QPainter painter( this );
    painter.setRenderHint( QPainter::Antialiasing );
    painter.setPen( Qt::NoPen );
    painter.setBrush( Qt::black );
    painter.drawRoundedRect( rect(), 8, 8 );

    QFont font( m_look.font );
    font.setPixelSize( qBound( 8, 20 * m_look.scale / 100, 72 ) );
    font.setBold( true );

    const QString text = qtr( "We should have left before the rain." );
    const QFontMetricsF metrics( font );
    const qreal width = metrics.horizontalAdvance( text );
    const QPointF origin( ( this->width() - width ) / 2, height() - 16 - metrics.descent() );

    QPainterPath path;
    path.addText( origin, font, text );

    if( m_look.hasBackground )
    {
        painter.setBrush( QColor( 90, 90, 90 ) );
        painter.drawRect( QRectF( origin.x() - 6, origin.y() - metrics.ascent() - 2,
                                  width + 12, metrics.height() + 4 ) );
    }

    if( m_look.hasShadow )
    {
        painter.setBrush( QColor( 128, 128, 128 ) );
        painter.drawPath( path.translated( 2, 2 ) );
    }

    if( m_look.outline > 0 )
    {
        painter.setPen( QPen( m_look.outlineColor, font.pixelSize() * m_look.outline / 100. * 2,
                              Qt::SolidLine, Qt::RoundCap, Qt::RoundJoin ) );
        painter.setBrush( Qt::NoBrush );
        painter.drawPath( path );
    }

    painter.setPen( Qt::NoPen );
    painter.setBrush( m_look.color );
    painter.drawPath( path );
}
