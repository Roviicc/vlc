/*****************************************************************************
 * Copyright (C) 2020 VLC authors and VideoLAN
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
#include "systempalette.hpp"
#include <QGuiApplication>
#include <QPalette>
#include <QStyleHints>
#if QT_VERSION >= QT_VERSION_CHECK(6, 10, 0)
# include <QAccessibilityHints>
#endif
#include <QSettings>
#include <QFile>
#include <maininterface/mainctx.hpp>
#include <vlc_modules.h>
#include <vlc_picture.h>

#include <cmath>

namespace {

QColor setColorAlpha(const QColor& c1, float alpha)
{
    QColor c(c1);
    c.setAlphaF(alpha);
    return c;
}

#ifndef _WIN32
/**
 * function taken from QtBase gui/platform/unix/qgenericunixservices.cpp
 */
static inline QByteArray detectLinuxDesktopEnvironment()
{
    const QByteArray xdgCurrentDesktop = qgetenv("XDG_CURRENT_DESKTOP");
    if (!xdgCurrentDesktop.isEmpty())
        return xdgCurrentDesktop.toUpper(); // KDE, GNOME, UNITY, LXDE, MATE, XFCE...

    // Classic fallbacks
    if (!qEnvironmentVariableIsEmpty("KDE_FULL_SESSION"))
        return QByteArrayLiteral("KDE");
    if (!qEnvironmentVariableIsEmpty("GNOME_DESKTOP_SESSION_ID"))
        return QByteArrayLiteral("GNOME");

    // Fallback to checking $DESKTOP_SESSION (unreliable)
    QByteArray desktopSession = qgetenv("DESKTOP_SESSION");

    // This can be a path in /usr/share/xsessions
    int slash = desktopSession.lastIndexOf('/');
    if (slash != -1) {
        QSettings desktopFile(QFile::decodeName(desktopSession + ".desktop"), QSettings::IniFormat);
        desktopFile.beginGroup(QStringLiteral("Desktop Entry"));
        QByteArray desktopName = desktopFile.value(QStringLiteral("DesktopNames")).toByteArray();
        if (!desktopName.isEmpty())
            return desktopName;

        // try decoding just the basename
        desktopSession = desktopSession.mid(slash + 1);
    }

    if (desktopSession == "gnome")
        return QByteArrayLiteral("GNOME");
    else if (desktopSession == "xfce")
        return QByteArrayLiteral("XFCE");
    else if (desktopSession == "kde")
        return QByteArrayLiteral("KDE");

    return QByteArrayLiteral("UNKNOWN");
}

bool isGTKBasedEnvironment()
{
    QList<QByteArray> gtkBasedEnvironments{
        "GNOME",
        "X-CINNAMON",
        "UNITY",
        "MATE",
        "XFCE",
        "LXDE"
    };
    const QList<QByteArray> desktopNames = detectLinuxDesktopEnvironment().split(':');
    for (const QByteArray& desktopName: desktopNames)
    {
        if (gtkBasedEnvironments.contains(desktopName))
            return true;
    }
    return false;
}
#endif


static bool systemColorsRequested()
{
#ifdef _WIN32
    // the provider only gives colors for the high contrast themes
    return true;
#elif QT_VERSION >= QT_VERSION_CHECK(6, 10, 0)
    const auto accessibility = QGuiApplication::styleHints()->accessibility();
    return accessibility && accessibility->contrastPreference() == Qt::ContrastPreference::HighContrast;
#else
    return false;
#endif
}

static void PaletteChangedCallback(vlc_qt_theme_provider_t*, void* data)
{
    auto priv = static_cast<ExternalPaletteImpl*>(data);
    emit priv->paletteChanged();
}

static void MetricsChangedCallback(vlc_qt_theme_provider_t*, vlc_qt_theme_image_type type, void* data)
{
    auto priv = static_cast<ExternalPaletteImpl*>(data);
    assert(priv);
    priv->updateMetrics(type);
}


