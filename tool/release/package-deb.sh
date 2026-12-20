#!/bin/bash
set -euo pipefail
bundle=${1:?Pass the Linux release bundle directory}
version=${2:-1.0.1}
root=$(mktemp -d)
chmod 755 "$root"
mkdir -p "$root"/{DEBIAN,opt/driftboard,usr/bin,usr/share/applications,usr/share/pixmaps}
cp -a "$bundle"/. "$root/opt/driftboard/"
ln -s /opt/driftboard/driftboard "$root/usr/bin/driftboard"
install -m644 assets/driftboard.png "$root/usr/share/pixmaps/driftboard.png"
cat >"$root/usr/share/applications/dev.glassminute.driftboard.desktop" <<'APP'
[Desktop Entry]
Type=Application
Name=Driftboard
Comment=Screen time, goals and friends
Exec=/opt/driftboard/driftboard
Icon=driftboard
Terminal=false
Categories=Utility;GTK;
StartupWMClass=dev.glassminute.driftboard
APP
cat >"$root/DEBIAN/control" <<CONTROL
Package: driftboard
Version: ${version}-1
Architecture: amd64
Maintainer: Driftboard <maintainer@driftboard.invalid>
Section: utils
Priority: optional
Installed-Size: $(du -sk "$root/opt" | cut -f1)
Depends: libc6 (>= 2.34), libstdc++6, libgcc-s1, libgtk-3-0 (>= 3.24), libglib2.0-0, libsecret-1-0, libepoxy0, libgl1, libegl1, libx11-6, xdotool, x11-utils, xprintidle, xdg-utils
Recommends: gnome-keyring
Description: Driftboard screen time and focus dashboard
 View activity, set daily goals and compare progress with friends.
 Foreground tracking requires an X11 session.
CONTROL
mkdir -p releases
dpkg-deb -Zxz -z4 --root-owner-group --build "$root" "releases/driftboard_${version}-1_amd64.deb"
