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

#include "colorizedsvgicon.hpp"

#include <QPluginLoader>
#include <QIconEnginePlugin>
#include <QIconEngine>
#include <QPointer>
#include <QWidget>
#include <QFileInfo>
#include <QThread>
#include <QApplication>

#include <QPainter>

#include "util/color_svg_image_provider.hpp"

namespace {

// Follows the colors of the application, even when they change later
class ThemedSvgIconEngine : public QIconEngine
{
public:
    ThemedSvgIconEngine(const QString& fileName, bool highlightWhenOn)
        : m_fileName(fileName), m_highlightWhenOn(highlightWhenOn) {}

    void paint(QPainter *painter, const QRect &rect, QIcon::Mode mode, QIcon::State state) override
    {
        const auto group = (mode == QIcon::Disabled) ? QPalette::Disabled : QPalette::Active;
        const bool isHighlighted = m_highlightWhenOn && state == QIcon::On && mode != QIcon::Disabled;
        const QColor color = qApp->palette().color(group, isHighlighted ? QPalette::Link : QPalette::Text);

        const int index = isHighlighted ? 2 : (mode == QIcon::Disabled);
        QIcon& icon = m_icons[index];
        QColor& currentColor = m_colors[index];
        if (icon.isNull() || currentColor != color)
        {
            icon = ColorizedSvgIcon(m_fileName, color);
            currentColor = color;
        }
        icon.paint(painter, rect);
    }

    QPixmap pixmap(const QSize &size, QIcon::Mode mode, QIcon::State state) override
    {
        QPixmap pixmap(size);
        pixmap.fill(Qt::transparent);
        QPainter painter(&pixmap);
        paint(&painter, QRect(QPoint(0, 0), size), mode, state);
        return pixmap;
    }

    QIconEngine *clone() const override
    {
        return new ThemedSvgIconEngine(m_fileName, m_highlightWhenOn);
    }

private:
    QString m_fileName;
    bool m_highlightWhenOn;
    QIcon m_icons[3];
    QColor m_colors[3];
};

}

ColorizedSvgIcon::ColorizedSvgIcon(const QString& filename, const QColor color1, const QColor color2, const QColor accentColor, const QList<QPair<QString, QString> > &otherReplacements)
{
    QIcon& qIconRef = *this;

    const auto engine = svgIconEngine();
    if (!engine)
    {
        qWarning() << "ColorizedSvgIcon: could not create svg icon engine, icon " << filename << " will not be colorized.";
        qIconRef = QIcon(filename);
        return;
    }

    qIconRef = QIcon(engine); // QIcon takes the ownership of the engine

    QList<QPair<QString, QString>> replacements;
    {
        if (color1.isValid())
            replacements.push_back({QStringLiteral(COLOR1_KEY), color1.name(QColor::HexRgb)});

        if (color2.isValid())
            replacements.push_back({QStringLiteral(COLOR2_KEY), color2.name(QColor::HexRgb)});

        if (accentColor.isValid())
            replacements.push_back({QStringLiteral(COLOR_ACCENT_KEY), accentColor.name(QColor::HexRgb)});

        replacements.append(otherReplacements.begin(), otherReplacements.end());
    }

    QByteArray data;
    {
        // Serialization (akin to `QSvgIconEngine::write()`):
        int isCompressed = 0;

        QHash<int, QString> svgFiles;
        QHash<int, QByteArray> svgBuffers;

        const QByteArray& buf = colorizeSvg(filename, replacements).first;

        const auto key = hashKey(Normal, Off); // QIcon(QString) uses these settings

        // Different colored svgs should have different file names assigned,
        // for now it is not relevant, so don't provide the file name to the
        // engine:
        // svgFiles.insert(key, filename);
        svgBuffers.insert(key, buf);

        QDataStream out(&data, QDataStream::OpenModeFlag::WriteOnly);

        out << svgFiles << isCompressed << svgBuffers;
        out << 0; // no additional added pixmaps
    }

    {
        // Feed the engine with the colorized svg content:
        QDataStream in(std::as_const(data)); // read-only
        if (!engine->read(in))
        {
            qWarning() << "ColorizedSvgIcon: svg icon engine can not read contents, icon " << filename << " will not be colorized.";
            addFile(filename);
            return;
        }
    }
}

ColorizedSvgIcon ColorizedSvgIcon::colorizedIconForWidget(const QString &fileName, const QWidget *widget, bool highlightWhenOn)
{
    assert(widget);
    Q_UNUSED(widget);

    ColorizedSvgIcon icon;
    static_cast<QIcon&>(icon) = QIcon(new ThemedSvgIconEngine(fileName, highlightWhenOn));
    return icon;
}

QIconEngine *ColorizedSvgIcon::svgIconEngine()
{
    static const auto plugin = []() {
        QPointer<QIconEnginePlugin> plugin;

        const auto retrieve = [&plugin]() {
#ifdef QT_STATIC
            const auto& staticPlugins = QPluginLoader::staticInstances();
            const auto it = std::find_if(staticPlugins.begin(), staticPlugins.end(), [](QObject *obj) -> bool {
                return obj->inherits("QSvgIconPlugin");
            });

            if (it != staticPlugins.end())
                plugin = qobject_cast<QIconEnginePlugin*>(*it);
#else
            QPluginLoader loader(QStringLiteral("iconengines/qsvgicon")); // Official Qt plugin
            // No need to check the metadata (or inherits `QSvgIconPlugin`), a plugin named "qsvgicon" should already support svg.
            plugin = qobject_cast<QIconEnginePlugin*>(loader.instance());
#endif
        };

        assert(qApp); // do not call before QApplication is constructed.
        if (QThread::currentThread() == qApp->thread())
            retrieve();
        else
            QMetaObject::invokeMethod(qApp, retrieve, Qt::BlockingQueuedConnection);

        return plugin;
    }();

    if (!plugin)
    {
        qWarning() << "ColorizedSvgIcon: svg icon plugin is not found.";
        return nullptr;
    }

    return plugin->create();
}