static void ReleaseVLCPictureCb(void* data)
{
    auto pic = static_cast<picture_t*>(data);
    if (pic)
        picture_Release(pic);
}


static void setColorRBGAInt(
    vlc_qt_theme_provider_t* obj,
    vlc_qt_theme_color_set set, vlc_qt_theme_color_section section,
    vlc_qt_theme_color_name name, vlc_qt_theme_color_state state,
    int r, int g, int b, int a)
{
    auto palette = static_cast<SystemPalette*>(obj->setColorData);
    QColor color(r,g,b,a);
    palette->setColor(
        static_cast<Theme::ColorSet>(set), static_cast<Theme::ColorSection>(section),
        static_cast<Theme::ColorName>(name), static_cast<Theme::ColorState>(state),
        color);
}

static void setColorRBGAFloat(
    vlc_qt_theme_provider_t* obj,
    vlc_qt_theme_color_set set, vlc_qt_theme_color_section section,
    vlc_qt_theme_color_name name, vlc_qt_theme_color_state state,
    double r, double g, double b, double a)
{
    auto palette = static_cast<SystemPalette*>(obj->setColorData);
    QColor color;
    color.setRgbF(r,g,b,a);
    palette->setColor(
        static_cast<Theme::ColorSet>(set), static_cast<Theme::ColorSection>(section),
        static_cast<Theme::ColorName>(name), static_cast<Theme::ColorState>(state),
        color);
}

}

//ExternalPaletteImpl

ExternalPaletteImpl::ExternalPaletteImpl(MainCtx* ctx, SystemPalette& palette, QObject* parent)
    : QObject(parent)
    , m_palette(palette)
    , m_ctx(ctx)
{
}

ExternalPaletteImpl::~ExternalPaletteImpl()
{
    if (m_provider)
    {
        if (m_provider->close)
            m_provider->close(m_provider);
        if (m_module)
            module_unneed(m_provider, m_module);
        vlc_object_delete(m_provider);
    }
}

bool ExternalPaletteImpl::init()
{
    QString preferedProvider;
#ifndef _WIN32
    if (isGTKBasedEnvironment())
        preferedProvider = "qt-themeprovider-gtk";
#endif

    m_provider = vlc_object_create<vlc_qt_theme_provider_t>(m_ctx->getIntf());
    if (!m_provider)
        return false;


    m_provider->paletteUpdated = PaletteChangedCallback;
    m_provider->paletteUpdatedData = this;

    m_provider->metricsUpdated = MetricsChangedCallback;
    m_provider->metricsUpdatedData = this;

    m_provider->setColorF = setColorRBGAFloat;
    m_provider->setColorInt = setColorRBGAInt;
    m_provider->setColorData = &m_palette;

    m_module = module_need(m_provider, "qt theme provider",
                           preferedProvider.isNull() ? nullptr : qtu(preferedProvider),
                           true);
    if (!m_module)
        return false;
    return true;
}

bool ExternalPaletteImpl::isThemeDark() const
{
    if (!m_provider->isThemeDark)
        return false;
    return m_provider->isThemeDark(m_provider);
}

bool ExternalPaletteImpl::hasCSDImages() const
{
    if (!m_provider->supportThemeImage)
        return false;
    return m_provider->supportThemeImage(m_provider, VLC_QT_THEME_IMAGE_TYPE_CSD_BUTTON);
}


