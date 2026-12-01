#!/bin/bash
# ───────────────────────────────────────────────────────────────────
#  install-translations.sh — the applets' translations (po/<lang>/*.po)
#
#  Compiles each catalogue into ~/.local/share/locale/<lang>/LC_MESSAGES/,
#  where KDE's i18n looks after the system locale directories. The next
#  plasmashell start picks them up.
# ───────────────────────────────────────────────────────────────────
# shellcheck source=scripts/install-lib.sh
source "$(dirname "$0")/install-lib.sh"

command -v msgfmt &>/dev/null || { warn "msgfmt (gettext) not found — translations skipped."; exit 0; }

LOCALE_DIR="$HOME/.local/share/locale"
count=0
for po in "$SRC_DIR"/po/*/*.po; do
    [ -f "$po" ] || continue
    lang="$(basename "$(dirname "$po")")"
    ensure_dir "$LOCALE_DIR/$lang/LC_MESSAGES"
    msgfmt -o "$LOCALE_DIR/$lang/LC_MESSAGES/$(basename "$po" .po).mo" "$po"
    count=$((count + 1))
done
info "Translations installed ($count catalogues). They apply from the next Plasma Shell start."
