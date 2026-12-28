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

#include "toaster.hpp"

#include "dialogs/dialogs/dialogmodel.hpp"

static constexpr int TOAST_LIFETIME_MS = 8000;
static constexpr int REPEATED_ERROR_MS = 2000;

Toaster::Toaster(QObject *parent)
    : QObject(parent)
{
    m_lifetime.setSingleShot(true);
    m_lifetime.setInterval(TOAST_LIFETIME_MS);
    connect(&m_lifetime, &QTimer::timeout, this, &Toaster::dismiss);

    const auto errors = DialogErrorModel::getInstance();
    assert(errors);
    connect(errors, &DialogErrorModel::countChanged, this, [this, errors]() {
        if (errors->count() == 0)
            return;

        const QModelIndex index = errors->index(errors->count() - 1, 0);

        const QString title = errors->data(index, DialogErrorModel::DIALOG_TITLE).toString();
        const QString text = errors->data(index, DialogErrorModel::DIALOG_TEXT).toString();

        // An error that comes again and again is shown once, and stays closed
        const bool repeated = m_lastError == title + text
                              && m_lastErrorTime.isValid()
                              && m_lastErrorTime.elapsed() < REPEATED_ERROR_MS;
        m_lastError = title + text;
        m_lastErrorTime.start();

        if (repeated)
            return;

        set(Error, title, text, true, {});
    });
}

void Toaster::set(Type type, const QString &title, const QString &text, bool hasDetails, Callback undo)
{
    m_type = type;
    m_title = title;
    m_text = text.trimmed();
    m_hasDetails = hasDetails;
    m_undo = std::move(undo);
    m_active = true;

    // an error stays until it is closed
    if (m_type == Error)
        m_lifetime.stop();
    else if (!m_held)
        m_lifetime.start();

    emit changed();
}

void Toaster::show(Type type, const QString &title, const QString &text, Callback undo)
{
    set(type, title, text, false, std::move(undo));
}

void Toaster::showError(const QString &title, const QString &text)
{
    set(Error, title, text, false, {});
}

void Toaster::dismissError(const QString &about)
{
    if (m_active && m_type == Error && m_text.contains(about))
        dismiss();
}

void Toaster::undo()
{
    const Callback undo = std::move(m_undo);
    m_undo = {};

    dismiss();

    if (undo)
        undo();
}

void Toaster::dismiss()
{
    m_lifetime.stop();
    m_held = false;

    if (!m_active)
        return;

    m_active = false;
    m_undo = {};

    if (m_hasDetails)
    {
        if (const auto errors = DialogErrorModel::getInstance())
            errors->resetRepeatedMessageCount();
    }

    emit changed();
}

void Toaster::hold(bool held)
{
    if (m_held == held)
        return;

    m_held = held;

    if (!m_active)
        return;

    if (held)
        m_lifetime.stop();
    else if (m_type != Error)
        m_lifetime.start();
}
