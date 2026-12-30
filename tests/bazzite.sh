#!/bin/bash
# ───────────────────────────────────────────────────────────────────
#  bazzite.sh — "Everything" on a fresh Bazzite, in a container
#
#  Boots the real Bazzite image (systemd, read-only /usr, no compiler) with
#  its own Plasma on a screen in memory, runs ./install.sh all as a normal
#  user, then the taskbar scenarios. It is also the one test of a first
#  install: the other suites start from a home that is already set up.
#
#  Usage: tests/bazzite.sh [OUT]      pictures and install.log go to OUT
#                                     (default: /tmp/windows-modern-bazzite)
#    WM_BAZZITE_KEEP=1                leave the container running
#
#  Needs podman, about 13 GB for the image (a 4.4 GB download) and Qt's qml
#  tool here, in the image's Qt version. The checkout is copied without git,
#  like a release zip: the ready-made plugins are those of the release in
#  metadata.json. Set WM_PREBUILT_URL for others.
# ───────────────────────────────────────────────────────────────────
set -euo pipefail
repo="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
out="${1:-/tmp/windows-modern-bazzite}"; mkdir -p "$out"
box=wm-bazzite home=/var/home/tester
image="${WM_BAZZITE_IMAGE:-ghcr.io/ublue-os/bazzite:stable}"

cleanup() {
    podman rm -f "$box" >/dev/null 2>&1 || true
    podman volume rm "$box-etc" "$box-var" >/dev/null 2>&1 || true
}
cleanup
[ "${WM_BAZZITE_KEEP:-0}" = 1 ] || trap cleanup EXIT

# The capabilities are for systemd, polkit and KWin inside; rootless podman
# gives them no power outside the container.
podman run -d --name "$box" --read-only --systemd=always --device /dev/dri \
    --cap-add=SYS_ADMIN,SYS_NICE,NET_ADMIN,SYS_RESOURCE,AUDIT_WRITE \
    --security-opt label=disable --security-opt seccomp=unconfined --security-opt unmask=ALL \
    -v "$box-etc:/etc" -v "$box-var:/var" -v "$repo:/repo:ro" \
    "$image" /sbin/init systemd.unit=multi-user.target >/dev/null
sleep 6
podman exec "$box" bash -c '
    touch /run/ostree-booted
    grep -rl memlock /etc/security/ | xargs -r sed -i "s/^[^#].*memlock.*//"   # not allowed in a container
    useradd -m -d /var/home/tester tester
    systemctl start "user@$(id -u tester)"
    mkdir -p ~tester/KDE-Windows-Modern ~tester/bin ~tester/out; cd /repo
    tar --exclude=./.git --exclude=build --exclude=./third_party -cf - . | tar -xf - -C ~tester/KDE-Windows-Modern
    printf "#!/bin/sh\necho skipped: flatpak \$*\n" > ~tester/bin/flatpak; chmod +x ~tester/bin/flatpak'
for qml in /usr/lib64/qt6/bin/qml /usr/lib/qt6/bin/qml; do
    [ ! -x "$qml" ] || { podman cp "$qml" "$box:$home/bin/qml"; break; }
done
podman exec "$box" chown -R tester: "$home"

# Global themes write to kdedefaults; startplasma puts it on this path.
session=(WAYLAND_DISPLAY=wl-test XDG_SESSION_TYPE=wayland XDG_CURRENT_DESKTOP=KDE KDE_FULL_SESSION=true
    KDE_SESSION_VERSION=6 LANG=en_US.UTF-8 XDG_MENU_PREFIX=plasma-
    "XDG_CONFIG_DIRS=$home/.config/kdedefaults:/etc/xdg:/usr/share/kde-settings/kde-profile/default/xdg")
as_user() {
    podman exec -i -u 1000:1000 -w "$home/KDE-Windows-Modern" "$box" env "HOME=$home" \
        "PATH=$home/bin:/usr/local/bin:/usr/bin" XDG_RUNTIME_DIR=/run/user/1000 \
        DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus "WM_PREBUILT_URL=${WM_PREBUILT_URL:-}" \
        "WM_HIDDEN=$home/out" KWIN_WAYLAND_NO_PERMISSION_CHECKS=1 "${session[@]}" "$@"
}
as_user systemctl --user set-environment "${session[@]}" QT_QPA_PLATFORM=wayland
as_user systemd-run --user --quiet --unit=wl-test \
    --setenv=KWIN_WAYLAND_NO_PERMISSION_CHECKS=1 --setenv=KWIN_SCREENSHOT_NO_PERMISSION_CHECKS=1 \
    kwin_wayland --virtual --width 1920 --height 1080 --socket wl-test --no-lockscreen
sleep 4
as_user systemctl --user start plasma-plasmashell
sleep 6

echo "installing everything ($out/install.log)..."
as_user ./install.sh all --dark </dev/null > "$out/install.log" 2>&1 || { tail -5 "$out/install.log"; exit 1; }
as_user bash plasma/applets/org.kde.windowsmodern.icontasks/verify.sh
as_user bash plasma/applets/org.kde.windowsmodern.systemtray/verify.sh

as_user busctl --user set-property org.a11y.Bus /org/a11y/bus org.a11y.Status IsEnabled b true
as_user systemctl --user restart plasma-plasmashell
sleep 6
# The scenarios read messages from log.txt, as hidden.sh writes it.
as_user bash -c 'journalctl --user -b -f -o short-iso --no-pager 2>/dev/null \
    | sed -uE "s/^(.{10})T(.{8})[^ ]* [^ ]+ ([^ []+)\[[0-9]+\]:/\1 \2 \3:/" > ~/out/log.txt' &
sleep 1
status=0
as_user python3 -c 'import sys; sys.path.insert(0, "tests")
from e2e import session; session.screenshot(sys.argv[1])' "$home/out/desktop.png" || status=1
as_user tests/icontasks/e2e.py --out "$home/out/icontasks" || status=1
podman cp "$box:$home/out/." "$out/"
echo "look at $out/desktop.png"
exit "$status"
