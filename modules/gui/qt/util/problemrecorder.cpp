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

#include "problemrecorder.hpp"

#include <QApplication>
#include <QAbstractButton>
#include <QDateTime>
#include <QDesktopServices>
#include <QDir>
#include <QFileInfo>
#include <QKeyEvent>
#include <QMenu>
#include <QMouseEvent>
#include <QQuickItem>
#include <QQuickWindow>
#include <QScreen>
#include <QSettings>
#include <QSysInfo>
#include <QThread>
#include <QUrl>

#include <vlc_configuration.h>
#include <vlc_fs.h>
#include <vlc_interface.h>
#include <vlc_actions.h>
#include <vlc_variables.h>

#ifdef _WIN32
# include <windows.h>
# include <psapi.h>
#else
# include <sys/resource.h>
#endif

#include "qt.hpp"
#include "util/threadstacks.hpp"
#include "util/toaster.hpp"

using namespace std::chrono_literals;

namespace {

constexpr const char *SETTING = "record-problems";

/// the interface is expected to answer before that
constexpr auto FREEZE = 150ms;
/// how often the interface is asked, and the file written
constexpr auto PERIOD = 50ms;
constexpr auto CPU_PERIOD = 10s;

constexpr size_t MAX_FILE = 16 * 1024 * 1024;
constexpr size_t MAX_DETAILS = 300;
constexpr int MAX_REPEATED = 5;

// The recorder is used from any thread, this is only set while it is recording
std::mutex g_mutex;
ProblemRecorder *g_recording = nullptr;

std::atomic<bool> g_messagesWindow {false};

std::int64_t milliseconds(std::chrono::steady_clock::duration d)
{
    return std::chrono::duration_cast<std::chrono::milliseconds>(d).count();
}

std::int64_t now()
{
    return milliseconds(std::chrono::steady_clock::now().time_since_epoch());
}

/// CPU time of the process, in milliseconds
std::int64_t cpuTime()
{
#ifdef _WIN32
    FILETIME created, exited, kernel, user;
    if (!GetProcessTimes(GetCurrentProcess(), &created, &exited, &kernel, &user))
        return 0;
    const auto toMs = [](const FILETIME &t) {
        return std::int64_t((std::uint64_t(t.dwHighDateTime) << 32 | t.dwLowDateTime) / 10000);
    };
    return toMs(kernel) + toMs(user);
#else
    struct rusage usage;
    if (getrusage(RUSAGE_SELF, &usage))
        return 0;
    return (usage.ru_utime.tv_sec + usage.ru_stime.tv_sec) * INT64_C(1000)
         + (usage.ru_utime.tv_usec + usage.ru_stime.tv_usec) / 1000;
#endif
}

/// memory of the process, in megabytes
std::int64_t memory()
{
#ifdef _WIN32
    PROCESS_MEMORY_COUNTERS counters;
    if (K32GetProcessMemoryInfo(GetCurrentProcess(), &counters, sizeof(counters)))
        return counters.WorkingSetSize >> 20;
#endif
    return 0;
}

QString className(const QObject *object)
{
    QString name = QString::fromLatin1(object->metaObject()->className());
    const int end = name.indexOf(QLatin1String("_QML"));
    return end > 0 ? name.left(end) : name;
}

/// the text of a button or of an item
QString label(const QObject *object)
{
    // the content of an edited text is private
    if (object->inherits("QQuickTextInput") || object->inherits("QQuickTextEdit")
        || object->inherits("QLineEdit") || object->inherits("QTextEdit")
        || object->inherits("QPlainTextEdit"))
        return {};
    for (const char *property : {"text", "title"})
    {
        const QVariant value = object->property(property);
        if (value.typeId() == QMetaType::QString && !value.toString().isEmpty())
            return value.toString().left(60).simplified();
    }
    return {};
}

/// the visible item at this position, preferably one with a text or that is clicked
QQuickItem *itemAt(QQuickItem *item, const QPointF &point, bool &useful)
{
    auto children = item->childItems();
    std::stable_sort(children.begin(), children.end(),
                     [](const auto a, const auto b) { return a->z() < b->z(); });
    QQuickItem *first = nullptr;
    for (auto it = children.crbegin(); it != children.crend(); ++it)
    {
        const QPointF inside = item->mapToItem(*it, point);
        const bool contained = (*it)->contains(inside);
        if (!(*it)->isVisible() || (*it)->opacity() <= 0 || (!contained && (*it)->clip()))
            continue;
        bool childUseful = false;
        QQuickItem *found = itemAt(*it, inside, childUseful);
        if (!contained && found == *it)
            continue;
        // something that covers the window without being visible
        if (childUseful)
        {
            useful = true;
            return found;
        }
        if (!first)
            first = found;
    }
    if (!useful)
        useful = !label(item).isEmpty() || item->inherits("QQuickAbstractButton");
    return useful || !first ? item : first;
}

/// what is displayed at this position, from the inside to the outside
QString describe(QQuickWindow *window, const QPointF &position)
{
    bool useful = false;
    QQuickItem *item = itemAt(window->contentItem(), position, useful);

    QStringList names;
    for (; item && names.size() < 6; item = item->parentItem())
    {
        const QString name = className(item);
        const QString text = label(item);
        if (text.isEmpty() && name.startsWith(QLatin1String("QQuick")))
            continue; // the basic items don't tell anything
        names += text.isEmpty() ? name : name + QStringLiteral(" \"%1\"").arg(text);
    }
    return names.join(QLatin1String(" < "));
}

bool isModifier(int key)
{
    return key == Qt::Key_Control || key == Qt::Key_Shift || key == Qt::Key_Alt
        || key == Qt::Key_Meta || key == Qt::Key_AltGr;
}

/// don't write the name of the user nor passwords
std::string clean(const std::string &text)
{
    static const std::vector<std::string> homes = [] {
        const QString home = QDir::homePath();
        std::vector<std::string> ret;
        if (home.size() < 4)
            return ret;
        ret.push_back(QDir::toNativeSeparators(home).toStdString());
        ret.push_back(home.toStdString());
        ret.push_back(QUrl::fromLocalFile(home).path(QUrl::FullyEncoded).mid(home.startsWith('/') ? 0 : 1).toStdString());
        return ret;
    }();

    std::string ret = text;
    for (const auto &home : homes)
        for (size_t i = 0; (i = ret.find(home, i)) != std::string::npos; ++i)
            ret.replace(i, home.size(), "~");

    for (size_t i = 0; (i = ret.find("://", i)) != std::string::npos;)
    {
        i += 3;
        const size_t end = ret.find_first_of("/ \"'<>`", i);
        const size_t at = ret.rfind('@', end);
        if (at != std::string::npos && at >= i && at != end)
            ret.replace(i, at - i, "***");
    }
    return ret;
}

std::string timestamp()
{
    return QDateTime::currentDateTime().toString(QStringLiteral("HH:mm:ss.zzz ")).toStdString();
}

} // namespace

