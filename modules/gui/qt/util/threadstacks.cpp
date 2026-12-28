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

#include "threadstacks.hpp"

#if defined(_WIN32) && defined(__x86_64__)

#include <algorithm>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <map>

#include <windows.h>
#include <tlhelp32.h>
#include <cxxabi.h>

namespace {

// Names of the functions of a module, from the symbol table that the linker
// writes at the end of the file. There is none when the file was stripped.
class Symbols
{
public:
    explicit Symbols(const wchar_t *path)
    {
        FILE *file = _wfopen(path, L"rb");
        if (!file)
            return;
        read(file);
        fclose(file);
    }

    std::string find(std::uint32_t rva) const
    {
        auto it = std::upper_bound(m_symbols.begin(), m_symbols.end(), rva,
                                   [](std::uint32_t v, const Symbol &s) { return v < s.rva; });
        if (it == m_symbols.begin())
            return {};
        --it;

        const char *name = m_names.data() + it->name;
        int status = 0;
        char *demangled = abi::__cxa_demangle(name, nullptr, nullptr, &status);
        std::string ret = demangled ? demangled : name;
        free(demangled);
        if (ret.size() > 160)
            ret = ret.substr(0, 157) + "...";
        return ret;
    }

private:
    struct Symbol
    {
        std::uint32_t rva;
        std::uint32_t name;
    };

    void read(FILE *file)
    {
        IMAGE_DOS_HEADER dos;
        IMAGE_NT_HEADERS64 nt;
        if (fread(&dos, sizeof(dos), 1, file) != 1 || dos.e_magic != IMAGE_DOS_SIGNATURE
            || fseek(file, dos.e_lfanew, SEEK_SET) || fread(&nt, sizeof(nt), 1, file) != 1
            || nt.Signature != IMAGE_NT_SIGNATURE)
            return;

        const DWORD count = nt.FileHeader.NumberOfSymbols;
        if (!nt.FileHeader.PointerToSymbolTable || !count)
            return;

        std::vector<IMAGE_SECTION_HEADER> sections(nt.FileHeader.NumberOfSections);
        if (fread(sections.data(), sizeof(IMAGE_SECTION_HEADER), sections.size(), file) != sections.size())
            return;

        // the names that are longer than 8 characters follow the table
        std::vector<char> table(size_t(count) * IMAGE_SIZEOF_SYMBOL);
        std::uint32_t size = 0;
        if (fseek(file, nt.FileHeader.PointerToSymbolTable, SEEK_SET)
            || fread(table.data(), table.size(), 1, file) != 1
            || fread(&size, sizeof(size), 1, file) != 1 || size < sizeof(size))
            return;
        m_names.resize(size);
        if (fread(m_names.data() + sizeof(size), size - sizeof(size), 1, file) != 1)
            m_names.assign(size, 0);
        m_names.push_back(0);

        for (DWORD i = 0; i < count; ++i)
        {
            IMAGE_SYMBOL symbol;
            memcpy(&symbol, table.data() + size_t(i) * IMAGE_SIZEOF_SYMBOL, IMAGE_SIZEOF_SYMBOL);
            i += symbol.NumberOfAuxSymbols;

            if (symbol.SectionNumber <= 0 || size_t(symbol.SectionNumber) > sections.size()
                || !ISFCN(symbol.Type))
                continue;
            const auto &section = sections[symbol.SectionNumber - 1];

            std::uint32_t name;
            if (symbol.N.Name.Short == 0)
                name = symbol.N.Name.Long;
            else
            {
                name = m_names.size();
                m_names.insert(m_names.end(), symbol.N.ShortName, symbol.N.ShortName + 8);
                m_names.push_back(0);
            }
            if (name < m_names.size())
                m_symbols.push_back({std::uint32_t(section.VirtualAddress + symbol.Value), name});
        }
        std::sort(m_symbols.begin(), m_symbols.end(),
                  [](const Symbol &a, const Symbol &b) { return a.rva < b.rva; });
    }

    std::vector<Symbol> m_symbols;
    std::vector<char> m_names;
};

using GetThreadDescription_ptr = HRESULT (WINAPI *)(HANDLE, PWSTR *);

std::string toUtf8(const wchar_t *text)
{
    char buffer[MAX_PATH * 3];
    if (!WideCharToMultiByte(CP_UTF8, 0, text, -1, buffer, sizeof(buffer), nullptr, nullptr))
        return {};
    return buffer;
}

} // namespace

