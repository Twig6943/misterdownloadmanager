#!/usr/bin/env bash
# Builds MDM's AppImage with quick-sharun. Run this on Arch Linux (or the container release.yml
# uses): quick-sharun bundles the runtime of the machine it runs on, and an old distro's glibc
# cannot load current host Mesa drivers through cross-libc-dlopen. The programs/packages are
# still built on the oldest supported Ubuntu; this script only wraps those binaries.
#   build-appimage.sh <tree> <dist> <version> <x86_64|arm64>
# <tree> is either build-linux.sh's tree (with usr/bin) or the folder from its tar.gz.
set -euo pipefail

tree=$1
dist=$2
version=$3
arch=$4
root="$(cd "$(dirname "$0")/../.." && pwd)"

case "$arch" in
  x86_64) pkg_arch=x86_64 ;;
  arm64)  pkg_arch=aarch64 ;;
  *) echo "no AppImage is built for $arch" >&2; exit 1 ;;
esac
name="MisterDownloadManager-$version-linux-$arch"
stage="$dist/stage-appimage"
appdir="$stage/AppDir"
rm -rf "$stage"
mkdir -p "$appdir/usr/bin" "$appdir/usr/share/applications" \
  "$appdir/usr/share/icons/hicolor/scalable/apps" \
  "$appdir/usr/share/icons/hicolor/256x256/apps" \
  "$appdir/usr/share/misterdownloadmanager" \
  "$appdir/usr/share/doc/misterdownloadmanager"

programs=(misterdownloadmanager misterdownloadmanager-nmhost misterdownloadmanager-cli misterdownloadmanager-mcp)
if [ -x "$tree/usr/bin/misterdownloadmanager" ]; then
  cp -a "$tree/usr/." "$appdir/usr/"
else
  for p in "${programs[@]}"; do cp "$tree/$p" "$appdir/usr/bin/$p"; done
  cp -r "$tree/extension-chromium" "$appdir/usr/share/misterdownloadmanager/"
  cp "$tree/mdm-firefox.xpi" "$appdir/usr/share/misterdownloadmanager/"
  cp "$tree/LICENSE" "$tree/ATTRIBUTION.md" "$appdir/usr/share/doc/misterdownloadmanager/"
fi
# The one-colour tray icon (#2665) and the full-colour scalable icon (#2742), in both trees.
install -D -m 644 "$root/crates/app/assets/icons/app/mdm-symbolic.svg" \
  "$appdir/usr/share/icons/hicolor/scalable/apps/misterdownloadmanager-symbolic.svg"
install -D -m 644 "$root/data/linux/misterdownloadmanager.svg" \
  "$appdir/usr/share/icons/hicolor/scalable/apps/misterdownloadmanager.svg"
cat > "$appdir/usr/share/applications/misterdownloadmanager.desktop" <<EOF
[Desktop Entry]
Type=Application
Name=Mister Download Manager
Comment=Download manager
Exec=misterdownloadmanager %U
Icon=misterdownloadmanager
Terminal=false
Categories=Network;FileTransfer;
StartupWMClass=misterdownloadmanager
MimeType=x-scheme-handler/magnet;application/x-bittorrent;
Keywords=mdm;idm;download manager;
EOF

# quick-sharun at a fixed commit, checked by sha256 before it runs.
quick_sharun_commit="fe3fd90c8199206bec3e83ab154928835cb56930"
quick_sharun_sha256="8018db1f62c661c54be2aedef58af0573190ad6c96595ab1d48a57b49537fc87"
quick_sharun="$stage/quick-sharun"
wget -q -O "$quick_sharun" \
  "https://raw.githubusercontent.com/pkgforge-dev/Anylinux-AppImages/$quick_sharun_commit/useful-tools/quick-sharun.sh"
echo "$quick_sharun_sha256  $quick_sharun" | sha256sum -c -
chmod +x "$quick_sharun"

# Update information (#24): AppImageLauncher, Gear Lever and AppImageUpdate read it from the
# AppImage, find the latest release's .zsync and download only the parts that changed. MDM's own
# Update now doesn't need it. The pattern also matches the names up to 0.2.4, with "-experimental".
update="gh-releases-zsync|anefzaoui|misterdownloadmanager|latest|MisterDownloadManager-*-linux-$arch*.AppImage.zsync"
# MDM has no /usr/share datadir of its own; quick-sharun's string-scan datadir
# auto-detection can match unrelated system dirs and abort the build.
appimage_env=(
  APPDIR="$appdir"
  OUTPATH="$dist"
  OUTNAME="$name.AppImage"
  VERSION="$version"
  APPIMAGE_ARCH="$pkg_arch"
  ARCH="$pkg_arch"
  UPINFO="$update"
  ICON="$appdir/usr/share/icons/hicolor/scalable/apps/misterdownloadmanager.svg"
  DESKTOP="$appdir/usr/share/applications/misterdownloadmanager.desktop"
  DEPLOY_DATADIR=0
  # As in pkgforge's AppImages: host drivers from this Arch runtime, via cross-libc-dlopen.
  USE_HOST_DRIVERS=1
)
rm -f "$dist/$name.AppImage" "$dist/$name.AppImage.zsync"
(
  cd "$stage"
  env "${appimage_env[@]}" "$quick_sharun" \
    "$appdir/usr/bin/misterdownloadmanager" \
    "$appdir/usr/bin/misterdownloadmanager-cli" \
    "$appdir/usr/bin/misterdownloadmanager-mcp" \
    "$appdir/usr/bin/misterdownloadmanager-nmhost"
  env "${appimage_env[@]}" "$quick_sharun" --make-appimage
)
[ -f "$dist/$name.AppImage" ] || { echo "no AppImage was produced" >&2; exit 1; }
if [ ! -f "$dist/$name.AppImage.zsync" ] && command -v zsyncmake >/dev/null 2>&1; then
  (cd "$dist" && zsyncmake -u "$name.AppImage" -o "$name.AppImage.zsync" "$name.AppImage")
fi