QImage ExternalPaletteImpl::getCSDImage(vlc_qt_theme_csd_button_type type, vlc_qt_theme_csd_button_state state, bool maximized, bool active, int bannerHeight)
{
    if (!m_provider->getThemeImage)
        return {};
    vlc_qt_theme_image_setting imageSettings;
    imageSettings.windowScaleFactor = m_ctx->intfMainWindow()->devicePixelRatio();
    imageSettings.userScaleFacor = m_ctx->getIntfUserScaleFactor();
    imageSettings.u.csdButton.buttonType = type;
    imageSettings.u.csdButton.state = state;
    imageSettings.u.csdButton.maximized = maximized;
    imageSettings.u.csdButton.active = active;
    imageSettings.u.csdButton.bannerHeight = bannerHeight;
    picture_t* pic = m_provider->getThemeImage(m_provider, VLC_QT_THEME_IMAGE_TYPE_CSD_BUTTON, &imageSettings);
    if (!pic)
        return {};

    QImage::Format format = QImage::Format_Invalid;
    switch (pic->format.i_chroma)
    {
    case VLC_CODEC_ARGB:
        format = QImage::Format_ARGB32_Premultiplied;
        break;
    case VLC_CODEC_RGBA:
        format = QImage::Format_RGBA8888_Premultiplied;
        break;
    case VLC_CODEC_RGB24:
        format = QImage::Format_RGB888;
        break;
    default:
        msg_Err(m_ctx->getIntf(), "unexpected image format from theme provider");
        break;
    }

    return QImage(pic->p[0].p_pixels,
            pic->format.i_visible_width, pic->format.i_visible_height, pic->p[0].i_pitch,
            format,
            ReleaseVLCPictureCb, pic
            );
}

CSDMetrics* ExternalPaletteImpl::getCSDMetrics() const
{
    return m_csdMetrics.get();
}

int ExternalPaletteImpl::update()
{
    if (m_provider->updatePalette)
        return m_provider->updatePalette(m_provider);
    return VLC_EGENERIC;
}

void ExternalPaletteImpl::updateMetrics(vlc_qt_theme_image_type type)
{
    if (m_provider->getThemeMetrics)
    {
        if (type == VLC_QT_THEME_IMAGE_TYPE_CSD_BUTTON)
        {
            m_csdMetrics.reset();
            [&](){
                if (!m_provider->getThemeMetrics)
                    return;
                vlc_qt_theme_metrics metrics;
                memset(&metrics, 0, sizeof(metrics));
                bool ret = m_provider->getThemeMetrics(m_provider, VLC_QT_THEME_IMAGE_TYPE_CSD_BUTTON, &metrics);
                if (!ret)
                    return;
                m_csdMetrics = std::make_unique<CSDMetrics>();
                m_csdMetrics->interNavButtonSpacing = metrics.u.csd.interNavButtonSpacing;

                m_csdMetrics->csdFrameMarginLeft = metrics.u.csd.csdFrameMarginLeft;
                m_csdMetrics->csdFrameMarginRight = metrics.u.csd.csdFrameMarginRight;
                m_csdMetrics->csdFrameMarginTop = metrics.u.csd.csdFrameMarginTop;
                m_csdMetrics->csdFrameMarginBottom = metrics.u.csd.csdFrameMarginBottom;
            }();
            emit CSDMetricsChanged();
        }
    }
}

SystemPalette::SystemPalette(QObject* parent)
    : QObject(parent)
{

}

void SystemPalette::componentComplete()
{
    {
        assert(m_ctx);
        char* accentColor = var_InheritString(m_ctx->getIntf(), "qt-accent-color");
        assert(accentColor);

        if (!strcmp(accentColor, "default"))
        {
            // Use default
        }
        else if (!strcmp(accentColor, "system"))
        {
            assert(qApp);
            const auto palette = qApp->palette();

            m_accent = palette.color(QPalette::Normal, QPalette::Accent);
        }
        else
        {
            m_accent = QColor(accentColor);
        }

        free(accentColor);
    }

    updatePalette();
}

ColorSchemeModel::ColorScheme SystemPalette::source() const
{
    return m_source;
}

QImage SystemPalette::getCSDImage(vlc_qt_theme_csd_button_type type, vlc_qt_theme_csd_button_state state, bool maximized, bool active, int bannerHeight)
{
    if (!hasCSDImage())
        return QImage();
    assert(m_palettePriv);
    return m_palettePriv->getCSDImage(type, state, maximized, active, bannerHeight);

}

