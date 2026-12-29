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
#ifndef VLC_QT_NATIVESTYLE_HPP
#define VLC_QT_NATIVESTYLE_HPP

#include <QProxyStyle>

namespace DesignTokens {
struct Tokens;
}

/**
 * Gives the windows and the menus made with widgets the same look as the main
 * interface, which is made with QML.
 *
 * The metrics and the behaviors are set by this style. The colors and the
 * shapes are set by a style sheet which is generated from the design tokens.
 */
class NativeStyle : public QProxyStyle
{
    Q_OBJECT

public:
    /**
     * use this style, or the one of the system when the user prefers another one
     * @param styleName a name for QStyleFactory, or nothing to use this style
     * @return false if there is no such style
     */
    static bool install(const QString& styleName = {});

    /// the colors which are used now
    static const DesignTokens::Tokens& tokens();

    /// must be called when the color scheme or the accent color changes
    static void setTokens(const DesignTokens::Tokens& tokens, bool isDark);

public:
    int pixelMetric(PixelMetric metric, const QStyleOption* option, const QWidget* widget) const override;
    int styleHint(StyleHint hint, const QStyleOption* option, const QWidget* widget,
                  QStyleHintReturn* returnData) const override;

    void drawPrimitive(PrimitiveElement element, const QStyleOption* option, QPainter* painter,
                       const QWidget* widget = nullptr) const override;

    QIcon standardIcon(StandardPixmap standardIcon, const QStyleOption* option = nullptr,
                       const QWidget* widget = nullptr) const override;

    void polish(QWidget* widget) override;
    using QProxyStyle::polish;

protected:
    bool eventFilter(QObject* watched, QEvent* event) override;

private:
    NativeStyle();

    static void apply();
};

#endif // VLC_QT_NATIVESTYLE_HPP
