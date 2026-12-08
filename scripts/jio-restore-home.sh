#!/usr/bin/env bash
# Undo everything: stock launcher back, all packages re-enabled, OTA unfrozen.
#
#   bash scripts/jio-restore-home.sh [ip:5555]
set -euo pipefail
source "$(dirname "$0")/lib.sh"

TARGET="${1:-}"
if [ -z "$TARGET" ]; then
  TARGET="$(adb mdns services 2>/dev/null | awk '/_adb\._tcp/ {print $3; exit}' || true)"
fi
[ -n "$TARGET" ] || die "Box not found. Pass its address: $0 192.168.10.2:5555"
adb connect "$TARGET" >/dev/null 2>&1 || true
[ "$(adb_connect "$TARGET" || true)" = "device" ] || die "ADB is not connected to $TARGET"

info "Restoring the stock Jio launcher"
adb -s "$TARGET" shell 'cmd package install-existing com.iwedia.ui.rjio.launcher.reliance' >/dev/null 2>&1 || true
adb -s "$TARGET" shell 'pm enable com.iwedia.ui.rjio.launcher.reliance' >/dev/null 2>&1 || true

info "Re-enabling packages"
PKGS="
com.jio.stbadservice
com.jio.bioscopecontentservice
com.jio.systemstats
com.rjil.podlogservice
com.jio.adc.aka
com.jio.adc.embedded
com.jio.backgroundscheduler
com.jio.stb.remotediagnose
com.jio.stb.bot
com.jio.screensaver
com.jio.httpupdate
com.jio.usbupdate
com.jio.store
com.jio.media.jionewsstb
com.jio.jiocloudpc
com.jiostb.jiogames
com.aksys.jiogamepad
"
for p in $PKGS; do
  adb -s "$TARGET" shell "pm enable $p" >/dev/null 2>&1 || true
done

adb -s "$TARGET" shell 'settings put global ota_disable_automatic_update 0' >/dev/null 2>&1 || true
adb -s "$TARGET" shell 'settings put secure enabled_accessibility_services null; settings put secure accessibility_enabled 0' >/dev/null 2>&1 || true
adb -s "$TARGET" shell 'settings put secure screensaver_components null; settings put secure screensaver_enabled 0' >/dev/null 2>&1 || true
adb -s "$TARGET" shell 'cmd package set-home-activity --user 0 com.iwedia.ui.rjio.launcher.reliance/com.iwedia.ui.rjio.launcher.ui.intro.IntroActivity' >/dev/null 2>&1 || true
adb -s "$TARGET" shell 'am start -W -a android.intent.action.MAIN -c android.intent.category.HOME' >/dev/null 2>&1 || true

ok "Stock launcher restored and packages re-enabled"
echo "  CleanYourTV is still installed. Remove it with:"
echo "    adb -s $TARGET uninstall com.gathin.tvhome"