// Lives in the interface thread, answers as soon as that thread is available
class ProblemRecorder::Pulse : public QObject
{
public:
    explicit Pulse(ProblemRecorder *recorder) : m_recorder(recorder) {}

protected:
    bool event(QEvent *event) override
    {
        if (event->type() != QEvent::User)
            return QObject::event(event);
        m_recorder->m_answered = now();
        return true;
    }

private:
    ProblemRecorder *const m_recorder;
};

ProblemRecorder::ProblemRecorder(qt_intf_t *intf)
    : m_intf(intf)
{
    char *dir = config_GetUserDir(VLC_USERDATA_DIR);
    if (dir)
        m_path = QDir(QString::fromUtf8(dir)).filePath(QStringLiteral("vlc-problems.txt"));
    free(dir);

    if (m_intf->mainSettings->value(SETTING, false).toBool())
        start();
}

ProblemRecorder::~ProblemRecorder()
{
    stop();
}

void ProblemRecorder::setRecording(bool recording)
{
    if (recording == isRecording())
        return;

    if (recording)
        start();
    else
        stop();
    m_intf->mainSettings->setValue(SETTING, isRecording());

    if (isRecording())
        Toaster::getInstance()->show(Toaster::Info, qtr("Recording problems"),
                                     qtr("Press F12 when something goes wrong"));
    else if (recording)
        Toaster::getInstance()->showError(qtr("Could not save the recording"));
    else
        Toaster::getInstance()->showInfo(qtr("Recording stopped"));
}

void ProblemRecorder::showFile()
{
    if (isRecording())
        flush();
    QDesktopServices::openUrl(QUrl::fromLocalFile(QFileInfo(m_path).absolutePath()));
}

