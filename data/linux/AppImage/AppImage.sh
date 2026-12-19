#!/bin/bash

set -eu

ARCH=$(uname -m)
VERSION=$(pacman -Q misterdownloadmanager-git | awk '{print $2; exit}')
export ARCH VERSION

SHARUN="https://raw.githubusercontent.com/pkgforge-dev/Anylinux-AppImages/refs/heads/main/useful-tools/quick-sharun.sh"

export OUTPATH=./dist
export OUTNAME="MisterDownloadManager-${VERSION}-${ARCH}.AppImage"

export ADD_HOOKS="self-updater.bg.hook"
#export UPINFO="gh-releases-zsync|${GITHUB_REPOSITORY%/*}|${GITHUB_REPOSITORY#*/}|latest|*$ARCH.AppImage.zsync"
export ICON=/usr/share/icons/hicolor/scalable/apps/misterdownloadmanager.svg
export DESKTOP=/usr/share/applications/io.github.anefzaoui.misterdownloadmanager.desktop

# Remove leftovers
rm -rf AppDir dist

# Add libraries
wget --retry-connrefused --tries=30 "$SHARUN" -O ./quick-sharun
chmod +x ./quick-sharun

# Deploy dependencies
# MDM has no /usr/share datadir of its own; quick-sharun's string-scan
# datadir auto-detection can match unrelated system dirs (e.g. /usr/share/ufw,
# whose files are root-readable-only on some systems) and abort the build.
export DEPLOY_DATADIR=0
./quick-sharun \
	/usr/bin/misterdownloadmanager \
    /usr/bin/misterdownloadmanager-cli \
    /usr/bin/misterdownloadmanager-mcp \
    /usr/bin/misterdownloadmanager-nmhost

# Turn AppDir into AppImage
./quick-sharun --make-appimage
