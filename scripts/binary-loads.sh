#!/bin/bash
# ───────────────────────────────────────────────────────────────────
#  binary-loads.sh — does a compiled plugin or program load on this system?
#
#  A Qt or Plasma update can leave one behind that no longer does ("version
#  `Qt_6.11_PRIVATE_API' not found", a removed library). Prints what is
#  missing and exits 1; prints nothing and exits 0 when it loads.
#
#  Usage:  scripts/binary-loads.sh <file>
#  Used by both C++ applets' verify.sh, build-applet.sh, ci-build.sh and the
#  greeter scripts.
# ───────────────────────────────────────────────────────────────────
[ -f "${1:-}" ] || { echo "no such file: ${1:-}"; exit 1; }
problems="$(ldd -r "$1" 2>&1 | grep -E 'not found|undefined symbol')"
[ -z "$problems" ] && exit 0
echo "$problems"
exit 1
