#!/bin/bash
# ───────────────────────────────────────────────────────────────────
#  as-root.sh — one password per run
#
#  Sourced by install-lib.sh (so by install.sh, uninstall.sh and every
#  component script), the C++ applets' dev.sh and fix-dolphin-statusbar.sh.
#  The scripts never ask for a password themselves. Whoever runs them
#  raises privileges once, at the start:
#
#      sudo ./install.sh all          (in a terminal)
#      pkexec ./install.sh all        (from a tool with no terminal)
#
#  Started like that, the script keeps one root process that runs the
#  steps needing root (as_root), and carries on as the user who ran sudo
#  or pkexec, with that user's desktop session: their ~/.config, Plasma
#  restarts and the C++ builds never run as root. The root process ends
#  with the script.
#
#  Started without root, as_root stops the script with a message naming
#  the command to re-run with sudo; steps that need no root still run.
#  Started by root itself (no sudo/pkexec user, e.g. a CI container),
#  nothing changes: everything runs as root, as before.
# ───────────────────────────────────────────────────────────────────

# The user who ran sudo or pkexec, as a uid; empty if none.
_wm_invoking_uid() {
    local uid="${PKEXEC_UID:-${SUDO_UID:-}}"
    [ -n "$uid" ] && [ "$uid" != 0 ] && echo "$uid"
}

# Root process: serve as_root requests from the user's run until "quit".
# Each request is a directory with cmd (a quoted command line), cwd and,
# when the caller's output is not a terminal, an "out" FIFO to write to.
_wm_root_server() {
    local chan="$1" uid="$2" req status
    set +e   # a failing request is reported to its caller, not fatal here
    exec 3<>"$chan/requests"
    while read -r req <&3; do
        [ "$req" = quit ] && break
        # Only request directories the user made inside this channel.
        case "$req" in "$chan"/req.*) ;; *) continue ;; esac
        if [ ! -d "$req" ] || [ -L "$req" ] || [ "$(stat -c %u "$req")" != "$uid" ]; then
            continue
        fi
        (
            cd "$(cat "$req/cwd")" 2>/dev/null || cd /
            if [ -p "$req/out" ]; then
                eval "$(cat "$req/cmd")" > "$req/out" 2>&1 < /dev/null
            else
                eval "$(cat "$req/cmd")"
            fi
        )
        status=$?
        echo "$status" > "$req/status.tmp" && mv "$req/status.tmp" "$req/status"
    done
}

# Environment of the user's desktop session: copied from their running
# plasmashell when there is one, else the usual systemd-logind values.
_wm_session_env() {
    local uid="$1" user home pid
    user="$(id -nu "$uid")"; home="$(getent passwd "$uid" | cut -d: -f6)"
    pid="$(pgrep -u "$uid" -x plasmashell | head -1 || true)"
    if [ -n "$pid" ] && [ -r "/proc/$pid/environ" ]; then
        tr '\0' '\n' < "/proc/$pid/environ" | grep -E '^[A-Za-z_][A-Za-z0-9_]*=' || true
    else
        echo "XDG_RUNTIME_DIR=/run/user/$uid"
        echo "DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/$uid/bus"
        echo "PATH=/usr/local/bin:/usr/bin:/bin"
    fi
    echo "HOME=$home"; echo "USER=$user"; echo "LOGNAME=$user"
    [ -n "${TERM:-}" ] && echo "TERM=$TERM"
    [ -n "${LANG:-}" ] && echo "LANG=$LANG"
    # The run's own settings (WM_BATCH, WM_PREBUILT_URL, ...).
    env | grep -E '^WM_[A-Z_]*=' | grep -v '^WM_ROOT_CHANNEL=' || true
}

# Call at the top of an entry script: wm_elevate_once "$0" "$@".
# Root started on behalf of a user: start the root process and re-run
# the script as that user; returns only in the other cases.
wm_elevate_once() {
    local uid
    [ "$EUID" -eq 0 ] || return 0
    [ -z "${WM_ROOT_CHANNEL:-}" ] || return 0
    uid="$(_wm_invoking_uid)" || return 0
    [ -n "$uid" ] || return 0

    local user chan status=0
    user="$(id -nu "$uid")"
    # Private to the user (their runtime dir is 0700): nobody else can
    # send requests. Owned by the user so their run can write requests.
    chan="$(mktemp -d "/run/user/$uid/windows-modern-root.XXXXXX" 2>/dev/null)" \
        || chan="$(mktemp -d "/tmp/windows-modern-root.XXXXXX")"
    chmod 700 "$chan"; mkfifo -m 600 "$chan/requests"
    chown -R "$uid" "$chan"
    # A background job's stdin is /dev/null: hand it the terminal so root
    # steps that ask something (the greeter's "Type YES") can read it.
    exec 4<&0
    _wm_root_server "$chan" "$uid" <&4 &
    local server=$!
    trap 'kill "$server" 2>/dev/null || true; rm -rf "$chan"' EXIT
    trap 'exit 130' INT TERM

    local -a envs=()
    mapfile -t envs < <(_wm_session_env "$uid")
    local script; script="$(readlink -f "$1")"; shift
    runuser -u "$user" -- env -i "${envs[@]}" WM_ROOT_CHANNEL="$chan" \
        WM_ENTRY="${WM_ENTRY:-$script $*}" bash "$script" "$@" || status=$?

    echo quit > "$chan/requests"
    wait "$server" 2>/dev/null || true
    exit "$status"
}

# as_root <command> [args...]: run one command as root through the root
# process (no password). Without one: already root runs it directly;
# otherwise stop and say how to re-run the script with root.
as_root() {
    if [ "$EUID" -eq 0 ]; then
        "$@"; return
    fi
    if [ -z "${WM_ROOT_CHANNEL:-}" ] || [ ! -p "$WM_ROOT_CHANNEL/requests" ]; then
        # Fails this step (a script with set -e stops here); said once.
        if [ -z "${_WM_ROOT_HINTED:-}" ]; then
            echo -e "\033[31m==>\033[0m This step needs administrator rights. Re-run with sudo:" >&2
            echo "      sudo ${WM_ENTRY:-$0}" >&2
            _WM_ROOT_HINTED=1
        fi
        return 1
    fi
    local req status
    req="$(mktemp -d "$WM_ROOT_CHANNEL/req.XXXXXX")"
    printf '%q ' "$@" > "$req/cmd"
    printf '%s' "$PWD" > "$req/cwd"
    if [ -t 1 ]; then
        # Same terminal as the root process: it writes there directly
        # (progress bars and colours keep working).
        echo "$req" > "$WM_ROOT_CHANNEL/requests"
    else
        mkfifo "$req/out"
        echo "$req" > "$WM_ROOT_CHANNEL/requests"
        cat "$req/out"
    fi
    while [ ! -f "$req/status" ]; do sleep 0.05; done
    status="$(cat "$req/status")"
    rm -rf "$req"
    return "$status"
}

# as_root_script [args...] <<'EOF' ... EOF: run a bash script (stdin) as
# root, with the given arguments.
as_root_script() {
    local file
    file="$(mktemp "${WM_ROOT_CHANNEL:-${TMPDIR:-/tmp}}/script.XXXXXX")"
    cat > "$file"
    local status=0
    as_root bash "$file" "$@" || status=$?
    rm -f "$file"
    return "$status"
}
