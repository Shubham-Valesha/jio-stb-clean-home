#!/usr/bin/env bash
# Undo everything: stock launcher back, all packages re-enabled, OTA unfrozen.
#
#   bash scripts/jio-restore-home.sh [ip:5555]
set -euo pipefail
source "$(dirname "$0")/lib.sh"

TARGET="${1:-}"
TARGET="$(resolve_adb_target "$TARGET")"

info "Restoring the stock Jio launcher"
box_shell "$TARGET" 'cmd package install-existing com.iwedia.ui.rjio.launcher.reliance' >/dev/null 2>&1 || true
box_shell "$TARGET" 'pm enable com.iwedia.ui.rjio.launcher.reliance' >/dev/null 2>&1 || true

info "Re-enabling packages"
# restore re-enables everything the manifest knows about, strict included.
PKGS="$(pkg_list core) $(pkg_list strict)"
for p in $PKGS; do
  box_shell "$TARGET" "pm enable $p" >/dev/null 2>&1 || true
done

box_shell "$TARGET" 'settings put global ota_disable_automatic_update 0' >/dev/null 2>&1 || true
box_shell "$TARGET" 'settings put secure enabled_accessibility_services null; settings put secure accessibility_enabled 0' >/dev/null 2>&1 || true
box_shell "$TARGET" 'settings put secure screensaver_components null; settings put secure screensaver_enabled 0' >/dev/null 2>&1 || true
box_shell "$TARGET" 'cmd package set-home-activity --user 0 com.iwedia.ui.rjio.launcher.reliance/com.iwedia.ui.rjio.launcher.ui.intro.IntroActivity' >/dev/null 2>&1 || true
box_shell "$TARGET" 'am start -W -a android.intent.action.MAIN -c android.intent.category.HOME' >/dev/null 2>&1 || true

ok "Stock launcher restored and packages re-enabled"
echo "  CleanYourTV is still installed. Remove it with:"
echo "    adb -s $TARGET uninstall com.gathin.tvhome"
