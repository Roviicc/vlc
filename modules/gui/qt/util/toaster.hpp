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

#ifndef TOASTER_HPP
#define TOASTER_HPP

#ifdef HAVE_CONFIG_H
# include "config.h"
#endif

#include <functional>

#include <QObject>
#include <QQmlEngine>
#include <QElapsedTimer>
#include <QTimer>

#include "util/singleton.hpp"

/**
 * Short messages shown above the interface: what went wrong, or what was just
 * done and how to undo it.
 *
 * There is one message at a time. It is kept here and not in the view, so that
 * it survives when the view changes, for instance when the player closes.
 */
class Toaster : public QObject, public QMLSingleton<Toaster>
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON

    Q_PROPERTY(bool active READ active NOTIFY changed FINAL)
    Q_PROPERTY(Type type READ type NOTIFY changed FINAL)
    Q_PROPERTY(QString title READ title NOTIFY changed FINAL)
    Q_PROPERTY(QString text READ text NOTIFY changed FINAL)
    Q_PROPERTY(bool canUndo READ canUndo NOTIFY changed FINAL)
    Q_PROPERTY(bool hasDetails READ hasDetails NOTIFY changed FINAL)

public:
    enum Type
    {
        Info,
        Success,
        Error
    };
    Q_ENUM(Type)

    using Callback = std::function<void()>;

    /**
     * @param undo reverts what the message is about, called at most once from the UI thread
     */
    void show(Type type, const QString &title, const QString &text = {}, Callback undo = {});

    bool active() const { return m_active; }
    Type type() const { return m_type; }
    QString title() const { return m_title; }
    QString text() const { return m_text; }
    bool canUndo() const { return static_cast<bool>(m_undo); }
    bool hasDetails() const { return m_hasDetails; }

    Q_INVOKABLE void showInfo(const QString &title) { show(Info, title); }
    Q_INVOKABLE void showError(const QString &title, const QString &text = {});

    /// close the error about this file or folder, if it is displayed: the page tells it already
    void dismissError(const QString& about);
    Q_INVOKABLE void undo();
    Q_INVOKABLE void dismiss();

    /// the message stays as long as it is being used
    Q_INVOKABLE void hold(bool held);

signals:
    void changed();

private:
    explicit Toaster(QObject *parent = nullptr);
    friend class QMLSingleton<Toaster>;
    friend class Singleton<Toaster>;

    void set(Type type, const QString &title, const QString &text, bool hasDetails, Callback undo);

    QTimer m_lifetime;
    bool m_held = false;

    bool m_active = false;
    Type m_type = Info;
    QString m_title;
    QString m_text;
    bool m_hasDetails = false;
    Callback m_undo;

    QString m_lastError;
    QElapsedTimer m_lastErrorTime;
};

#endif // TOASTER_HPP