void ProblemRecorder::start()
{
    assert(!isRecording());
    if (m_path.isEmpty())
        return;

    // keep one older file
    QDir().mkpath(QFileInfo(m_path).absolutePath());
    if (QFileInfo(m_path).size() > qint64(MAX_FILE / 2))
    {
        const QString old = QFileInfo(m_path).dir().filePath(QStringLiteral("vlc-problems-old.txt"));
        QFile::remove(old);
        QFile::rename(m_path, old);
    }

    m_file = vlc_fopen(QFile::encodeName(m_path).constData(), "ab");
    if (!m_file)
        return;

    m_written = 0;
    m_stop = false;
    m_marked = false;
    m_details.clear();
    m_clicked = 0;
    m_answered = now();
    m_stacks = std::make_unique<ThreadStacks>();
    m_pulse = std::make_unique<Pulse>(this);
    m_cpuDate = Clock::now();
    m_cpuTime = cpuTime();

    describeSystem();
    {
        std::lock_guard lock(g_mutex);
        g_recording = this;
    }
    hookLog(true);

    qApp->installEventFilter(this);
    var_AddCallback(vlc_object_instance(m_intf), "key-pressed", keyPressed, this);
    for (QWindow *window : QGuiApplication::allWindows())
    {
        if (const auto quick = qobject_cast<QQuickWindow *>(window))
            watch(quick);
    }

    m_thread = std::thread(&ProblemRecorder::run, this);
}

void ProblemRecorder::stop()
{
    if (!isRecording())
        return;

    qApp->removeEventFilter(this);
    var_DelCallback(vlc_object_instance(m_intf), "key-pressed", keyPressed, this);
    for (QWindow *window : QGuiApplication::allWindows())
        window->setProperty("vlcProblemRecorder", {});

    hookLog(false);
    {
        std::lock_guard lock(g_mutex);
        g_recording = nullptr;
    }

    add("stop", "end of the recording");
    {
        std::lock_guard lock(m_mutex);
        m_stop = true;
    }
    m_wakeUp.notify_all();
    m_thread.join();

    m_pulse.reset();
    m_stacks.reset();
    fclose(m_file);
    m_file = nullptr;
}

void ProblemRecorder::hookLog(bool hook)
{
    if (g_messagesWindow)
        return; // it passes the messages

    // This replaces the other loggers, a file or the console, until VLC is
    // started again
    static const struct vlc_logger_operations ops =
    {
        [](void *, int type, const vlc_log_t *item, const char *format, va_list ap) {
            logMessage(type, item, format, ap);
        },
        nullptr
    };
    vlc_LogSet(vlc_object_instance(m_intf), hook ? &ops : nullptr, nullptr);
}

void ProblemRecorder::setMessagesWindow(bool exists)
{
    g_messagesWindow = exists;
    ProblemRecorder *recorder;
    {
        std::lock_guard lock(g_mutex);
        recorder = g_recording;
    }
    if (!exists && recorder)
        recorder->hookLog(true);
}

void ProblemRecorder::logMessage(int type, const vlc_log_t *item, const char *format, va_list ap)
{
    {
        std::lock_guard lock(g_mutex);
        if (!g_recording)
            return;
    }

    const int canc = vlc_savecancel();
    char *text;
    va_list copy;
    va_copy(copy, ap);
    const int length = vasprintf(&text, format, copy);
    va_end(copy);
    if (length >= 0)
    {
        addMessage(type, std::string(item->psz_module ? item->psz_module : "") + ": " + text);
        free(text);
    }
    vlc_restorecancel(canc);
}

void ProblemRecorder::addMessage(int type, const std::string &line)
{

    std::lock_guard lock(g_mutex);
    if (!g_recording)
        return;
    if (type == VLC_MSG_ERR)
        g_recording->add("error", line);
    else if (type == VLC_MSG_WARN)
        g_recording->add("warning", line);
    else
    {
        // the headers of the requests may contain passwords
        const QString lower = QString::fromStdString(line).toLower();
        for (const char *secret : {"authorization", "cookie", "password", "token"})
        {
            if (lower.contains(QLatin1String(secret)))
                return;
        }

        std::lock_guard detailsLock(g_recording->m_mutex);
        g_recording->m_details.push_back(timestamp() + "  " + clean(line));
        if (g_recording->m_details.size() > MAX_DETAILS)
            g_recording->m_details.pop_front();
    }
}

void ProblemRecorder::note(const char *what, const QString &text)
{
    std::lock_guard lock(g_mutex);
    if (g_recording)
        g_recording->add(what, text.toStdString());
}

