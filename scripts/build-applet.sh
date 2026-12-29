#!/bin/bash
# ───────────────────────────────────────────────────────────────────
#  build-applet.sh — build a C++ applet for its dev.sh, as the user
#
#  Starts over when the last build no longer loads (a Qt or Plasma update):
#  make goes by file dates, and packaged headers are older than our objects,
#  so it would keep code built for the old version. Fails, with the
#  compiler's errors, unless the result loads on this system.
#
#  Usage:  scripts/build-applet.sh <source dir> <build dir> <plugin .so>
# ───────────────────────────────────────────────────────────────────
set -euo pipefail
SRC="$1" BUILD="$2" SO="$3"
HERE="$(cd "$(dirname "$0")" && pwd)"

if [ -f "$SO" ] && ! bash "$HERE/binary-loads.sh" "$SO" >/dev/null; then
    echo "The last build was for an older Qt or Plasma: building from scratch."
    rm -rf "$BUILD"
fi

log="$(mktemp)"
trap 'rm -f "$log"' EXIT
if ! { cmake -S "$SRC" -B "$BUILD" -DCMAKE_BUILD_TYPE=Release \
       && cmake --build "$BUILD" --parallel "$(nproc)"; } >"$log" 2>&1; then
    # The errors themselves: with a parallel build they are often far above
    # the last lines (#41).
    errors="$(grep -nE -A4 'CMake Error|(fatal )?error:|Error [0-9]+$|Killed|No such file' "$log" | head -60 || true)"
    echo "${errors:-$(tail -40 "$log")}" >&2
    kept="${BUILD%/}.log"
    cp "$log" "$kept" 2>/dev/null && echo "Full build log: $kept" >&2
    exit 1
fi
tail -1 "$log"

if ! problems="$(bash "$HERE/binary-loads.sh" "$SO")"; then
    echo "The plugin was built but does not load here:" >&2
    echo "$problems" >&2
    exit 1
fi
