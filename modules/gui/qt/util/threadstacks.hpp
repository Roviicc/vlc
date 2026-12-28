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

#ifndef THREADSTACKS_HPP
#define THREADSTACKS_HPP

#ifdef HAVE_CONFIG_H
# include "config.h"
#endif

#include <cstdint>
#include <memory>
#include <string>
#include <vector>

/**
 * What the threads of this process are doing. Only implemented on Windows x64,
 * there is nothing to read elsewhere.
 */
class ThreadStacks
{
public:
    /// must be called from the interface thread
    ThreadStacks();
    ~ThreadStacks();

    /// functions that the interface thread is in, the most recent first
    std::vector<std::string> interfaceThread();

    struct Thread
    {
        unsigned long id;
        std::string name;
        std::int64_t cpu; ///< in milliseconds since the last call
        std::vector<std::string> stack;
    };

    /// the threads that were the most active since the last call
    std::vector<Thread> busiest(size_t count);

    /// all the other threads
    std::vector<Thread> others();

private:
    struct Private;
    std::unique_ptr<Private> d;
};

#endif // THREADSTACKS_HPP
