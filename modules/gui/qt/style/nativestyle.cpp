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
#include "nativestyle.hpp"
#include "designtokens.hpp"
#include "util/colorizedsvgicon.hpp"

#include <QAbstractButton>
#include <QAbstractItemView>
#include <QApplication>
#include <QLabel>
#include <QDialogButtonBox>
#include <QGroupBox>
#include <QHeaderView>
#include <QMenu>
#include <QPainterPath>
#include <QPointer>
#include <QPushButton>
#include <QRegion>
#include <QStackedWidget>
#include <QStyleFactory>
#include <QStyleHints>
#include <QTabBar>
#include <QTreeView>

#ifdef QT_HAS_X11_COMPOSITOR
#include "maininterface/compositor_x11_utils.hpp"
#include <X11/Xlib.h>
#endif

using namespace DesignTokens;

namespace {

constexpr int MENU_RADIUS = 12;

struct WidgetState
{
    QPointer<NativeStyle> style;
    Tokens tokens;
    bool isDark = false;
    bool initialized = false;
};

WidgetState& state()
{
    static WidgetState s;
    return s;
}

// @name@ is replaced by the color of this name
const char* const STYLE_SHEET = R"QSS(
QDialog, QMessageBox, QWizard, QMainWindow, QFrame[window="true"], QWidget[window="true"] {
    background: @window@;
    color: @text@;
}

QWidget:disabled { color: @textDisabled@; }

/* some systems have other fonts for these */
QAbstractItemView, QHeaderView, QMenu, QMenuBar, QMessageBox, QToolTip, QToolButton, QStatusBar { font-family: @fonts@; }

QLabel { background: transparent; }
QLabel[secondary="true"] { color: @textSecondary@; }
QLabel[title="true"] { font-size: 20px; font-weight: 600; }
QLabel[pageTitle="true"] { font-size: 36px; font-weight: 700; }
QLabel[sectionTitle="true"] { font-size: 17px; font-weight: 700; }
QLabel[strong="true"] { font-weight: 600; }
QLabel[small="true"] { font-size: 12px; color: @textSecondary@; }
QLabel[success="true"] { color: @textSuccess@; }
QLabel[danger="true"] { color: @textDanger@; }
QLabel[error="true"] { font-size: 12px; color: @textDanger@; }
QLabel[small="true"]:disabled, QLabel[secondary="true"]:disabled { color: @textDisabled@; }
QLabel[keyField="true"] {
    background: @surface@; border: 2px solid @focus@; border-radius: 8px; font-size: 14px; font-weight: 600;
}
QLabel[warningBox="true"] {
    background: @warning@; color: @textWarning@; border-radius: 8px; padding: 10px 12px;
}

/* preferences */

QFrame[settingsBox="true"] { background: @window@; border: 1px solid @borderSubtle@; border-radius: 8px; padding: 0; }
QFrame[sidebar="true"] { background: @surface@; border: 1px solid @borderSubtle@; border-radius: 16px; }

QMessageBox QLabel#qt_msgbox_label { font-weight: 600; }
QMessageBox QLabel#qt_msgbox_informativelabel { min-width: 320px; color: @textSecondary@; }

QToolTip {
    background: @raised@;
    color: @text@;
    border: 1px solid @border@;
    padding: 4px 6px;
}

/* buttons */

QPushButton, QToolButton[popupMode="1"], QToolButton[pill="true"] {
    background: @quiet@;
    color: @text@;
    border: 2px solid transparent;
    border-radius: 17px;
    min-height: 26px;
    padding: 2px 14px;
    font-weight: 500;
}
QPushButton:hover, QToolButton[popupMode="1"]:hover, QToolButton[pill="true"]:hover { background: @quietHover@; }
QPushButton:pressed, QToolButton[popupMode="1"]:pressed, QToolButton[pill="true"]:pressed { background: @quietPressed@; }
QPushButton:checked { background: @quietHover@; }
QPushButton:focus, QToolButton[popupMode="1"]:focus, QToolButton[pill="true"]:focus { border-color: @focus@; }
QPushButton:disabled { background: @quiet@; color: @textDisabled@; }

QPushButton[main="true"], QToolButton[main="true"] { background: @fill@; color: @onFill@; }
QPushButton[main="true"]:hover, QToolButton[main="true"]:hover { background: @fillHover@; }
QPushButton[main="true"]:pressed, QToolButton[main="true"]:pressed { background: @fillPressed@; }
QPushButton[main="true"]:disabled, QToolButton[main="true"]:disabled { background: @quiet@; color: @textDisabled@; }

QPushButton[danger="true"] { background: #e7000b; color: #ffffff; }
QPushButton[danger="true"]:hover { background: #c10007; }
QPushButton[danger="true"]:pressed { background: #9f0712; }
QPushButton[quiet="true"] { background: @quiet@; color: @text@; }
QPushButton[quiet="true"]:hover { background: @quietHover@; }

QPushButton::menu-indicator { image: url(:/style/chevron_down_@variant@.svg); width: 12px; height: 12px;
    subcontrol-origin: padding; subcontrol-position: center right; right: 10px; }

QPushButton:flat { background: transparent; }
QPushButton:flat:hover { background: @hover@; }

QToolButton {
    background: transparent;
    color: @text@;
    border: 2px solid transparent;
    border-radius: 8px;
    padding: 4px;
}
QToolButton:hover { background: @selected@; }
QToolButton:pressed, QToolButton:checked { background: @quietHover@; }
QToolButton:focus { border-color: @focus@; }
QToolButton[link="true"], QPushButton[link="true"] { background: transparent; color: @textBrand@; font-weight: 500; }
QToolButton[link="true"]:hover, QPushButton[link="true"]:hover { background: @hover@; }
QToolButton[link="true"]:disabled { color: @textDisabled@; }
QToolButton[nav="true"] { padding: 6px 4px; min-height: 24px; spacing: 8px; }
QToolButton[nav="true"]:hover { background: @hoverOnSurface@; }
QToolButton[nav="true"]:checked, QToolButton[nav="true"]:pressed { background: @selected@; color: @textBrand@; font-weight: 500; }
QToolButton::menu-indicator { image: none; }
QToolButton[popupMode="1"] { padding-right: 38px; }
QToolButton::menu-button {
    border: none;
    border-left: 1px solid @quietPressed@;
    border-top-right-radius: 15px;
    border-bottom-right-radius: 15px;
    width: 30px;
}
QToolButton[main="true"]::menu-button { border-left-color: @onFillLine@; }
QToolButton::menu-arrow { image: url(:/style/chevron_down_@variant@.svg); width: 12px; height: 12px; }
QToolButton[main="true"]::menu-arrow { image: url(:/style/chevron_down_@onFillVariant@.svg); }
QToolButton[main="true"]::menu-arrow:disabled { image: url(:/style/chevron_down_disabled.svg); }
QToolButton[main="true"]::menu-button:disabled { border-left-color: @border@; }

/* fields */

QLineEdit, QTextEdit, QPlainTextEdit, QTextBrowser, QAbstractSpinBox, QComboBox {
    background: @window@;
    color: @text@;
    border: 1px solid @field@;
    border-radius: 8px;
    selection-background-color: @fill@;
    selection-color: @onFill@;
}
QLineEdit, QAbstractSpinBox, QComboBox { min-height: 24px; padding: 3px 9px; }
QTextEdit, QPlainTextEdit, QTextBrowser { padding: 6px; }
QLineEdit:hover, QTextEdit:hover, QPlainTextEdit:hover, QAbstractSpinBox:hover, QComboBox:hover { border-color: @text@; }
QLineEdit:focus, QTextEdit:focus, QPlainTextEdit:focus, QAbstractSpinBox:focus, QComboBox:focus { border: 2px solid @focus@; }
QLineEdit:focus, QAbstractSpinBox:focus, QComboBox:focus { padding: 2px 8px; }
QTextEdit:focus, QPlainTextEdit:focus, QTextBrowser:focus { padding: 5px; }
QLineEdit:disabled, QTextEdit:disabled, QPlainTextEdit:disabled, QAbstractSpinBox:disabled, QComboBox:disabled {
    background: @quiet@; color: @textDisabled@; border-color: @quiet@;
}
QTextBrowser, QTextEdit:read-only, QPlainTextEdit:read-only { border-color: @border@; }
QTextBrowser:focus, QTextEdit:read-only:focus, QPlainTextEdit:read-only:focus { border-color: @focus@; }
QLineEdit:read-only { background: @surface@; border-color: @border@; color: @textSecondary@; }
QComboBox QLineEdit, QAbstractSpinBox QLineEdit, QComboBox QLineEdit:focus {
    background: transparent; border: none; border-radius: 0; padding: 0; min-height: 0;
}

QComboBox { padding-right: 26px; }
QComboBox:focus { padding-right: 25px; }
QComboBox::drop-down { border: none; width: 26px; subcontrol-origin: border; subcontrol-position: center right; }
QComboBox::down-arrow { image: url(:/style/chevron_down_@variant@.svg); width: 12px; height: 12px; }
QComboBox::down-arrow:disabled { image: url(:/style/chevron_down_disabled.svg); }
QComboBox QAbstractItemView { background: @raised@; border: 1px solid @border@; border-radius: 8px; padding: 4px; outline: none; }
QComboBox QAbstractItemView::item { min-height: 30px; padding: 0 8px; border-radius: 6px; }

QAbstractSpinBox { padding-right: 24px; }
QAbstractSpinBox:focus { padding-right: 23px; }
QAbstractSpinBox::up-button, QAbstractSpinBox::down-button {
    background: transparent; border: none; width: 22px; subcontrol-origin: border;
}
QAbstractSpinBox::up-button { subcontrol-position: top right; margin: 3px 3px 0 0; }
QAbstractSpinBox::down-button { subcontrol-position: bottom right; margin: 0 3px 3px 0; }
QAbstractSpinBox::up-button:hover, QAbstractSpinBox::down-button:hover { background: @selected@; border-radius: 4px; }
QAbstractSpinBox::up-arrow { image: url(:/style/chevron_up_@variant@.svg); width: 10px; height: 10px; }
QAbstractSpinBox::down-arrow { image: url(:/style/chevron_down_@variant@.svg); width: 10px; height: 10px; }
QAbstractSpinBox::up-arrow:disabled, QAbstractSpinBox::up-arrow:off { image: url(:/style/chevron_up_disabled.svg); }
QAbstractSpinBox::down-arrow:disabled, QAbstractSpinBox::down-arrow:off { image: url(:/style/chevron_down_disabled.svg); }

/* choices */

QCheckBox, QRadioButton { background: transparent; spacing: 8px; min-height: 24px; }
QCheckBox[switch="true"] { min-width: 48px; max-width: 48px; min-height: 32px; max-height: 32px; }
QCheckBox::indicator, QRadioButton::indicator, QGroupBox::indicator,
QAbstractItemView::indicator {
    width: 16px; height: 16px;
    background: @window@;
    border: 1px solid @field@;
    border-radius: 4px;
}
QRadioButton::indicator { border-radius: 9px; }
QCheckBox::indicator:hover, QRadioButton::indicator:hover, QGroupBox::indicator:hover { border-color: @text@; }
QCheckBox::indicator:checked, QGroupBox::indicator:checked, QAbstractItemView::indicator:checked {
    background: @fill@; border-color: @fill@; image: url(:/style/check_@onFillName@.svg);
}
QCheckBox::indicator:indeterminate, QAbstractItemView::indicator:indeterminate { background: @field@; border-color: @field@; }
QRadioButton::indicator:checked { background: @fill@; border-color: @fill@; image: url(:/style/dot_@onFillName@.svg); }
QCheckBox::indicator:focus, QRadioButton::indicator:focus, QGroupBox::indicator:focus { border: 2px solid @focus@; width: 14px; height: 14px; }
QCheckBox::indicator:disabled, QRadioButton::indicator:disabled, QGroupBox::indicator:disabled { background: @quiet@; border-color: @quietPressed@; }

/* groups */

QGroupBox {
    background: transparent;
    border: 1px solid @borderSubtle@;
    border-radius: 8px;
    margin: 0;
    padding: 34px 4px 4px 4px;
    font-weight: 600;
}
QGroupBox[title=""] { padding-top: 4px; }
QGroupBox[flat="true"] { border: none; padding: 26px 0 0 0; }
QGroupBox[flat="true"][title=""] { padding-top: 0; }
QGroupBox::title { subcontrol-origin: border; subcontrol-position: top left; left: 16px; top: 12px; color: @text@; }
QGroupBox[flat="true"]::title { left: 0; top: 2px; }

/* tabs */

QTabWidget::pane { border: none; }
QTabWidget::tab-bar { left: 0; alignment: left; }
QTabBar { background: @quiet@; border-radius: 16px; }
QTabBar::tab {
    background: transparent;
    color: @textSecondary@;
    border: 2px solid transparent;
    border-radius: 14px;
    margin: 2px;
    padding: 2px 12px;
    min-height: 20px;
    font-weight: 500;
}
QTabBar::tab:hover { color: @text@; }
QTabBar::tab:selected { background: @segment@; color: @text@; }
QTabBar::tab:focus { border-color: @focus@; }
QTabBar::tab:disabled { color: @textDisabled@; }
QTabBar::scroller { width: 56px; }
QTabBar QToolButton { background: @quiet@; border: 2px solid transparent; border-radius: 8px; margin: 0; padding: 0; min-height: 0; min-width: 0; }
QTabBar QToolButton:hover { background: @quietHover@; }
QTabBar QToolButton:focus { border-color: @focus@; }
QTabBar QToolButton::left-arrow { image: url(:/style/chevron_left_@variant@.svg); width: 12px; height: 12px; }
QTabBar QToolButton::right-arrow { image: url(:/style/chevron_right_@variant@.svg); width: 12px; height: 12px; }
QTabBar QToolButton::left-arrow:disabled { image: url(:/style/chevron_left_disabled.svg); }
QTabBar QToolButton::right-arrow:disabled { image: url(:/style/chevron_right_disabled.svg); }

/* lists */

QAbstractItemView {
    background: @window@;
    alternate-background-color: @surface@;
    color: @text@;
    border: 1px solid @border@;
    border-radius: 8px;
    padding: 4px;
    outline: none;
    selection-background-color: @selected@;
    selection-color: @text@;
}
QAbstractItemView:focus { border-color: @focus@; }
QTreeView::item, QListView::item, QTableView::item { min-height: 28px; padding: 0 4px; border: none; }
QListView::item { border-radius: 6px; }
QTreeView::item:hover, QListView::item:hover, QTableView::item:hover { background: @hover@; }
QTreeView::item:selected, QListView::item:selected, QTableView::item:selected { background: @selected@; color: @text@; }
QTreeView[nav="true"], QTreeView[nav="true"]:focus { background: transparent; border: none; padding: 0; }
QTreeView[nav="true"]::item { min-height: 32px; border-radius: 8px; }
QTreeView[nav="true"]::item:hover { background: @hoverOnSurface@; }
QTreeView[nav="true"]::item:selected { background: @selected@; color: @textBrand@; }
QTreeView[nav="true"]::item:selected:focus { border: 2px solid @focus@; }
QTreeView::branch { background: transparent; }
QTreeView::branch:has-children:closed { image: url(:/style/chevron_@forward@_@variant@.svg); }
QTreeView::branch:has-children:open { image: url(:/style/chevron_down_@variant@.svg); }
QHeaderView, QTableCornerButton::section { background: @window@; border: none; border-radius: 0; padding: 0; }
QHeaderView::section {
    background: @window@;
    color: @text@;
    border: none;
    border-bottom: 1px solid @borderSubtle@;
    padding: 6px 8px;
    font-weight: 600;
}
QHeaderView::section:hover { background: @hover@; }
QHeaderView::up-arrow { image: url(:/style/chevron_up_@variant@.svg); width: 12px; height: 12px; right: 6px; }
QHeaderView::down-arrow { image: url(:/style/chevron_down_@variant@.svg); width: 12px; height: 12px; right: 6px; }

QScrollArea, QStackedWidget { background: transparent; border: none; }
QScrollArea > QWidget > QWidget { background: transparent; }

QScrollBar { background: transparent; border: none; }
QScrollBar:vertical { width: 12px; }
QScrollBar:horizontal { height: 12px; }
QScrollBar::handle { background: @quietPressed@; border-radius: 3px; margin: 3px; }
QScrollBar::handle:vertical { min-height: 32px; }
QScrollBar::handle:horizontal { min-width: 32px; }
QScrollBar::handle:hover { background: @field@; }
QScrollBar::add-line, QScrollBar::sub-line { width: 0; height: 0; border: none; }
QScrollBar::add-page, QScrollBar::sub-page { background: transparent; }

/* values */

QSlider::groove:horizontal { background: @quietPressed@; height: 4px; border-radius: 2px; }
QSlider::sub-page:horizontal { background: @fill@; border-radius: 2px; }
QSlider::handle:horizontal { background: @fill@; width: 14px; height: 14px; margin: -5px 0; border-radius: 7px; }
QSlider::groove:vertical { background: @quietPressed@; width: 4px; border-radius: 2px; }
QSlider::add-page:vertical { background: @fill@; border-radius: 2px; }
QSlider::handle:vertical { background: @fill@; width: 14px; height: 14px; margin: 0 -5px; border-radius: 7px; }
QSlider::handle:hover { background: @fillHover@; }
QSlider::handle:focus { border: 2px solid @focus@; }
QSlider::sub-page:horizontal:disabled, QSlider::add-page:vertical:disabled, QSlider::handle:disabled { background: @textDisabled@; }

QProgressBar { background: @quiet@; color: @text@; border: none; border-radius: 4px; text-align: center; }
QProgressBar::chunk { background: @fill@; border-radius: 4px; }
QProgressBar[thin="true"] { min-height: 4px; max-height: 4px; border-radius: 2px; }
QProgressBar[thin="true"]::chunk { border-radius: 2px; }

/* menus */

QMenuBar { background: @window@; color: @text@; padding: 2px; }
QMenuBar::item { background: transparent; border-radius: 6px; padding: 5px 9px; }
QMenuBar::item:selected { background: @selected@; }
QMenu {
    background: @raised@;
    color: @text@;
    border: 1px solid @borderSubtle@;
    border-radius: @menuRadius@px;
    padding: 6px;
}
QMenu::item { background: transparent; border-radius: 6px; min-height: 20px; padding: 6px 24px 6px 12px; margin: 0; }
QMenu::item:selected { background: @menuSelected@; }
QMenu::item:disabled { color: @textDisabled@; }
QMenu::icon { left: 10px; }
QMenu::separator { background: @borderSubtle@; height: 1px; margin: 6px 4px; }
QMenu::indicator { width: 16px; height: 16px; left: 8px; }
QMenu::indicator:checked { image: url(:/style/check_@variant@.svg); }
QMenu::right-arrow { image: url(:/style/chevron_right_@variant@.svg); width: 12px; height: 12px; right: 8px; }
QMenu::left-arrow { image: url(:/style/chevron_left_@variant@.svg); width: 12px; height: 12px; left: 8px; }

QStatusBar { background: @window@; border-top: 1px solid @borderSubtle@; }
QStatusBar::item { border: none; }
QSplitter::handle { background: transparent; }
QFrame[frameShape="HLine"], QFrame[frameShape="VLine"], QFrame[frameShape="4"], QFrame[frameShape="5"] {
    background: @borderSubtle@; border: none;
}
QFrame[frameShape="HLine"], QFrame[frameShape="4"] { max-height: 1px; }
QFrame[frameShape="VLine"], QFrame[frameShape="5"] { max-width: 1px; }
)QSS";

bool hasCompositor()
{
#ifdef QT_HAS_X11_COMPOSITOR
    if (const auto x11 = qApp->nativeInterface<QNativeInterface::QX11Application>())
        return vlc::wmScreenHasCompositor(x11->connection(), DefaultScreen(x11->display()));
#endif
    return true;
}

QString makeStyleSheet(const Tokens& t, bool isDark)
{
    const auto variant = [](bool light) { return light ? QStringLiteral("dark") : QStringLiteral("light"); };
    const bool lightOnFill = luminance(t.onFill) > 0.5;

    QColor onFillLine = t.onFill;
    onFillLine.setAlphaF(0.4f);

    QStringList fonts;
    for (const QString& family : QApplication::font().families())
        fonts.push_back('"' + QString(family).remove('"') + '"');

    const std::pair<const char*, QString> values[] = {
        { "window", t.bgWindow.name() },
        { "fonts", fonts.join(QStringLiteral(", ")) },
        { "surface", t.bgSurface.name() },
        { "raised", t.bgRaised.name() },
        { "hover", t.bgHover.name() },
        { "selected", t.bgSelected.name() },
        { "hoverOnSurface", isDark ? t.bgRaised.name() : t.bgHover.name() },
        { "warning", t.bgWarning.name() },
        { "textDanger", t.textDanger.name() },
        { "textSuccess", t.textSuccess.name() },
        { "textWarning", t.textWarning.name() },
        // the menus are raised, a lighter color is needed on them
        { "menuSelected", isDark ? t.quiet.lighter(130).name() : t.bgSelected.name() },
        { "segment", isDark ? t.quietHover.name() : t.bgWindow.name() },
        { "fill", t.fill.name() },
        { "fillHover", t.fillHover.name() },
        { "fillPressed", t.fillPressed.name() },
        { "onFill", t.onFill.name() },
        { "onFillLine", QStringLiteral("rgba(%1,%2,%3,40%)").arg(t.onFill.red()).arg(t.onFill.green()).arg(t.onFill.blue()) },
        { "onFillName", lightOnFill ? QStringLiteral("white") : QStringLiteral("black") },
        { "onFillVariant", variant(lightOnFill) },
        { "variant", variant(isDark) },
        { "forward", QGuiApplication::isRightToLeft() ? QStringLiteral("left") : QStringLiteral("right") },
        { "quiet", t.quiet.name() },
        { "quietHover", t.quietHover.name() },
        { "quietPressed", t.quietPressed.name() },
        { "text", t.text.name() },
        { "textBrand", t.textBrand.name() },
        { "textSecondary", t.textSecondary.name() },
        { "textDisabled", t.textDisabled.name() },
        { "borderSubtle", t.borderSubtle.name() },
        { "border", t.borderDefault.name() },
        { "field", t.borderField.name() },
        { "focus", t.borderFocus.name() },
        { "menuRadius", QString::number(MENU_RADIUS) },
    };

    QString sheet = QString::fromUtf8(STYLE_SHEET);
    for (const auto& [name, value] : values)
        sheet.replace(QStringLiteral("@%1@").arg(QLatin1String(name)), value);

    return sheet;
}

QPalette makePalette(const Tokens& t)
{
    QPalette p(t.quiet, t.bgWindow);

    p.setColor(QPalette::Window, t.bgWindow);
    p.setColor(QPalette::WindowText, t.text);
    p.setColor(QPalette::Base, t.bgWindow);
    p.setColor(QPalette::AlternateBase, t.bgSurface);
    p.setColor(QPalette::Text, t.text);
    p.setColor(QPalette::PlaceholderText, t.textSecondary);
    p.setColor(QPalette::Button, t.quiet);
    p.setColor(QPalette::ButtonText, t.text);
    p.setColor(QPalette::BrightText, t.textDanger);
    p.setColor(QPalette::Highlight, t.fill);
    p.setColor(QPalette::HighlightedText, t.onFill);
    p.setColor(QPalette::Accent, t.fill);
    p.setColor(QPalette::Link, t.textBrand);
    p.setColor(QPalette::LinkVisited, t.textBrand);
    p.setColor(QPalette::ToolTipBase, t.bgRaised);
    p.setColor(QPalette::ToolTipText, t.text);

    for (const auto role : { QPalette::WindowText, QPalette::Text, QPalette::ButtonText })
        p.setColor(QPalette::Disabled, role, t.textDisabled);

    return p;
}

}

NativeStyle::NativeStyle()
    : QProxyStyle(QStringLiteral("Fusion"))
{
}

bool NativeStyle::install(const QString& styleName)
{
    WidgetState& s = state();

    if (!s.initialized)
    {
        // the interface tells the right colors as soon as it is loaded
        s.initialized = true;
        s.isDark = qGuiApp->styleHints()->colorScheme() == Qt::ColorScheme::Dark;
        s.tokens = s.isDark ? darkTokens() : lightTokens();
    }

    const bool isDefault = styleName.isEmpty()
        || !styleName.compare(qApp->property("initialStyle").toString(), Qt::CaseInsensitive);

    if (isDefault)
    {
        if (!s.style)
        {
            s.style = new NativeStyle;
            QApplication::setStyle(s.style);
        }

        apply();
        return true;
    }

    QStyle* const style = QStyleFactory::create(styleName);
    if (!style)
        return false;

    qApp->setStyleSheet({});
    QApplication::setPalette(QPalette());
    QApplication::setStyle(style); // this deletes the previous one

    return true;
}

const Tokens& NativeStyle::tokens()
{
    return state().tokens;
}

void NativeStyle::setTokens(const Tokens& tokens, bool isDark)
{
    WidgetState& s = state();
    s.tokens = tokens;
    s.isDark = isDark;
    s.initialized = true;

    if (s.style)
        apply();
}

void NativeStyle::apply()
{
    const WidgetState& s = state();

    QApplication::setPalette(makePalette(s.tokens));

    const QString sheet = makeStyleSheet(s.tokens, s.isDark);
    if (qApp->styleSheet() != sheet)
        qApp->setStyleSheet(sheet);
}

int NativeStyle::pixelMetric(PixelMetric metric, const QStyleOption* option, const QWidget* widget) const
{
    switch (metric)
    {
    case PM_MessageBoxIconSize:
        return 24;
    case PM_LayoutLeftMargin:
    case PM_LayoutTopMargin:
    case PM_LayoutRightMargin:
    case PM_LayoutBottomMargin:
        if (widget && widget->isWindow())
            return 24;
        // the page of a tab
        if (widget && qobject_cast<QStackedWidget*>(widget->parentWidget()))
            return metric == PM_LayoutTopMargin ? 16 : 0;
        return 12;
    case PM_LayoutHorizontalSpacing:
        return 8;
    case PM_LayoutVerticalSpacing:
        return 10;
    case PM_SmallIconSize:
        return 16;
    case PM_ScrollBarExtent:
        return 12;
    case PM_FocusFrameHMargin:
        return 4;
    default:
        return QProxyStyle::pixelMetric(metric, option, widget);
    }
}

int NativeStyle::styleHint(StyleHint hint, const QStyleOption* option, const QWidget* widget,
                           QStyleHintReturn* returnData) const
{
    switch (hint)
    {
    case SH_DialogButtonBox_ButtonsHaveIcons:
        return 0;
    case SH_DialogButtonLayout:
        // the main button is the last one
        return QDialogButtonBox::GnomeLayout;
    case SH_ComboBox_Popup:
        return 0;
    case SH_Menu_SubMenuPopupDelay:
        return 150;
    case SH_EtchDisabledText:
    case SH_DitherDisabledText:
        return 0;
    case SH_FormLayoutLabelAlignment:
        return Qt::AlignLeft | Qt::AlignVCenter;
    default:
        return QProxyStyle::styleHint(hint, option, widget, returnData);
    }
}

void NativeStyle::drawPrimitive(PrimitiveElement element, const QStyleOption* option, QPainter* painter,
                                const QWidget* widget) const
{
    // the style sheet gives them a border when they have the focus
    if (element == PE_FrameFocusRect
        && (qobject_cast<const QAbstractButton*>(widget) || qobject_cast<const QGroupBox*>(widget)
            || qobject_cast<const QTabBar*>(widget)))
        return;
    QProxyStyle::drawPrimitive(element, option, painter, widget);
}

QIcon NativeStyle::standardIcon(StandardPixmap standardIcon, const QStyleOption* option,
                                const QWidget* widget) const
{
    switch (standardIcon)
    {
    case SP_MessageBoxInformation:
        return ColorizedSvgIcon(QStringLiteral(":/menu/info.svg"), tokens().textSecondary);
    case SP_MessageBoxQuestion:
        return ColorizedSvgIcon(QStringLiteral(":/menu/help.svg"), tokens().textSecondary);
    case SP_MessageBoxWarning:
        return ColorizedSvgIcon(QStringLiteral(":/menu/warning.svg"), tokens().textWarning);
    case SP_MessageBoxCritical:
        return ColorizedSvgIcon(QStringLiteral(":/menu/error.svg"), tokens().textDanger);
    default:
        return QProxyStyle::standardIcon(standardIcon, option, widget);
    }
}

void NativeStyle::polish(QWidget* widget)
{
    QProxyStyle::polish(widget);

    if (const auto menu = qobject_cast<QMenu*>(widget))
    {
        // the corners are round
        if (!menu->testAttribute(Qt::WA_WState_Created))
        {
            menu->setWindowFlag(Qt::FramelessWindowHint);
            menu->setWindowFlag(Qt::NoDropShadowWindowHint);
            if (hasCompositor())
                menu->setAttribute(Qt::WA_TranslucentBackground);
        }
        menu->removeEventFilter(this);
        if (!menu->testAttribute(Qt::WA_TranslucentBackground))
            menu->installEventFilter(this);
    }
    else if (const auto label = qobject_cast<QLabel*>(widget))
    {
        // follow the direction of the window, not the one of the text
        const Qt::Alignment alignment = label->alignment();
        if (label->isRightToLeft() && !(alignment & Qt::AlignAbsolute))
        {
            if (alignment & Qt::AlignLeft)
                label->setAlignment((alignment & ~Qt::AlignLeft) | Qt::AlignRight | Qt::AlignAbsolute);
            else if (alignment & Qt::AlignRight)
                label->setAlignment((alignment & ~Qt::AlignRight) | Qt::AlignLeft | Qt::AlignAbsolute);
        }
    }
    else if (const auto button = qobject_cast<QPushButton*>(widget))
    {
        // there is one main button in a window
        const auto box = qobject_cast<QDialogButtonBox*>(button->parentWidget());
        if (box && !button->property("main").isValid())
        {
            const auto role = box->buttonRole(button);
            button->setProperty("main", role == QDialogButtonBox::AcceptRole
                                        || role == QDialogButtonBox::YesRole
                                        || role == QDialogButtonBox::ApplyRole);
        }
    }
    else if (const auto tabBar = qobject_cast<QTabBar*>(widget))
    {
        tabBar->setFocusPolicy(Qt::TabFocus);
        // its background is painted only on demand
        tabBar->setAttribute(Qt::WA_StyledBackground);
        tabBar->setDrawBase(false);
        tabBar->setExpanding(false);
    }
    else if (const auto view = qobject_cast<QTreeView*>(widget))
    {
        view->header()->setHighlightSections(false);
    }
}

bool NativeStyle::eventFilter(QObject* watched, QEvent* event)
{
    if (event->type() == QEvent::Resize || event->type() == QEvent::Show)
    {
        if (const auto menu = qobject_cast<QMenu*>(watched))
        {
            // Without a compositor, a window can't be translucent
            QPainterPath path;
            path.addRoundedRect(QRectF(menu->rect()), MENU_RADIUS, MENU_RADIUS);
            menu->setMask(QRegion(path.toFillPolygon().toPolygon()));
        }
    }

    return QProxyStyle::eventFilter(watched, event);
}
