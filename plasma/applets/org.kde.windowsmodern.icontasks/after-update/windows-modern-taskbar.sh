#!/bin/bash
# ───────────────────────────────────────────────────────────────────
#  windows-modern-taskbar.sh — keep the taskbar right after an update
#
#  Our taskbar uses the stock one's plugin ID, and Plasma prefers the stock
#  package (/usr/share/plasma/plasmoids/org.kde.plasma.icontasks) when both
#  are there. dev.sh moves that package aside; every plasma-desktop update
#  puts it back, and the stock taskbar with it. Run at boot, before the
#  login screen (windows-modern-taskbar.service):
#
#    our plugin loads         → move the stock package aside again
#    our plugin does not load → put the stock package back, so there is a
#                               working taskbar until ours is rebuilt
#
#  Usage:  windows-modern-taskbar.sh <plugin .so>
#  WM_ROOT: prefix for the paths (tests/update/test.sh).
# ───────────────────────────────────────────────────────────────────
set -eu
SO="$1"
STOCK="${WM_ROOT:-}/usr/share/plasma/plasmoids/org.kde.plasma.icontasks"
BACKUP="${WM_ROOT:-}/var/lib/windows-modern/backup/plasmoids/org.kde.plasma.icontasks"

if [ -f "$SO" ] && ! grep -qE 'not found|undefined symbol' <<< "$(ldd -r "$SO" 2>&1)"; then
    if [ -d "$STOCK" ]; then
        mkdir -p "$(dirname "$BACKUP")"
        rm -rf "$BACKUP"
        mv "$STOCK" "$BACKUP"
        echo "A Plasma update had put the stock taskbar back; moved aside again."
    fi
elif [ ! -d "$STOCK" ] && [ -d "$BACKUP" ]; then
    cp -a "$BACKUP" "$STOCK"
    echo "The Windows Modern taskbar does not load any more; the stock one is back. Run ./install.sh icontasks."
fi
