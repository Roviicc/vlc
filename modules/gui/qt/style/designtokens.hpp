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
#ifndef VLC_QT_DESIGNTOKENS_HPP
#define VLC_QT_DESIGNTOKENS_HPP

#include <cmath>

#include <QColor>

namespace DesignTokens {

// The semantic colors of the interface. Every color set below is expressed with
// these, so that a role has the same color wherever it is used.
struct Tokens
{
    // surfaces
    QColor bgWindow;    // page
    QColor bgSurface;   // side bar, panels
    QColor bgRaised;    // menus, dialogs, player bar
    QColor bgHover;
    QColor bgSelected;
    QColor bgWarning;
    QColor bgDanger;
    QColor bgSuccess;

    // buttons
    QColor fill;        // main action
    QColor fillHover;
    QColor fillPressed;
    QColor onFill;
    QColor quiet;       // every other action
    QColor quietHover;
    QColor quietPressed;

    // text and icons
    QColor text;
    QColor textSecondary;
    QColor textDisabled;
    QColor textBrand;
    QColor textWarning;
    QColor textDanger;
    QColor textSuccess;

    // lines
    QColor borderSubtle;
    QColor borderDefault;
    QColor borderField;
    QColor borderFocus;

    QColor progress;    // seek bar
};

inline Tokens lightTokens()
{
    Tokens t;
    t.bgWindow = "#ffffff";
    t.bgSurface = "#fafafa";
    t.bgRaised = "#ffffff";
    t.bgHover = "#f5f5f5";
    t.bgSelected = "#f0f0f0";
    t.bgWarning = "#fffbeb";
    t.bgDanger = "#fef2f2";
    t.bgSuccess = "#f0fdf4";

    t.fill = "#c34e04";
    t.fillHover = "#a5410f";
    t.fillPressed = "#8b3714";
    t.onFill = "#ffffff";
    t.quiet = "#f0f0f0";
    t.quietHover = "#e5e5e5";
    t.quietPressed = "#d4d4d4";

    t.text = "#1e1e1e";
    t.textSecondary = "#525252";
    t.textDisabled = "#a1a1a1";
    t.textBrand = "#a5410f";
    t.textWarning = "#973c00";
    t.textDanger = "#c10007";
    t.textSuccess = "#008236";

    t.borderSubtle = "#e5e5e5";
    t.borderDefault = "#d4d4d4";
    t.borderField = "#737373";
    t.borderFocus = "#155dfc";

    t.progress = t.fill;
    return t;
}

inline Tokens darkTokens()
{
    Tokens t;
    t.bgWindow = "#0a0a0a";
    t.bgSurface = "#171717";
    t.bgRaised = "#1e1e1e";
    t.bgHover = "#1e1e1e";
    t.bgSelected = "#262626";
    t.bgWarning = "#461901";
    t.bgDanger = "#460809";
    t.bgSuccess = "#032e15";

    t.fill = "#fe8a15";
    t.fillHover = "#ffb77e";
    t.fillPressed = "#ffd6b5";
    t.onFill = "#0a0a0a";
    t.quiet = "#262626";
    t.quietHover = "#404040";
    t.quietPressed = "#525252";

    t.text = "#f0f0f0";
    t.textSecondary = "#a1a1a1";
    t.textDisabled = "#525252";
    t.textBrand = "#ffb77e";
    t.textWarning = "#ffba00";
    t.textDanger = "#ff6467";
    t.textSuccess = "#05df72";

    t.borderSubtle = "#262626";
    t.borderDefault = "#404040";
    t.borderField = "#737373";
    t.borderFocus = "#51a2ff";

    t.progress = t.fill;
    return t;
}

// relative luminance, as defined by WCAG
inline qreal luminance(const QColor& c)
{
    const auto linear = [](qreal v) {
        return v <= 0.03928 ? v / 12.92 : std::pow((v + 0.055) / 1.055, 2.4);
    };
    return 0.2126 * linear(c.redF()) + 0.7152 * linear(c.greenF()) + 0.0722 * linear(c.blueF());
}

// The accent color can be changed by the user, keep what is written on it readable
inline void applyAccent(Tokens& t, const QColor& accent, bool isDark)
{
    t.fill = accent;
    t.fillHover = isDark ? accent.lighter(115) : accent.darker(115);
    t.fillPressed = isDark ? accent.lighter(130) : accent.darker(130);
    t.onFill = luminance(accent) > 0.179 ? QColor("#0a0a0a") : QColor("#ffffff");
    t.textBrand = accent;
    t.progress = accent;
}

}

#endif // VLC_QT_DESIGNTOKENS_HPP
