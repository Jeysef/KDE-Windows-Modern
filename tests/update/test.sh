#!/bin/bash
# What a Qt or Plasma update does to the installed parts, in a fake root:
#   - binary-loads.sh notices a plugin that no longer loads
#   - windows-modern-taskbar.sh moves the restored stock taskbar aside, or
#     puts it back when our plugin does not load
#   - home-applets.sh (read-only /usr, #41) installs, gives way to the stock
#     taskbar when ours does not load, and leaves nothing behind
#   - greeter-lib.sh finds the login screen on Fedora, Arch and Debian (#40)
# `ldd` is faked: "broken" in the file's name means it does not load.
set -euo pipefail
repo="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
fail() { echo "FAIL: $1"; exit 1; }

mkdir "$tmp/bin"
cat > "$tmp/bin/ldd" <<'LDD'
#!/bin/bash
file="${*: -1}"
if [[ "$file" == *broken* ]]; then
    echo "$file: /lib64/libQt6Qml.so.6: version \`Qt_6.11_PRIVATE_API' not found (required by $file)"
else
    echo "	libQt6Qml.so.6 => /lib64/libQt6Qml.so.6 (0x0)"
fi
LDD
cat > "$tmp/bin/systemctl" <<'CTL'
#!/bin/bash
[[ "$*" != *show-environment* ]] || echo "QT_PLUGIN_PATH=${FAKE_PLUGIN_PATH:-}"
CTL
chmod +x "$tmp/bin/ldd" "$tmp/bin/systemctl"
export PATH="$tmp/bin:$PATH"
touch "$tmp/ok.so" "$tmp/broken.so"

"$repo/scripts/binary-loads.sh" "$tmp/ok.so" || fail "a good plugin loads"
! out="$("$repo/scripts/binary-loads.sh" "$tmp/broken.so")" || fail "a broken plugin is noticed"
grep -q PRIVATE_API <<< "$out" || fail "it says what is missing"
! "$repo/scripts/binary-loads.sh" "$tmp/none.so" >/dev/null || fail "a missing plugin is noticed"

# ── The taskbar after an update ──
hook="$repo/plasma/applets/org.kde.windowsmodern.icontasks/after-update/windows-modern-taskbar.sh"
stock=usr/share/plasma/plasmoids/org.kde.plasma.icontasks
backup=var/lib/windows-modern/backup/plasmoids/org.kde.plasma.icontasks
new_root() {
    export WM_ROOT="$tmp/root"
    rm -rf "$WM_ROOT"; mkdir -p "$WM_ROOT/$backup" "$WM_ROOT/usr/share/plasma/plasmoids"
    echo old > "$WM_ROOT/$backup/metadata.json"
}
new_root; mkdir "$WM_ROOT/$stock"; echo new > "$WM_ROOT/$stock/metadata.json"
"$hook" "$tmp/ok.so" >/dev/null
[ ! -e "$WM_ROOT/$stock" ] || fail "the stock taskbar an update restored is moved aside"
[ "$(cat "$WM_ROOT/$backup/metadata.json")" = new ] || fail "the backup is the updated one"
"$hook" "$tmp/ok.so" >/dev/null
if [ -e "$WM_ROOT/$stock" ] || [ ! -e "$WM_ROOT/$backup" ]; then fail "nothing changes on a normal boot"; fi

"$hook" "$tmp/broken.so" >/dev/null
[ -e "$WM_ROOT/$stock/metadata.json" ] || fail "the stock taskbar returns when ours does not load"
[ -e "$WM_ROOT/$backup/metadata.json" ] || fail "its backup is kept"
"$hook" "$tmp/broken.so" >/dev/null
[ -e "$WM_ROOT/$stock/metadata.json" ] || fail "and it stays"

# ── The applets in the home folder ──
home_applets() { HOME="$tmp/my home" "$repo/scripts/home-applets.sh" "$@"; }
tray=org.kde.windowsmodern.systemtray taskbar=org.kde.plasma.icontasks
link="$tmp/my home/.local/share/plasma/plasmoids/$taskbar"
dropin="$tmp/my home/.config/systemd/user/plasma-plasmashell.service.d/windows-modern.conf"
WM_HOME_APPLETS=1 home_applets needed || fail "WM_HOME_APPLETS=1 uses the home folder"
! WM_HOME_APPLETS=0 home_applets needed || fail "WM_HOME_APPLETS=0 does not"
home_applets install "$tray" "$tmp/ok.so" "$repo/plasma/applets/$tray/metadata.json"
[ ! -e "$link" ] || fail "the tray needs no package"
FAKE_PLUGIN_PATH=/opt/other home_applets install "$taskbar" "$tmp/ok.so" \
    "$repo/plasma/applets/org.kde.windowsmodern.icontasks/metadata.json"
[ "$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["KPlugin"]["Id"])' "$link/metadata.json")" = "$taskbar" ] \
    || fail "our package has the stock taskbar's ID"
[ -f "$link/contents/ui/main.qml" ] || fail "our package is complete, or Plasma takes the stock one"
grep -q "QT_PLUGIN_PATH=.*my home.*/plugins:/opt/other\"" "$dropin" || fail "plasmashell gets our folder and keeps others"
[ -f "$(home_applets path "$taskbar")" ] || fail "the plugin is where 'path' says"

# An update breaks it: Plasma's taskbar until it is rebuilt.
sed -i 's/\*broken\*/*icontasks*/' "$tmp/bin/ldd"
HOME="$tmp/my home" bash "$tmp/my home/.local/share/windows-modern/home-applets.sh" check
[ ! -e "$link" ] || fail "our package goes when the plugin does not load"
sed -i 's/\*icontasks\*/*broken*/' "$tmp/bin/ldd"
home_applets check
[ -e "$link" ] || fail "and returns when it loads again"

home_applets remove "$taskbar"
[ ! -L "$link" ] || fail "uninstalled: Plasma's taskbar"
[ -f "$dropin" ] || fail "the tray still needs the drop-in"
home_applets remove "$tray"
[ -z "$(find "$tmp/my home" -type f -o -type l)" ] || fail "nothing is left behind"

# ── The login screen's path ──
greeter() (
    # shellcheck source=scripts/greeter-lib.sh
    source "$repo/scripts/greeter-lib.sh"
    greeter_path
)
for path in /usr/libexec /usr/lib /usr/lib/x86_64-linux-gnu/libexec; do
    rm -rf "$WM_ROOT"; mkdir -p "$WM_ROOT/usr/lib/systemd/user"
    printf '[Service]\nExecStart=%s/plasma-login-greeter\n' "$path" > "$WM_ROOT/usr/lib/systemd/user/plasma-login.service"
    [ "$(greeter)" = "$path/plasma-login-greeter" ] || fail "greeter in $path (from the unit)"
done
rm -rf "$WM_ROOT"; mkdir -p "$WM_ROOT/usr/lib"; touch "$WM_ROOT/usr/lib/plasma-login-greeter"
[ "$(greeter)" = /usr/lib/plasma-login-greeter ] || fail "greeter in /usr/lib (no unit)"
rm -rf "$WM_ROOT"; mkdir -p "$WM_ROOT"
! greeter >/dev/null || fail "no greeter is an error"

echo "ALL PASSED"
