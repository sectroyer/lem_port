#!/bin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
# Builds a self-contained Lem_Port.app and packs it as a zip that can be given
# to other Macs.
#
#   tools/mac_package.sh [-l [-p PREFIX]] [BUILD_DIR]     (default: build-mac)
#
# Default: SDL3 is downloaded and built in; the app is universal (Apple
# Silicon + Intel) and runs on macOS 11+.
# -l: nothing is downloaded; the installed SDL3 (MacPorts in /opt/local, or
#     PREFIX) is used and its library is copied into the app. The app then
#     has that SDL's architectures and minimum macOS version.
set -e
src=$(cd "$(dirname "$0")/.." && pwd)
local_sdl=0
prefix=/opt/local
while getopts lp: opt; do
    case $opt in
        l) local_sdl=1 ;;
        p) prefix=$OPTARG ;;
        *) echo "usage: $0 [-l [-p PREFIX]] [BUILD_DIR]" >&2; exit 2 ;;
    esac
done
shift $((OPTIND - 1))
build=${1:-build-mac}

if [ $local_sdl = 1 ]; then
    lib=$(cd "$prefix/lib" && pwd -P)/$(readlink "$prefix/lib/libSDL3.dylib" || echo libSDL3.dylib)
    [ -f "$lib" ] || { echo "no SDL3 library in $prefix/lib" >&2; exit 1; }
    archs=$(lipo -archs "$lib" | tr ' ' ';')
    minos=$(otool -l "$lib" | awk '/minos/ { print $2; exit }')
    cmake -S "$src" -B "$build" -DCMAKE_BUILD_TYPE=Release -DLEM_FETCH_SDL=OFF \
        -DCMAKE_PREFIX_PATH="$prefix" -DLEM_BUILD_TESTS=OFF \
        "-DCMAKE_OSX_ARCHITECTURES=$archs" -DCMAKE_OSX_DEPLOYMENT_TARGET="${minos:-11.0}"
else
    cmake -S "$src" -B "$build" -DCMAKE_BUILD_TYPE=Release -DLEM_FETCH_SDL=ON \
        -DLEM_BUILD_TESTS=OFF "-DCMAKE_OSX_ARCHITECTURES=arm64;x86_64" \
        -DCMAKE_OSX_DEPLOYMENT_TARGET=11.0
fi
cmake --build "$build" --target lem_port -j 8

app="$build/Lem_Port.app"
if [ $local_sdl = 1 ]; then
    # Put the SDL library into the app and point the executable at it.
    exe="$app/Contents/MacOS/Lem_Port"
    name=$(basename "$lib")
    old=$(otool -L "$exe" | awk '/libSDL3/ { print $1; exit }')
    mkdir -p "$app/Contents/Frameworks"
    cp -f "$lib" "$app/Contents/Frameworks/$name"
    chmod u+w "$app/Contents/Frameworks/$name"
    install_name_tool -id "@executable_path/../Frameworks/$name" "$app/Contents/Frameworks/$name"
    install_name_tool -change "$old" "@executable_path/../Frameworks/$name" "$exe"
    if otool -L "$exe" "$app/Contents/Frameworks/$name" | grep -q "$prefix/"; then
        echo "the app still refers to $prefix" >&2
        exit 1
    fi
fi
# Ad-hoc signature for the whole bundle. Without a paid Developer ID the
# first start on another Mac needs right click -> Open (once).
codesign --force --deep -s - "$app"
rm -f "$build/Lem_Port-macos.zip"
ditto -c -k --keepParent "$app" "$build/Lem_Port-macos.zip"
echo "created $build/Lem_Port-macos.zip"