void ProblemRecorder::add(const char *what, const std::string &text)
{
    std::string line = what + (": " + clean(text));
    std::lock_guard lock(m_mutex);
    // something may repeat the same message forever, addRepeated() tells how often
    const std::string_view type = what;
    if (type == "error" || type == "warning" || type == "qt")
    {
        if (m_repeated.size() < 1000 || m_repeated.count(line))
        {
            if (++m_repeated[line] > MAX_REPEATED)
                return;
        }
    }
    line.insert(0, timestamp());
    if (m_lines.size() < 2000)
        m_lines.push_back(std::move(line));
}

void ProblemRecorder::mark()
{
    if (!isRecording())
        return;
    QStringList windows;
    for (const QWindow *window : QGuiApplication::topLevelWindows())
    {
        if (window->isVisible())
            windows += QStringLiteral("%1 \"%2\" %3x%4%5").arg(className(window), window->title())
                           .arg(window->width()).arg(window->height())
                           .arg(window->isActive() ? QStringLiteral(" active") : QString());
    }
    add("PROBLEM", "marked by the user, windows: " + windows.join(QLatin1String(", ")).toStdString());
    {
        std::lock_guard lock(m_mutex);
        m_marked = true;
    }
    m_wakeUp.notify_all();
    Toaster::getInstance()->showInfo(qtr("Problem marked"));
}

void ProblemRecorder::describeSystem()
{
    add("start", "---------- " + QDateTime::currentDateTime().toString(Qt::ISODate).toStdString()
                 + " VLC " VERSION_MESSAGE ", built " __DATE__ " " __TIME__);

    QString system = QStringLiteral("%1 %2, %3 cores").arg(QSysInfo::prettyProductName(),
                         QSysInfo::kernelVersion()).arg(QThread::idealThreadCount());
#ifdef _WIN32
    MEMORYSTATUSEX status;
    status.dwLength = sizeof(status);
    if (GlobalMemoryStatusEx(&status))
        system += QStringLiteral(", %1 MB of memory, %2 MB free")
                      .arg(status.ullTotalPhys >> 20).arg(status.ullAvailPhys >> 20);
#endif
    add("system", system.toStdString());

    for (const QScreen *screen : QGuiApplication::screens())
        add("screen", QStringLiteral("%1x%2, scale %3, %4 Hz").arg(screen->size().width())
                          .arg(screen->size().height()).arg(screen->devicePixelRatio())
                          .arg(screen->refreshRate()).toStdString());
}

void ProblemRecorder::watch(QQuickWindow *window)
{
    if (window->property("vlcProblemRecorder").toBool())
        return;
    window->setProperty("vlcProblemRecorder", true);

    const auto api = window->rendererInterface()->graphicsApi();
    note("window", QStringLiteral("%1 %2x%3, graphics api %4%5").arg(className(window))
                       .arg(window->width()).arg(window->height()).arg(int(api))
                       .arg(qEnvironmentVariableIntValue("QSG_RHI_PREFER_SOFTWARE_RENDERER")
                                ? QStringLiteral(" (no graphics card)") : QString()));

    // Those are emitted by the thread that draws the window, in this order
    struct Frames
    {
        std::int64_t started = 0;
        std::int64_t previous = 0;
        std::int64_t since = 0;
        int count = 0, slow = 0;
        std::int64_t worst = 0;
        std::int64_t longestGap = 0;
    };
    const auto frames = std::make_shared<Frames>();
    const QString name = className(window);

    const auto context = new QObject(window);
    connect(window, &QQuickWindow::beforeSynchronizing, context, [frames] {
        frames->started = now();
    }, Qt::DirectConnection);
    connect(window, &QQuickWindow::frameSwapped, context, [frames, name] {
        const std::int64_t date = now();
        const std::int64_t duration = frames->started ? date - frames->started : 0;
        const std::int64_t gap = frames->previous ? date - frames->previous : 0;
        frames->previous = date;
        frames->started = 0;

        {
            std::lock_guard lock(g_mutex);
            if (!g_recording)
                return;
            const std::int64_t clicked = g_recording->m_clicked.exchange(0);
            if (clicked && date - clicked >= 100)
                g_recording->add("slow click", "the window changed "
                                 + std::to_string(date - clicked) + " ms after the click");
        }

        if (duration >= 100)
            note("slow drawing", QStringLiteral("%1 ms in %2").arg(duration).arg(name));

        // only what moves matters, nothing is drawn the rest of the time
        if (gap < 250)
        {
            ++frames->count;
            if (gap > 34)
                ++frames->slow;
            frames->longestGap = std::max(frames->longestGap, gap);
        }
        frames->worst = std::max(frames->worst, duration);
        if (!frames->since)
            frames->since = date;
        if (date - frames->since >= 5000)
        {
            if (frames->count >= 10 && frames->slow * 10 >= frames->count)
                note("not smooth", QStringLiteral("%1 of %2 pictures were late in %3, longest wait %4 ms, longest drawing %5 ms")
                                       .arg(frames->slow).arg(frames->count).arg(name)
                                       .arg(frames->longestGap).arg(frames->worst));
            const std::int64_t previous = frames->previous;
            *frames = {};
            frames->previous = previous;
            frames->since = date;
        }
    }, Qt::DirectConnection);
}