CSDMetrics* SystemPalette::getCSDMetrics() const
{
    if (!m_palettePriv)
        return nullptr;
    return m_palettePriv->getCSDMetrics();
}

bool SystemPalette::hasCSDImage() const
{
    if (!m_palettePriv)
        return false;
    return m_palettePriv->hasCSDImages();
}

void SystemPalette::setSource(ColorSchemeModel::ColorScheme source)
{
    if (m_source == source)
        return;
    m_source = source;

    updatePalette();
    emit sourceChanged();
}

void SystemPalette::setCtx(MainCtx* ctx)
{
    if (ctx == m_ctx)
        return;
    m_ctx = ctx;
    emit ctxChanged();
    updatePalette();
}

void SystemPalette::updatePalette()
{
    m_palettePriv.reset();
    switch(m_source)
    {
    case ColorSchemeModel::System:
        makeSystemPalette();
        break;
    case ColorSchemeModel::Day:
        makeLightPalette();
        break;
    case ColorSchemeModel::Night:
        makeDarkPalette();
        break;
    default:
        break;
    }

    if (m_palettePriv)
    {
        connect(
            m_palettePriv.get(), &ExternalPaletteImpl::paletteChanged,
            this, &SystemPalette::updatePalette);
        connect(
            m_palettePriv.get(), &ExternalPaletteImpl::CSDMetricsChanged,
            this, &SystemPalette::CSDMetricsChanged);
    }
    emit paletteChanged();

    bool hasCSDImage = m_palettePriv && m_palettePriv->hasCSDImages();
    if (m_hasCSDImage != hasCSDImage)
    {
        m_hasCSDImage = hasCSDImage;
        emit hasCSDImageChanged();
    }
}

static quint64 makeKey(Theme::ColorSet colorSet, Theme::ColorSection section,
                       Theme::ColorName name, Theme::ColorState state)
{
    static_assert(VQTC_STATE_COUNT < (1<<4), "");
    static_assert(VQTC_SECTION_COUNT < (1<<4), "");
    static_assert(VQTC_NAME_COUNT < (1<<8), "");
    static_assert(VQTC_SET_COUNT < (1<<16), "");
    return  (colorSet << 16)
        + (name << 8)
        + (section << 4)
        + state;
}

void SystemPalette::setColor(Theme::ColorSet colorSet,  Theme::ColorSection section,
                             Theme::ColorName name, Theme::ColorState state, QColor color)
{

    quint64 key = makeKey(colorSet, section, name, state);
    m_colorMap[key] = color;
}


QColor SystemPalette::getColor(Theme::ColorSet colorSet, Theme::ColorSection section,
                               Theme::ColorName name, Theme::ColorState state) const
{
    typedef Theme C;

    quint64 key = makeKey(colorSet, section, name, state);
    auto it = m_colorMap.find(key);
    if (it != m_colorMap.cend())
        return *it;
    //we don't have the role explicitly set, fallback to the normal state
    key = makeKey(colorSet, section, name, C::Normal);
    it = m_colorMap.find(key);
    if (it != m_colorMap.cend())
        return *it;
    //we don't have the role explicitly set, fallback to the colorSet View
    //TODO do we want finer hierarchy?
    if (colorSet != C::View)
    {
        return getColor(C::View, section, name, state);
    }
    else
    {
        //nothing matches, that's probably an issue, return an ugly color
        return Qt::magenta;
    }
}


namespace {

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

Tokens lightTokens()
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

Tokens darkTokens()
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
qreal luminance(const QColor& c)
{
    const auto linear = [](qreal v) {
        return v <= 0.03928 ? v / 12.92 : std::pow((v + 0.055) / 1.055, 2.4);
    };
    return 0.2126 * linear(c.redF()) + 0.7152 * linear(c.greenF()) + 0.0722 * linear(c.blueF());
}

// The accent color can be changed by the user, keep what is written on it readable
void applyAccent(Tokens& t, const QColor& accent, bool isDark)
{
    t.fill = accent;
    t.fillHover = isDark ? accent.lighter(115) : accent.darker(115);
    t.fillPressed = isDark ? accent.lighter(130) : accent.darker(130);
    t.onFill = luminance(accent) > 0.179 ? QColor("#0a0a0a") : QColor("#ffffff");
    t.textBrand = accent;
    t.progress = accent;
}

}

