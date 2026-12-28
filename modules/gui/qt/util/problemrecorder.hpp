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

#ifndef PROBLEMRECORDER_HPP
#define PROBLEMRECORDER_HPP

#ifdef HAVE_CONFIG_H
# include "config.h"
#endif

#include <atomic>
#include <chrono>
#include <condition_variable>
#include <cstdarg>
#include <deque>
#include <mutex>
#include <string>
#include <thread>
#include <unordered_map>
#include <vector>

#include <QObject>
#include <QPointer>

#include <vlc_common.h>
#include <vlc_messages.h>

#include "util/singleton.hpp"

struct qt_intf_t;
class QQuickWindow;
class ThreadStacks;

/**
 * Writes what happens in the interface to a text file, to find out why it is
 * slow or why something doesn't work: how long it froze and what it was doing,
 * the slow drawing, the clicks, the pages, the warnings and the CPU usage.
 *
 * It is off until the user turns it on from the help menu. The file stays on
 * the computer. Text that is typed is never recorded, the file does contain
 * the names of files.
 */
class ProblemRecorder : public QObject, public Singleton<ProblemRecorder>
{
public:
    /// start or stop, this is remembered for the next time
    void setRecording(bool recording);
    bool isRecording() const { return m_thread.joinable(); }

    /// something is wrong right now
    void mark();

    /// measure how this window is drawn
    void watch(QQuickWindow *window);

    /// open the folder of the recording
    void showFile();

    /// add a line, from any thread, this does nothing when it isn't recording
    static void note(const char *what, const QString &text);

    /// same as note() for the messages of VLC
    static void logMessage(int type, const vlc_log_t *item, const char *format, va_list ap);

    /// the messages window displays the messages, it passes them to logMessage()
    static void setMessagesWindow(bool exists);

protected:
    bool eventFilter(QObject *object, QEvent *event) override;

private:
    explicit ProblemRecorder(qt_intf_t *intf);
    ~ProblemRecorder();
    friend class Singleton<ProblemRecorder>;

    using Clock = std::chrono::steady_clock;

    void start();
    void stop();
    void hookLog(bool hook);
    void describeSystem();

    static void addMessage(int type, const std::string &line);
    void add(const char *what, const std::string &text);
    void flush();
    void run();
    void checkCpu();
    void addRepeated();

    static int keyPressed(vlc_object_t *, const char *, vlc_value_t, vlc_value_t, void *);

    class Pulse;

    qt_intf_t *const m_intf;
    QString m_path;

    std::thread m_thread;
    std::condition_variable m_wakeUp;

    // protected by m_mutex
    std::mutex m_mutex;
    std::vector<std::string> m_lines;
    std::deque<std::string> m_details; ///< last debug messages, only written along with a problem
    std::unordered_map<std::string, int> m_repeated; ///< how many times a message came lately
    bool m_stop = false;
    bool m_marked = false;

    // protected by m_fileMutex
    std::mutex m_fileMutex;
    FILE *m_file = nullptr;
    size_t m_written = 0;

    // only used by the thread
    std::unique_ptr<ThreadStacks> m_stacks;
    Clock::time_point m_cpuDate;
    std::int64_t m_cpuTime = 0;

    // the interface thread answers here
    std::unique_ptr<Pulse> m_pulse;
    std::atomic<std::int64_t> m_answered {0};

    // date of the last click, until the window is drawn again
    std::atomic<std::int64_t> m_clicked {0};
};

#endif // PROBLEMRECORDER_HPP
