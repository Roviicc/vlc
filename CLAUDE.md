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
- Wine needs `--qt-compositor=dummy` and `QSG_RHI_BACKEND=opengl`. It is no proof
  for a real PC.

**To test waiting and freezing,** add a temporary delay in the code (the library
thread, a disk read, a network search), compare before and after, then remove it.

## Never tested so far

Discs, casting, streaming, TV tuners, real translations, screen readers, using
every window by keyboard only, deleting real files, saving song details.
