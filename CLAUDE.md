# This fork of VLC

A redesign of the Qt interface of VLC (Windows and Linux, `modules/gui/qt`), for
the owner's own version. It is not meant for the official VLC project. The macOS
interface and the web remote are not part of it.

## What was decided

Follow these without asking again.

**Must stay the same**
- The cone, untouched, and orange as the main color.
- VLC's wording. Reuse an existing text when there is one. Every new text is
  listed for the owner at the end of the work.
- Every keyboard shortcut. New ones may only use free keys (search: `Ctrl+K`,
  mark a problem: `F12`).
- Every feature. Something may move, it may not disappear.

**Look**
- Main direction: Apple Music on the web. Calm, light, much space, one main
  button per page.
- White or near white surfaces, grey shapes, orange only for the main action,
  the current page and what is playing. White text needs the darker orange.
- Font: Inter. Corners are round, borders are thin.
- Everything uses the tokens in `style/`, never a color or size written by hand.
- Dark mode, small windows (320 x 360), 200 % scale, long names and
  right-to-left are part of the work, not extras.

**Behavior**
- An error names the file and the reason, and says what to do next.
- Removing something can be undone for 8 seconds. Deleting from the disk asks first.
- A page that waits shows grey shapes like its items (`LoadingShapes.qml`), after
  100 ms so that nothing blinks. Never a blank page, never "0 Tracks" while loading.
- An empty page says why it is empty and offers the next step (`EmptyPage.qml`).
- The interface thread never waits for a disk, the network or another thread.

**Icons**
- Only the owner's own redrawn icons, in the 1.6 style, so that no license of
  someone else applies. They live in the owner's Figma file RoveecIcon, page
  "Roveec Icons" (it replaced the older icons page).
- When an icon is missing: look there first, also at the icons that have the name
  of another brand. If none fits, draw it in the same style, add it to its
  category with the same variants (outline and filled), then use it. Name it
  `IconName(VLC)` and tell the owner the name.
- Never add characters, logos of other companies or real people.

## How we work

1. Look at what exists and use the real app before proposing anything.
2. Write a short plan with a recommendation for each choice. Wait for a yes.
3. Design a few key screens first. Wait for a yes, then do the rest.
4. Build in steps, compare each one with the design, polish along the way.
5. Test, commit, push, send a Windows zip. The owner tries it on a real PC.
6. Merge into `master` after the owner said that it works.

**Decide alone:** details of layout, spacing and states, which bug to fix on the
way, the order of the work, technical choices, small fixes that follow the rules
above. Choose the option you would recommend, and mention it at the end.

**Ask first:** merging, a pull request, deleting anything the owner made, a new
visual direction, removing or renaming a feature, a change of the brand,
publishing or sending something to other people, anything that costs money.

**Feedback on one screen applies to all the similar ones**, also the finished
ones. Approved screens otherwise stay as they are.

**Messages to the owner:** plain words, no code terms, short, the result first.
One question at the end. Say honestly what was not tested. Explain steps on
Windows click by click.

## Finding problems

Help > Record Problems writes `vlc-problems.txt` in the user data folder
(`portable\` next to `vlc.exe` in the zip). It lists freezes with the functions
that caused them, slow drawing, clicks, pages, warnings and CPU usage. `F12`
marks the moment. Code: `util/problemrecorder.cpp`, `util/threadstacks.cpp`.
Start from `PROBLEM` and `FREEZE` lines, then look at the click and page before.

The file has names of files in it: never commit one.

## Build and test

**Linux:** Meson with `-Dqt=enabled`. After a change in `src/` or
`modules/access/`, build everything (`ninja`), not only `modules/libqt_plugin.so`.
Run it in Xvfb and look at screenshots. Failing Vulkan plugins may be missing
headers of the machine, they don't matter here.

**Windows:** cross-compiled in the image
`registry.videolan.org/vlc-debian-win64-posix` that `extras/ci/gitlab-ci.yml`
names, with `extras/package/win32/build.sh -a x86_64 -r -i u -p -l -m`.
- The names of the functions must stay in `libqt_plugin.dll`, or the recordings
  can't tell what was slow: replace `-Wl,-s` by `-Wl,-S` for that target in
  `build.ninja`, and strip with `strip -g`.
- The zip has one folder with an empty `portable` folder (only a readme), so that
  the settings stay apart from an installed VLC. Never put settings in it, the
  owner extracts it over the previous version.
- The installer, "VLC Redesign", is made from the same folder with
  `extras/package/win32/redesign/make-installer.sh <folder> <installer.exe>` in that
  image (about 4 minutes). It lives next to an official VLC and must never touch
  it: only the current user, own names in the registry. Don't use
  `package-win32-exe`, that one replaces the official VLC. An update keeps
  `portable`. Test in Wine: install, update, while open, remove.
- Wine needs `--qt-compositor=dummy` and `QSG_RHI_BACKEND=opengl`. It is no proof
  for a real PC.

**Tests of the code:** a second Meson folder with
`-Dtests=enabled -Dqt=enabled -Dvlc=enabled`, then `meson test`. `run_vlc` fails
as root, `mux_webvtt` when that module isn't built: both are no problem.

**To find crashes:** build only `modules/libqt_plugin.so` with
`-fsanitize=address`, start VLC with `LD_PRELOAD=libasan.so` and
`ASAN_OPTIONS=detect_leaks=0`, and send random clicks and keys to a copy of test
files. Everything else read only, without network. A crash in
`~shared_ptr<medialibrary::ILogger>` at the very end only exists on Linux.

**To test waiting and freezing,** add a temporary delay in the code (the library
thread, a disk read, a network search), compare before and after, then remove it.

## Rules learned from bugs

- A window with `exec()` is never opened directly from a page: use
  `DialogsProvider::askLater()` or `DialogsProvider.askText()`. The page may be
  gone before the answer.
- The number of a row is not valid anymore after a menu or a question was open:
  use the id or the path.
- A setting is only written when the user changed it.
- Code that runs later (`QueuedConnection`, another thread) copies what it uses,
  never `[&]`.
- Space plays and pauses everywhere, Enter opens or plays the item.
- On Windows, `C:\film.mp4` looks like an address with the scheme "c". Text of the
  user goes through `drivePathToUri()` (`util/drive_path.hpp`).
- Windows and Linux draw the window with different code (`maininterface/compositor_*`).
  Test the keyboard also with `--qt-compositor=dummy`, it takes the same way as Windows.
- A list that uses the media library lets go of it at `MediaLib::closing()`. Menus
  can live longer than the library.
- Texts on the video stay away from the controls (`covered-bottom`,
  `covered-top`).

## Tested, but only with pretend devices or an imitation of Windows

Casting (a pretend Chromecast), streaming in the local network, converting,
podcasts, extensions, the media manager, deleting real files, saving song
details, German, Arabic and Japanese, most windows by keyboard only, dragging
files into VLC, a damaged media library, reduced animations (forced in the code).

## Never tested so far

Discs, real cast devices, TV tuners, screen readers, a real Windows PC with
several screens, adding buttons in the toolbar editor by keyboard.