struct ThreadStacks::Private
{
    static constexpr size_t maxStack = 512 * 1024;
    static constexpr size_t maxDepth = 48;

    DWORD interfaceId = 0;
    std::vector<char> copy = std::vector<char>(maxStack + 16);
    std::map<HMODULE, std::unique_ptr<Symbols>> symbols;
    std::map<DWORD, std::int64_t> cpuTimes;
    GetThreadDescription_ptr getDescription = nullptr;

    std::string describe(DWORD64 address)
    {
        HMODULE module = nullptr;
        if (!GetModuleHandleExW(GET_MODULE_HANDLE_EX_FLAG_FROM_ADDRESS
                                | GET_MODULE_HANDLE_EX_FLAG_UNCHANGED_REFCOUNT,
                                reinterpret_cast<LPCWSTR>(address), &module))
            return "(generated code)";

        wchar_t path[MAX_PATH] = {};
        GetModuleFileNameW(module, path, MAX_PATH - 1);
        const wchar_t *slash = wcsrchr(path, L'\\');
        const std::uint32_t rva = address - reinterpret_cast<DWORD64>(module);

        auto &names = symbols[module];
        if (!names)
            names = std::make_unique<Symbols>(path);

        char offset[16];
        snprintf(offset, sizeof(offset), "+0x%x", unsigned(rva));
        std::string ret = toUtf8(slash ? slash + 1 : path) + offset;
        const std::string name = names->find(rva);
        if (!name.empty())
            ret += " " + name;
        return ret;
    }

    // The thread is only stopped for the time of a copy. Nothing here may wait
    // for a lock (this includes allocating memory) while it is stopped, since
    // the thread may be holding it.
    std::vector<std::string> read(HANDLE thread)
    {
        CONTEXT context;
        memset(&context, 0, sizeof(context));
        context.ContextFlags = CONTEXT_FULL;

        const DWORD64 to = (reinterpret_cast<DWORD64>(copy.data()) + 15) & ~DWORD64(15);
        DWORD64 from = 0;
        size_t size = 0;

        if (SuspendThread(thread) == DWORD(-1))
            return {};
        if (GetThreadContext(thread, &context))
        {
            MEMORY_BASIC_INFORMATION info;
            from = context.Rsp & ~DWORD64(15);
            if (VirtualQuery(reinterpret_cast<LPCVOID>(from), &info, sizeof(info))
                && info.State == MEM_COMMIT && !(info.Protect & (PAGE_GUARD | PAGE_NOACCESS)))
            {
                const DWORD64 end = reinterpret_cast<DWORD64>(info.BaseAddress) + info.RegionSize;
                size = std::min<DWORD64>(end - from, maxStack);
                memcpy(reinterpret_cast<void *>(to), reinterpret_cast<const void *>(from), size);
            }
        }
        ResumeThread(thread);

        if (!size)
            return {};

        // make the copy refer to itself
        const auto relocate = [&](DWORD64 &value) {
            if (value >= from && value < from + size)
                value = value - from + to;
        };
        for (size_t i = 0; i + sizeof(DWORD64) <= size; i += sizeof(DWORD64))
            relocate(*reinterpret_cast<DWORD64 *>(to + i));
        for (DWORD64 *reg : { &context.Rsp, &context.Rbp, &context.Rbx, &context.Rsi, &context.Rdi,
                              &context.R12, &context.R13, &context.R14, &context.R15 })
            relocate(*reg);

        std::vector<DWORD64> addresses;
        while (addresses.size() < maxDepth && context.Rip)
        {
            addresses.push_back(context.Rip);

            const DWORD64 previous = context.Rsp;
            if (previous < to || previous + sizeof(DWORD64) > to + size)
                break;

            DWORD64 base = 0;
            if (auto function = RtlLookupFunctionEntry(context.Rip, &base, nullptr))
            {
                void *data = nullptr;
                DWORD64 frame = 0;
                RtlVirtualUnwind(UNW_FLAG_NHANDLER, base, context.Rip, function, &context,
                                 &data, &frame, nullptr);
            }
            else
            {
                // a function that doesn't call others and doesn't use the stack
                context.Rip = *reinterpret_cast<DWORD64 *>(context.Rsp);
                context.Rsp += sizeof(DWORD64);
            }
            if (context.Rsp <= previous)
                break;
        }

        std::vector<std::string> ret;
        for (size_t i = 0; i < addresses.size(); ++i)
            // the address is the one to return to, the call is before
            ret.push_back(describe(addresses[i] - (i ? 1 : 0)));
        return ret;
    }

