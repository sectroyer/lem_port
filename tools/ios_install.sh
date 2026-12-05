#!/bin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
# Installs the signed iOS app on a USB-connected iPad or iPhone and, if given,
# copies the DOS Lemmings data folder into the app's files. Works for every
# iOS version, also those Xcode 16 can no longer run apps on.
# Needs libimobiledevice's tools: sudo port install ideviceinstaller
#
#   tools/ios_install.sh [-r] [-u UDID] APP [DATA_FOLDER]
#
#   APP          the built Lem_Port.app (Release-iphoneos/Lem_Port.app)
#   DATA_FOLDER  optional; the folder with main.dat, level000.dat, ...
#                Its files go to the app's Documents (files of the same name
#                are replaced, others are kept).
#   -u UDID      the device, when more than one is connected (idevice_id -l)
#   -r           remove the app first, then install it fresh. With a free
#                Apple ID iOS refuses to update an app while three such apps
#                are on the device ("maximum number of apps for free
#                development profiles"); removing and installing again works.
#
# Before every install the app's settings, last replay and Documents are
# copied to ~/Library/Application Support/Lem_Port/ios-backup/<UDID>/<date>;
# after the install they are put back if the app on the device has none.
set -e

udid=""
remove=0
while [ $# -gt 0 ]; do
    case "$1" in
        -u) udid="$2"; shift 2 ;;
        -r) remove=1; shift ;;
        *) break ;;
    esac
done
if [ $# -lt 1 ] || [ $# -gt 2 ]; then
    echo "usage: $0 [-r] [-u UDID] APP [DATA_FOLDER]" >&2
    exit 1
fi
app="$1"
data="$2"

for tool in idevice_id ideviceinstaller afcclient; do
    if ! command -v "$tool" >/dev/null 2>&1; then
        echo "$tool is missing: sudo port install ideviceinstaller" >&2
        exit 1
    fi
done
if [ ! -f "$app/Info.plist" ]; then
    echo "$app is not an app bundle" >&2
    exit 1
fi
if [ -n "$data" ] && [ ! -d "$data" ]; then
    echo "$data is not a folder" >&2
    exit 1
fi

devices=$(idevice_id -l)
if [ -z "$devices" ]; then
    echo "no device connected (connect it by USB, unlock it, tap Trust)" >&2
    exit 1
fi
if [ -z "$udid" ]; then
    if [ "$(echo "$devices" | wc -l)" -gt 1 ]; then
        echo "more than one device, choose one with -u:" >&2
        echo "$devices" >&2
        exit 1
    fi
    udid="$devices"
fi

bundle=$(plutil -extract CFBundleIdentifier raw "$app/Info.plist")
settings="Library/Application Support/lem_port"
backups="$HOME/Library/Application Support/Lem_Port/ios-backup/$udid"

esc=$(printf '\033')
afc() {   # afc container|documents  (commands on stdin); prints the output
    afcclient -u "$udid" "--$1" "$bundle" 2>/dev/null | sed "s/$esc\[[0-9;]*m//g" | grep -v '^afc:' || true
}

# Puts every file of a local folder onto the device (file by file: `put -r`
# onto an existing folder would nest a second copy inside it).
upload() {   # upload LOCAL_DIR REMOTE_DIR container|documents
    {
        (cd "$1" && find . -mindepth 1 -type d) | sed 's|^\./||' | while read -r d; do
            echo "mkdir \"$2/$d\""
        done
        (cd "$1" && find . -type f ! -name .DS_Store) | sed 's|^\./||' | while read -r f; do
            echo "put -f \"$1/$f\" \"$2/$f\""
        done
        echo quit
    } | afc "$3" >/dev/null
}

installed=0
if ideviceinstaller -u "$udid" list --user 2>/dev/null | grep -q "^$bundle,"; then
    installed=1
fi

backup=""
if [ "$installed" = 1 ]; then
    backup="$backups/$(date +%Y-%m-%d_%H%M%S)"
    mkdir -p "$backup"
    printf 'get -rf "%s" "%s"\nquit\n' "$settings" "$backup/settings" | afc container >/dev/null
    printf 'get -rf "Documents" "%s"\nquit\n' "$backup/Documents" | afc container >/dev/null
    if [ -f "$backup/settings/lem_port/config.txt" ]; then
        echo "settings saved to $backup"
    elif [ "$remove" = 1 ]; then
        echo "could not copy the app's settings; not removing it" >&2
        exit 1
    fi
fi

if [ "$remove" = 1 ] && [ "$installed" = 1 ]; then
    echo "removing $bundle"
    ideviceinstaller -u "$udid" uninstall "$bundle"
fi

echo "installing $bundle on $udid"
ideviceinstaller -u "$udid" install "$app"

# Put the settings back if the app has none (fresh install). The newest
# backup is used, also from an earlier run.
if ! printf 'ls "%s/lem_port"\nquit\n' "$settings" | afc container | grep -q config.txt; then
    # The newest backup that holds settings (a later one may be empty).
    last=$(find "$backups" -mindepth 4 -maxdepth 4 -type f -path "*/settings/lem_port/config.txt" 2>/dev/null | sort | tail -1)
    last=${last%settings/lem_port/config.txt}
    if [ -n "$last" ]; then
        printf 'mkdir "Library/Application Support"\nmkdir "%s"\nquit\n' "$settings" | afc container >/dev/null
        upload "${last}settings" "$settings" container
        echo "settings restored from $last"
        if [ -z "$data" ] && [ -d "${last}Documents" ]; then
            upload "${last}Documents" "Documents" documents
            echo "game files restored from $last"
        fi
    fi
fi

if [ -n "$data" ]; then
    echo "copying $data into the app's files"
    upload "$data" "Documents" documents
fi
echo "app's files now:"
printf 'ls Documents\nquit\n' | afc documents | sed 's/^/  /' || true
echo "done: start Lem_Port on the device"
