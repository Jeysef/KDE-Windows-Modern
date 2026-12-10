#!/bin/bash
# ───────────────────────────────────────────────────────────────────
#  po/extract.sh — extract the translatable strings of each applet
#  into po/<domain>.pot, then refresh every po/<lang>/<domain>.po.
#
#  The domain is the one Plasma looks up for the applet:
#  plasma_applet_<KPlugin.Id> (C++ applets: their TRANSLATION_DOMAIN).
# ───────────────────────────────────────────────────────────────────
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
PO="$ROOT/po"

# Quoted: the commas belong to xgettext's keyword specs (argument numbers).
KW=("-ki18n:1" "-ki18nc:1c,2" "-ki18np:1,2" "-ki18ncp:1c,2,3"
    "-kxi18n:1" "-kxi18nc:1c,2" "-kxi18np:1,2" "-kxi18ncp:1c,2,3"
    "-kkli18n:1" "-kkli18nc:1c,2" "-kQT_TR_NOOP:1" "-kI18N_NOOP:1")

# applet directory → translation domain
declare -A DOM=(
    [org.kde.windowsmodern.digitalclock]=plasma_applet_org.kde.windowsmodern.digitalclock
    [org.kde.windowsmodern.search]=plasma_applet_org.kde.windowsmodern.search
    [org.kde.windowsmodern.startmenu]=plasma_applet_org.kde.windowsmodern.startmenu
    [org.kde.windowsmodern.taskview]=plasma_applet_org.kde.windowsmodern.taskview
    [org.kde.windowsmodern.systemtray]=plasma_applet_org.kde.windowsmodern.systemtray
    [org.kde.windowsmodern.icontasks]=plasma_applet_org.kde.plasma.icontasks
)

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

for applet in "${!DOM[@]}"; do
    dir="$ROOT/plasma/applets/$applet"
    domain="${DOM[$applet]}"
    parts=()
    # Build folders hold copies of the QML: leave them out.
    mapfile -t cpp < <(find "$dir" -path "$dir/build*" -prune -o -name '*.cpp' -print | sort)
    mapfile -t qml < <(find "$dir" -path "$dir/build*" -prune -o \( -name '*.qml' -o -name '*.js' \) -print | sort)
    if [ "${#cpp[@]}" -gt 0 ]; then
        xgettext --from-code=UTF-8 -C -k "${KW[@]}" --add-comments=i18n \
            -o "$tmp/$domain.cpp.pot" "${cpp[@]}" 2>/dev/null || true
        [ -f "$tmp/$domain.cpp.pot" ] && parts+=("$tmp/$domain.cpp.pot")
    fi
    if [ "${#qml[@]}" -gt 0 ]; then
        xgettext --from-code=UTF-8 -L JavaScript -k "${KW[@]}" --add-comments=i18n \
            -o "$tmp/$domain.qml.pot" "${qml[@]}" 2>/dev/null || true
        [ -f "$tmp/$domain.qml.pot" ] && parts+=("$tmp/$domain.qml.pot")
    fi
    [ "${#parts[@]}" -gt 0 ] || continue
    msgcat --use-first -o "$PO/$domain.pot" "${parts[@]}"
    # Paths relative to the repository, not to this machine.
    sed -i "s|$ROOT/||g" "$PO/$domain.pot"
    # xgettext guesses printf-style JavaScript formats from "%1d"; KDE's are %1.
    sed -i 's/javascript-format/kde-format/' "$PO/$domain.pot"
    echo "$domain: $(grep -c '^msgid "' "$PO/$domain.pot") strings"

    for lang_dir in "$PO"/*/; do
        po="$lang_dir$domain.po"
        if [ -f "$po" ]; then
            msgmerge -q --update --backup=none "$po" "$PO/$domain.pot"
        fi
    done
done
