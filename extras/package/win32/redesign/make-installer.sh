#!/bin/sh
# Makes the Windows installer of this fork from the folder that is in the zip.
#
#   make-installer.sh <folder with vlc.exe> <installer.exe>
#
# Needs makensis, which is in the image that extras/ci/gitlab-ci.yml names.
set -e

[ -f "$1/vlc.exe" ] && [ -n "$2" ] || { echo "usage: $0 <folder with vlc.exe> <installer.exe>"; exit 1; }
here=$(cd "$(dirname "$0")" && pwd)
src=$(cd "$1" && pwd)
out=$(cd "$(dirname "$2")" && pwd)/$(basename "$2")

# The portable folder keeps the settings apart from an official VLC. Settings of
# the person who builds it must not end up in the installer.
[ -d "$src/portable" ] || { echo "$src/portable is missing"; exit 1; }
[ -z "$(find "$src/portable" -type f ! -name README.txt)" ] || { echo "there are settings in $src/portable"; exit 1; }

gen=$(mktemp -d)
trap 'rm -rf "$gen"' EXIT
# the same file types as VLC's own installer
sed -n '/^!macro Macro\(Audio\|Video\|Other\)Extensions/,/^!macroend/p' \
    "$here/../NSIS/helpers/extensions.nsh" > "$gen/extensions.nsh"
cp "$here/side.bmp" "$gen/"

day=$(date -u +%Y.%-m.%-d)
makensis -V2 -WX -DSRC="$src" -DGEN="$gen" -DOUT="$out" \
    -DVERSION="$day" -DBUILD="$day.0" "$here/installer.nsi"
ls -la "$out"