void SystemPalette::makeLightPalette()
{
    m_isDark = false;
    makePalette();
}

void SystemPalette::makeDarkPalette()
{
    m_isDark = true;
    makePalette();
}

void SystemPalette::makePalette()
{
    typedef Theme C;

    Tokens t = m_isDark ? darkTokens() : lightTokens();
    if (m_accent.isValid())
        applyAccent(t, m_accent, m_isDark);

    m_colorMap.clear();

    // sets the color of all the interactive states at once
    const auto setStates = [this](C::ColorSet CS, C::ColorSection section, C::ColorName name,
                                  const QColor& normal, const QColor& hovered,
                                  const QColor& pressed, const QColor& disabled)
    {
        setColor(CS, section, name, C::Normal, normal);
        setColor(CS, section, name, C::Focused, hovered);
        setColor(CS, section, name, C::Hovered, hovered);
        setColor(CS, section, name, C::Pressed, pressed);
        setColor(CS, section, name, C::Disabled, disabled);
    };

    const auto setNoBorder = [this](C::ColorSet CS)
    {
        for (const auto state : { C::Normal, C::Focused, C::Hovered, C::Disabled })
            setColor(CS, C::Decoration, C::Border, state, Qt::transparent);
    };

    const auto setFieldBorder = [this, &t](C::ColorSet CS)
    {
        setColor(CS, C::Decoration, C::Border, C::Normal, t.borderField);
        setColor(CS, C::Decoration, C::Border, C::Focused, t.borderFocus);
        setColor(CS, C::Decoration, C::Border, C::Hovered, t.text);
        setColor(CS, C::Decoration, C::Border, C::Disabled, t.borderSubtle);
    };

    //base set, the other sets fall back on this one
    {
        C::ColorSet CS = C::View;
        setColor(CS, C::Bg, C::Primary, C::Normal, t.bgWindow);
        setColor(CS, C::Bg, C::Secondary, C::Normal, t.bgSurface);
        setColor(CS, C::Bg, C::Highlight, C::Normal, t.bgSelected);

        setColor(CS, C::Fg, C::Primary, C::Normal, t.text);
        setColor(CS, C::Fg, C::Primary, C::Disabled, t.textDisabled);
        setColor(CS, C::Fg, C::Secondary, C::Normal, t.textSecondary);
        setColor(CS, C::Fg, C::Secondary, C::Disabled, t.textDisabled);
        setColor(CS, C::Fg, C::Highlight, C::Normal, t.text);
        setColor(CS, C::Fg, C::Link, C::Normal, t.textBrand);

        setColor(CS, C::Bg, C::Negative, C::Normal, t.bgDanger);
        setColor(CS, C::Fg, C::Negative, C::Normal, t.textDanger);
        setColor(CS, C::Bg, C::Neutral, C::Normal, t.bgWarning);
        setColor(CS, C::Fg, C::Neutral, C::Normal, t.textWarning);
        setColor(CS, C::Bg, C::Positive, C::Normal, t.bgSuccess);
        setColor(CS, C::Fg, C::Positive, C::Normal, t.textSuccess);

        setColor(CS, C::Decoration, C::VisualFocus, C::Normal, setColorAlpha(t.borderFocus, 0.0));
        setColor(CS, C::Decoration, C::VisualFocus, C::Focused, t.borderFocus);

        setColor(CS, C::Decoration, C::Border, C::Normal, t.borderDefault);
        setColor(CS, C::Decoration, C::Border, C::Focused, t.borderField);
        setColor(CS, C::Decoration, C::Border, C::Hovered, t.borderField);
        setColor(CS, C::Decoration, C::Border, C::Disabled, t.borderSubtle);

        setColor(CS, C::Decoration, C::Separator, C::Normal, t.borderSubtle);
        setColor(CS, C::Decoration, C::Indicator, C::Normal, t.borderField);
        setColor(CS, C::Decoration, C::Shadow, C::Normal, setColorAlpha(Qt::black, m_isDark ? 0.4 : 0.14));

        setColor(CS, C::Decoration, C::Accent, C::Normal, t.textBrand);
    }

    //side bar, panels, player bar
    {
        C::ColorSet CS = C::Window;
        setColor(CS, C::Bg, C::Primary, C::Normal, t.bgSurface);
        setColor(CS, C::Bg, C::Secondary, C::Normal, t.bgRaised);
        setColor(CS, C::Decoration, C::Border, C::Normal, t.borderSubtle);
    }

    //badges, always drawn over a picture
    {
        C::ColorSet CS = C::Badge;
        setColor(CS, C::Bg, C::Primary, C::Normal, setColorAlpha(Qt::black, 0.7));
        setColor(CS, C::Bg, C::Secondary, C::Normal, setColorAlpha(Qt::white, 0.5));
        setColor(CS, C::Fg, C::Primary, C::Normal, Qt::white);
        setColor(CS, C::Decoration, C::Accent, C::Normal, m_accent.isValid() ? m_accent : QColor("#fe8a15"));
    }

    //tab button, side bar pages
    {
        C::ColorSet CS = C::TabButton;
        setStates(CS, C::Bg, C::Primary, setColorAlpha(t.quiet, 0.0), t.bgSelected, t.quietHover,
                  setColorAlpha(t.quiet, 0.0));
        setColor(CS, C::Bg, C::Secondary, C::Normal, t.bgSelected);
        setStates(CS, C::Fg, C::Primary, t.text, t.text, t.text, t.textDisabled);
        setColor(CS, C::Fg, C::Secondary, C::Normal, t.textBrand);
    }

    //tool button
    {
        C::ColorSet CS = C::ToolButton;
        setStates(CS, C::Bg, C::Primary, setColorAlpha(t.quiet, 0.0), t.quiet, t.quietHover,
                  setColorAlpha(t.quiet, 0.0));
        setColor(CS, C::Bg, C::Secondary, C::Normal, t.bgSurface);

        setStates(CS, C::Fg, C::Primary, t.text, t.text, t.text, t.textDisabled);
        setColor(CS, C::Fg, C::Secondary, C::Normal, t.text);
        setNoBorder(CS);
    }

    //menubar
    {
        C::ColorSet CS = C::MenuBar;
        setStates(CS, C::Bg, C::Primary, setColorAlpha(t.quiet, 0.0), t.quiet, t.quietHover,
                  setColorAlpha(t.quiet, 0.0));
        setStates(CS, C::Fg, C::Primary, t.text, t.text, t.text, t.textDisabled);
    }

    //Item
    {
        C::ColorSet CS = C::Item;
        setColor(CS, C::Bg, C::Primary, C::Normal, setColorAlpha(t.bgHover, 0.0));
        setColor(CS, C::Bg, C::Primary, C::Focused, t.bgHover);
        setColor(CS, C::Bg, C::Primary, C::Hovered, t.bgHover);

        setColor(CS, C::Bg, C::Highlight, C::Normal, t.bgSelected);
        setColor(CS, C::Bg, C::Highlight, C::Focused, t.quietHover);
        setColor(CS, C::Bg, C::Highlight, C::Hovered, t.quietHover);
        setColor(CS, C::Fg, C::Highlight, C::Normal, t.text);

        setColor(CS, C::Fg, C::Primary, C::Normal, t.text);
        setColor(CS, C::Fg, C::Secondary, C::Normal, t.textSecondary);

        setColor(CS, C::Decoration, C::Indicator, C::Normal, t.borderField);
    }

    //Accent Buttons, the main action
    {
        C::ColorSet CS = C::ButtonAccent;
        setStates(CS, C::Bg, C::Primary, t.fill, t.fillHover, t.fillPressed, t.quiet);
        setStates(CS, C::Fg, C::Primary, t.onFill, t.onFill, t.onFill, t.textDisabled);
        setNoBorder(CS);
    }

    //Standard Buttons
    {
        C::ColorSet CS = C::ButtonStandard;
        setStates(CS, C::Bg, C::Primary, t.quiet, t.quietHover, t.quietPressed, t.quiet);
        setStates(CS, C::Fg, C::Primary, t.text, t.text, t.text, t.textDisabled);
        setNoBorder(CS);
    }

    //tooltip
    {
        C::ColorSet CS = C::Tooltip;
        setColor(CS, C::Bg, C::Primary, C::Normal, t.bgRaised);
        setColor(CS, C::Fg, C::Primary, C::Normal, t.text);
        setColor(CS, C::Decoration, C::Border, C::Normal, t.borderDefault);
    }

    //slider
    {
        C::ColorSet CS = C::Slider;
        setColor(CS, C::Bg, C::Primary, C::Normal, t.borderDefault);
        setColor(CS, C::Bg, C::Secondary, C::Normal, setColorAlpha(t.borderDefault, 0.4));
        setColor(CS, C::Fg, C::Primary, C::Normal, t.progress);
        setColor(CS, C::Fg, C::Positive, C::Normal, t.textSuccess);
        setColor(CS, C::Fg, C::Neutral, C::Normal, t.textWarning);
        setColor(CS, C::Fg, C::Negative, C::Normal, t.textDanger);
    }

    //Combo box
    {
        C::ColorSet CS = C::ComboBox;
        setColor(CS, C::Fg, C::Primary, C::Normal, t.text);
        setColor(CS, C::Fg, C::Primary, C::Disabled, t.textDisabled);
        setColor(CS, C::Bg, C::Primary, C::Normal, t.bgRaised);
        setColor(CS, C::Bg, C::Secondary, C::Normal, t.bgSelected);
        setFieldBorder(CS);
    }

    //TextField, SpinBox
    for (const auto CS : { C::TextField, C::SpinBox })
    {
        setFieldBorder(CS);
        setColor(CS, C::Bg, C::Highlight, C::Normal, t.borderFocus);
        setColor(CS, C::Fg, C::Highlight, C::Normal, m_isDark ? Qt::black : Qt::white);
    }

    //Switch
    {
        C::ColorSet CS = C::Switch;
        setColor(CS, C::Bg, C::Primary, C::Normal, setColorAlpha(t.quiet, 0.0));
        setColor(CS, C::Fg, C::Primary, C::Normal, t.borderField);
        setColor(CS, C::Decoration, C::Border, C::Normal, t.borderField);

        setColor(CS, C::Bg, C::Secondary, C::Normal, t.fill);
        setColor(CS, C::Fg, C::Secondary, C::Normal, t.onFill);
    }
}

void SystemPalette::makeSystemPalette()
{
    if (!m_ctx)
    {
        //can't initialise system palette, fallback to default
        makeLightPalette();
        return;
    }

    auto palette = std::make_unique<ExternalPaletteImpl>(m_ctx, *this);
    if (!palette->init())
    {
        //can't initialise system palette, fallback to default
        makeLightPalette();
        return;
    }

    // The colors of the interface are ours, the system only tells if they should
    // be light or dark. If the user asked the system for more contrast, use the
    // system colors as they are.
    m_colorMap.clear();
    int ret = systemColorsRequested() ? palette->update() : VLC_EGENERIC;
    if (ret != VLC_SUCCESS)
    {
        if (palette->isThemeDark())
            makeDarkPalette();
        else
            makeLightPalette();
    }
    else
    {
        m_isDark = palette->isThemeDark();
    }

    m_palettePriv = std::move(palette);
}
