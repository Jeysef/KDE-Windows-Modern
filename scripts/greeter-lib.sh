#!/bin/bash
# ───────────────────────────────────────────────────────────────────
#  greeter-lib.sh — shared by install-greeter-live.sh and
#  uninstall-greeter-system.sh (sourced, not run)
# ───────────────────────────────────────────────────────────────────

# Where this system's login screen binary is: what Plasma Login Manager's own
# unit starts. Fedora /usr/libexec, Arch /usr/lib (#40), Debian
# /usr/lib/<multiarch>/libexec. WM_ROOT: prefix for tests.
greeter_path() {
    local unit path
    for unit in "${WM_ROOT:-}"/usr/lib/systemd/user/plasma-login.service "${WM_ROOT:-}"/lib/systemd/user/plasma-login.service; do
        [ -f "$unit" ] || continue
        path="$(sed -n 's|^ExecStart=[-@:+!]*\(/[^ ]*/plasma-login-greeter\).*|\1|p' "$unit" | head -1)"
        [ -n "$path" ] && { echo "$path"; return 0; }
    done
    for path in /usr/libexec /usr/lib /usr/lib/*-linux-gnu*/libexec; do
        [ -f "${WM_ROOT:-}$path/plasma-login-greeter" ] && { echo "$path/plasma-login-greeter"; return 0; }
    done
    return 1
}

# True when the installed greeter is exactly the distro package's file (a
# package update replaces our patched copy). Unknown package manager: false.
greeter_is_pristine() {
    local pkg
    [ -f "$PLM_BINARY" ] || return 1
    if command -v rpm &>/dev/null && pkg="$(rpm -qf "$PLM_BINARY" 2>/dev/null)"; then
        ! grep -q " ${PLM_BINARY}\$" <<< "$(rpm -V "$pkg" 2>/dev/null)"
    elif command -v dpkg &>/dev/null && pkg="$(dpkg -S "$PLM_BINARY" 2>/dev/null)"; then
        ! grep -q " ${PLM_BINARY}\$" <<< "$(dpkg -V "${pkg%%:*}" 2>/dev/null)"
    elif command -v pacman &>/dev/null && pkg="$(pacman -Qoq "$PLM_BINARY" 2>/dev/null)"; then
        ! grep -qF "$PLM_BINARY (" <<< "$(LC_ALL=C pacman -Qkk "$pkg" 2>&1)"
    else
        return 1
    fi
}

# True when a binary runs with the installed libraries: a Plasma or Qt update
# can leave an old backup, or an old build of ours, that no longer does.
binary_links() {
    [ -f "$1" ] && ! grep -qE 'not found|undefined symbol' <<< "$(ldd -r "$1" 2>&1)"
}
