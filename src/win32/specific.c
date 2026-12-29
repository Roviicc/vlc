/*****************************************************************************
 * specific.c: Win32 specific initialization
 *****************************************************************************
 * Copyright (C) 2001-2004, 2010 VLC authors and VideoLAN
 *
 * Authors: Samuel Hocevar <sam@zoy.org>
 *          Gildas Bazin <gbazin@videolan.org>
 *
 * This program is free software; you can redistribute it and/or modify it
 * under the terms of the GNU Lesser General Public License as published by
 * the Free Software Foundation; either version 2.1 of the License, or
 * (at your option) any later version.
 *
 * This program is distributed in the hope that it will be useful,
 * but WITHOUT ANY WARRANTY; without even the implied warranty of
 * MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. See the
 * GNU Lesser General Public License for more details.
 *
 * You should have received a copy of the GNU Lesser General Public License
 * along with this program; if not, write to the Free Software Foundation,
 * Inc., 51 Franklin Street, Fifth Floor, Boston MA 02110-1301, USA.
 *****************************************************************************/

#ifdef HAVE_CONFIG_H
# include "config.h"
#endif

#ifndef UNICODE
# define UNICODE
#endif
#include <vlc_common.h>
#include <vlc_url.h>
#include "../libvlc.h"
#include "../lib/libvlc_internal.h"

#include <winsock2.h>

static int system_InitWSA(int hi, int lo)
{
    WSADATA data;

    if (WSAStartup(MAKEWORD(hi, lo), &data) == 0)
    {
        if (LOBYTE(data.wVersion) == 2 && HIBYTE(data.wVersion) == 2)
            return 0;
        /* Winsock DLL is not usable */
        WSACleanup( );
    }
    return -1;
}

/**
 * Initializes Winsock.
 */
void system_Init(void)
{
    if (system_InitWSA(2, 2) && system_InitWSA(1, 1))
        fputs("Error: cannot initialize Winsocks\n", stderr);
}

/*****************************************************************************
 * system_Configure: check for system specific configuration options.
 *****************************************************************************/

/* Must be same as in modules/control/win_msg.c */
typedef struct
{
    int argc;
    int enqueue;
    char data[];
} vlc_ipc_data_t;

#if WINAPI_FAMILY_PARTITION(WINAPI_PARTITION_DESKTOP)
/* The player that the user sees, and neither a program that uses libvlc nor a
 * conversion in a terminal: files from the file manager can be sent to it. */
static bool IsPlayer( libvlc_int_t *vlc )
{
    if( var_InheritBool( vlc, "ignore-config" ) )
        return false;

    char *intf = var_InheritString( vlc, "intf" );
    bool ret = intf == NULL || *intf == '\0'
            || !strncmp( intf, "any", 3 ) || !strncmp( intf, "qt", 2 )
            || !strncmp( intf, "skins2", 6 );
    free( intf );
    return ret;
}

/* Sends the files and their input options to another instance */
static void SendFiles( libvlc_int_t *vlc, HWND ipcwindow,
                       int argc, const char *const argv[] )
{
    char *uris[argc + 1]; /* there may be no file */
    size_t size = sizeof (vlc_ipc_data_t);

    for( int i = 0; i < argc; i++ )
    {
        /* A relative path is only valid in this process */
        uris[i] = NULL;
        if( argv[i][0] != ':' && strstr( argv[i], "://" ) == NULL )
            uris[i] = vlc_path2uri( argv[i], NULL );
        if( uris[i] == NULL )
            uris[i] = strdup( argv[i] );
        if( unlikely(uris[i] == NULL) )
            abort();
        size += sizeof (size_t) + strlen( uris[i] ) + 1;
    }

    vlc_ipc_data_t *data = malloc( size );
    if( unlikely(data == NULL) )
        abort();

    data->argc = argc;
    data->enqueue = var_InheritBool( vlc, "playlist-enqueue" );

    size_t offset = 0;
    for( int i = 0; i < argc; i++ )
    {
        size_t len = strlen( uris[i] ) + 1;
        memcpy( &data->data[offset], &len, sizeof (size_t) );
        offset += sizeof (size_t);
        memcpy( &data->data[offset], uris[i], len );
        offset += len;
        free( uris[i] );
    }

    /* Windows only lets the process that the user started come to the front,
     * pass that on to the one that plays */
    DWORD pid;
    if( GetWindowThreadProcessId( ipcwindow, &pid ) )
        AllowSetForegroundWindow( pid );

    COPYDATASTRUCT wm_data = {
        .dwData = 0, .cbData = size, .lpData = data,
    };
    SendMessage( ipcwindow, WM_COPYDATA, 0, (LPARAM)&wm_data );
    free( data );
}
#endif

void system_Configure( libvlc_int_t *p_this, int i_argc, const char *const ppsz_argv[] )
{
#if WINAPI_FAMILY_PARTITION(WINAPI_PARTITION_DESKTOP)
    const bool always = var_InheritBool( p_this, "one-instance" );
    const bool from_file =
        var_InheritBool( p_this, "one-instance-when-started-from-file" );
    /* use the instance that runs already, if there is one */
    const bool reuse = always
        || ( from_file && var_InheritBool( p_this, "started-from-file" ) );

    /* An instance that was opened without a file has to listen too, else the
     * next file from the file manager would open a second window. */
    if( !reuse && !( from_file && IsPlayer( p_this ) ) )
        return;

    /* A named mutex, so that instances started together wait for each other */
    HANDLE hmutex = CreateMutex( NULL, FALSE, L"VLC ipc " TEXT(VERSION) );
    if( hmutex == NULL )
    {
        /* Failed for some reason. Just ignore the option and go on as
         * normal. */
        msg_Err( p_this, "one instance mode DISABLED "
                 "(mutex couldn't be created)" );
        return;
    }
    WaitForSingleObject( hmutex, INFINITE );

    /* The window created by the IPC helper thread of a running instance */
    HWND ipcwindow = reuse ? FindWindow( 0, L"VLC ipc " TEXT(VERSION) ) : NULL;
    if( ipcwindow == NULL )
    {
        msg_Dbg( p_this, "listening to files from other instances" );
        libvlc_InternalAddIntf( p_this, "win_msg,none" );
        ReleaseMutex( hmutex );
        CloseHandle( hmutex );
        return;
    }

    /* also without a file, the running instance comes to the front */
    SendFiles( p_this, ipcwindow, i_argc, ppsz_argv );

    ReleaseMutex( hmutex );
    CloseHandle( hmutex );

    /* Bye bye */
    system_End( );
    exit( 0 );
#endif
}

/**
 * Cleans up after system_Init() and system_Configure().
 */
void system_End(void)
{
    /* XXX: In theory, we should not call this if WSAStartup() failed. */
    WSACleanup();
}