bool ProblemRecorder::eventFilter(QObject *object, QEvent *event)
{
    switch (event->type())
    {
    case QEvent::MouseButtonPress:
    case QEvent::MouseButtonDblClick:
    {
        const auto mouse = static_cast<QMouseEvent *>(event);
        QString target;
        if (const auto window = qobject_cast<QQuickWindow *>(object))
        {
            target = describe(window, mouse->position());
            m_clicked = now();
        }
        else if (const auto widget = qobject_cast<QWidget *>(object))
        {
            // the event is also sent to the parents when it isn't used
            if (widget->childAt(mouse->position().toPoint()))
                break;
            target = className(widget);
            QString text = label(widget);
            if (const auto menu = qobject_cast<QMenu *>(widget))
            {
                if (const auto action = menu->actionAt(mouse->position().toPoint()))
                    text = action->text();
            }
            if (!text.isEmpty())
                target += QStringLiteral(" \"%1\"").arg(text);
            target += QStringLiteral(" in ") + className(widget->window());
        }
        else
            break;
        note(event->type() == QEvent::MouseButtonPress ? "click" : "double click",
             QStringLiteral("%1,%2%3 %4").arg(int(mouse->position().x())).arg(int(mouse->position().y()))
                 .arg(mouse->button() == Qt::RightButton ? QStringLiteral(" right") : QString(), target));
        break;
    }
    case QEvent::KeyPress:
    {
        const auto key = static_cast<QKeyEvent *>(event);
        // a key is sent to the window, then to the item that has the focus
        if (!object->isWindowType() || key->isAutoRepeat() || isModifier(key->key()))
            break;
        if (key->key() == Qt::Key_F12 && key->modifiers() == Qt::NoModifier)
        {
            mark();
            return true;
        }
        // never what is typed
        const bool shortcut = key->modifiers() & (Qt::ControlModifier | Qt::MetaModifier)
                            && !(key->modifiers() & Qt::AltModifier);
        if (shortcut || key->text().isEmpty() || !key->text().at(0).isPrint())
            note("key", QKeySequence(key->keyCombination()).toString());
        break;
    }
    case QEvent::Expose:
        if (const auto window = qobject_cast<QQuickWindow *>(object))
            watch(window);
        break;
    case QEvent::Show:
    case QEvent::Hide:
        if (const auto widget = qobject_cast<QWidget *>(object); widget && widget->isWindow())
            note(event->type() == QEvent::Show ? "open" : "close",
                 QStringLiteral("%1 \"%2\"").arg(className(widget), widget->windowTitle()));
        break;
    default:
        break;
    }
    return false;
}

void ProblemRecorder::flush()
{
    // nobody has to wait for the disk to add a line
    std::lock_guard fileLock(m_fileMutex);
    std::vector<std::string> lines;
    {
        std::lock_guard lock(m_mutex);
        lines.swap(m_lines);
    }
    if (lines.empty() || m_written > MAX_FILE)
        return;
    for (const auto &line : lines)
    {
        fwrite(line.data(), line.size(), 1, m_file);
        fputs("\r\n", m_file);
        m_written += line.size() + 2;
    }
    fflush(m_file);
}

void ProblemRecorder::addRepeated()
{
    std::lock_guard lock(m_mutex);
    for (const auto &[line, count] : m_repeated)
    {
        if (count > MAX_REPEATED)
            m_lines.push_back(timestamp() + "repeated " + std::to_string(count - MAX_REPEATED) + " more times, " + line);
    }
    m_repeated.clear();
}