    template<typename F>
    void forEachThread(const F &callback)
    {
        HANDLE snapshot = CreateToolhelp32Snapshot(TH32CS_SNAPTHREAD, 0);
        if (snapshot == INVALID_HANDLE_VALUE)
            return;
        THREADENTRY32 entry;
        entry.dwSize = sizeof(entry);
        const DWORD process = GetCurrentProcessId();
        for (BOOL ok = Thread32First(snapshot, &entry); ok; ok = Thread32Next(snapshot, &entry))
        {
            if (entry.th32OwnerProcessID != process || entry.th32ThreadID == GetCurrentThreadId())
                continue;
            HANDLE thread = open(entry.th32ThreadID);
            if (!thread)
                continue;
            callback(entry.th32ThreadID, thread);
            CloseHandle(thread);
        }
        CloseHandle(snapshot);
    }

    static HANDLE open(DWORD id)
    {
        return OpenThread(THREAD_SUSPEND_RESUME | THREAD_GET_CONTEXT | THREAD_QUERY_INFORMATION,
                          FALSE, id);
    }

    std::string name(HANDLE thread)
    {
        PWSTR text = nullptr;
        if (!getDescription || FAILED(getDescription(thread, &text)) || !text)
            return {};
        std::string ret = toUtf8(text);
        LocalFree(text);
        return ret;
    }
};

ThreadStacks::ThreadStacks()
    : d(std::make_unique<Private>())
{
    d->interfaceId = GetCurrentThreadId();
    d->getDescription = reinterpret_cast<GetThreadDescription_ptr>(
        reinterpret_cast<void *>(GetProcAddress(GetModuleHandleW(L"kernelbase.dll"), "GetThreadDescription")));
}

std::vector<std::string> ThreadStacks::interfaceThread()
{
    HANDLE thread = Private::open(d->interfaceId);
    if (!thread)
        return {};
    auto ret = d->read(thread);
    CloseHandle(thread);
    return ret;
}

std::vector<ThreadStacks::Thread> ThreadStacks::busiest(size_t count)
{
    std::vector<Thread> threads;
    std::map<DWORD, std::int64_t> times;
    d->forEachThread([&](DWORD id, HANDLE thread) {
        FILETIME created, exited, kernel, user;
        if (!GetThreadTimes(thread, &created, &exited, &kernel, &user))
            return;
        const auto toMs = [](const FILETIME &t) {
            return std::int64_t((std::uint64_t(t.dwHighDateTime) << 32 | t.dwLowDateTime) / 10000);
        };
        const std::int64_t total = toMs(kernel) + toMs(user);
        times[id] = total;
        const auto it = d->cpuTimes.find(id);
        threads.push_back({id, {}, total - (it != d->cpuTimes.end() ? it->second : 0), {}});
    });
    d->cpuTimes = std::move(times);

    std::sort(threads.begin(), threads.end(),
              [](const Thread &a, const Thread &b) { return a.cpu > b.cpu; });
    if (threads.size() > count)
        threads.resize(count);
    for (auto &info : threads)
    {
        HANDLE thread = Private::open(info.id);
        if (!thread)
            continue;
        info.name = d->name(thread);
        info.stack = d->read(thread);
        CloseHandle(thread);
    }
    return threads;
}

std::vector<ThreadStacks::Thread> ThreadStacks::others()
{
    std::vector<Thread> threads;
    d->forEachThread([&](DWORD id, HANDLE thread) {
        if (id != d->interfaceId)
            threads.push_back({id, d->name(thread), 0, d->read(thread)});
    });
    return threads;
}

#else

struct ThreadStacks::Private {};

ThreadStacks::ThreadStacks() = default;

std::vector<std::string> ThreadStacks::interfaceThread() { return {}; }
std::vector<ThreadStacks::Thread> ThreadStacks::busiest(size_t) { return {}; }
std::vector<ThreadStacks::Thread> ThreadStacks::others() { return {}; }

#endif

ThreadStacks::~ThreadStacks() = default;