int ProblemRecorder::keyPressed(vlc_object_t *, const char *, vlc_value_t, vlc_value_t value, void *data)
{
    // the video may have its own window, its keys don't go through eventFilter()
    if (value.i_int == KEY_F12)
    {
        const auto that = static_cast<ProblemRecorder *>(data);
        QMetaObject::invokeMethod(that, [that] { that->mark(); }, Qt::QueuedConnection);
    }
    return VLC_SUCCESS;
}

void ProblemRecorder::checkCpu()
{
    const auto date = Clock::now();
    if (date - m_cpuDate < CPU_PERIOD)
        return;
    const std::int64_t time = cpuTime();
    const std::int64_t percent = (time - m_cpuTime) * 100 / std::max<std::int64_t>(milliseconds(date - m_cpuDate), 1);
    m_cpuDate = date;
    m_cpuTime = time;
    addRepeated();

    // always read, this tells what the threads used since the last time
    const auto threads = m_stacks->busiest(4);
    if (percent < 40)
        return;
    std::string text = std::to_string(percent) + "% of a core during the last "
                     + std::to_string(CPU_PERIOD.count()) + " s, "
                     + std::to_string(memory()) + " MB of memory";
    for (const auto &thread : threads)
    {
        text += "\r\n    " + (thread.name.empty() ? "thread " + std::to_string(thread.id) : thread.name)
              + ", " + std::to_string(thread.cpu) + " ms";
        for (size_t i = 0; i < thread.stack.size() && i < 12; ++i)
            text += "\r\n        " + thread.stack[i];
    }
    add("busy", text);
}

void ProblemRecorder::run()
{
#if !defined(__APPLE__)
    vlc_thread_set_name("vlc-qt-problems");
#endif

    const auto addStack = [this](const std::vector<std::string> &stack, const std::string &title) {
        if (stack.empty())
            return;
        std::string text = title;
        for (const auto &function : stack)
            text += "\r\n        " + function;
        add("doing", text);
    };
    const auto addDetails = [this] {
        std::lock_guard lock(m_mutex);
        m_lines.push_back("    last messages:");
        for (const auto &line : m_details)
            m_lines.push_back("    " + line);
        m_details.clear();
    };
    const auto addOthers = [&] {
        for (const auto &thread : m_stacks->others())
            addStack(thread.stack, "other thread " + (thread.name.empty() ? std::to_string(thread.id) : thread.name));
    };

    std::int64_t asked = 0;    // when the pending question was sent, 0 if none
    std::int64_t previous = now();
    std::int64_t nextStack = 0;
    int stacks = 0;
    std::vector<std::string> lastStack;

    std::unique_lock lock(m_mutex);
    while (!m_stop)
    {
        m_wakeUp.wait_for(lock, PERIOD, [this] { return m_stop || m_marked; });
        const bool marked = std::exchange(m_marked, false);
        const bool stopping = m_stop;
        lock.unlock();

        const std::int64_t date = now();

        // this thread was stopped too: the computer slept, or it is very busy
        const std::int64_t late = date - previous - milliseconds(PERIOD);
        if (late > 1000)
        {
            add("computer", "slept or was very busy for " + std::to_string(late) + " ms");
            asked = 0;
        }
        previous = date;

        if (asked && m_answered >= asked)
        {
            const std::int64_t duration = m_answered - asked;
            if (duration >= milliseconds(FREEZE))
            {
                add("FREEZE", "the interface did not answer for " + std::to_string(duration) + " ms");
                if (duration >= 1000)
                    addDetails();
            }
            asked = 0;
        }
        else if (asked && date - asked >= milliseconds(FREEZE) && date >= nextStack && stacks < 12)
        {
            auto stack = m_stacks->interfaceThread();
            const std::string title = "during a freeze, after " + std::to_string(date - asked) + " ms";
            if (stack == lastStack && !stack.empty())
                add("doing", title + ", still the same");
            else
                addStack(stack, title);
            lastStack = std::move(stack);
            // it may be waiting for another thread
            if (stacks == 4)
                addOthers();
            ++stacks;
            nextStack = date + 100 * stacks;
        }

        if (!asked && !stopping)
        {
            asked = now();
            stacks = 0;
            nextStack = 0;
            lastStack.clear();
            QCoreApplication::postEvent(m_pulse.get(), new QEvent(QEvent::User));
        }

        if (marked)
        {
            addStack(m_stacks->interfaceThread(), "interface thread");
            addOthers();
            addDetails();
        }

        checkCpu();
        flush();
        lock.lock();
    }
    lock.unlock();
    addRepeated();
    flush();
}
