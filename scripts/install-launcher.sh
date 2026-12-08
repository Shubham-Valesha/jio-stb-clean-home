#!/usr/bin/env bash
# Install CleanYourTV and make it the home screen.
#
#   bash scripts/install-launcher.sh [ip:5555]
#
# Removes the ad-filled Jio launcher for the current user (reversible) and
# binds the Home key so it cannot come back to the foreground.
set -euo pipefail
source "$(dirname "$0")/lib.sh"

TARGET=""
for a in "$@"; do
  case "$a" in
    -h|--help) usage_block "$0"; exit 0 ;;
    --strict|-*) ;;
    *) TARGET="$a" ;;
  esac
done
if [ -z "$TARGET" ]; then
  TARGET="$(adb mdns services 2>/dev/null | awk '/_adb\._tcp/ {print $3; exit}' || true)"
fi
[ -n "$TARGET" ] || die "Box not found. Pass its address: $0 192.168.10.2:5555"
adb connect "$TARGET" >/dev/null 2>&1 || true
[ "$(adb_connect "$TARGET" || true)" = "device" ] || die "ADB is not connected to $TARGET"

APK="$LAUNCHER_DIR/app-release.apk"
[ -f "$APK" ] || die "Launcher APK missing at: $APK"

info "Installing CleanYourTV"
if adb -s "$TARGET" shell pm path com.gathin.tvhome >/dev/null 2>&1; then
  ok "Already installed"
else
  adb -s "$TARGET" install -r "$APK" >/dev/null
  ok "Installed"
fi

info "Making it the home screen"
adb -s "$TARGET" shell 'pm enable com.gathin.tvhome' >/dev/null 2>&1 || true
adb -s "$TARGET" shell 'cmd package set-home-activity --user 0 com.gathin.tvhome/.MainActivity' >/dev/null 2>&1 || true

# Bind the Home key guard and the clock screensaver.
adb -s "$TARGET" shell 'settings put secure enabled_accessibility_services com.gathin.tvhome/.HomeKeyService' >/dev/null 2>&1 || true
adb -s "$TARGET" shell 'settings put secure accessibility_enabled 1' >/dev/null 2>&1 || true
adb -s "$TARGET" shell 'settings put secure screensaver_components com.gathin.tvhome/.ClockDream' >/dev/null 2>&1 || true
adb -s "$TARGET" shell 'settings put secure screensaver_enabled 1' >/dev/null 2>&1 || true

info "Removing the stock Jio launcher for this user (reversible)"
adb -s "$TARGET" shell 'pm uninstall --user 0 com.iwedia.ui.rjio.launcher.reliance' >/dev/null 2>&1 || true

adb -s "$TARGET" shell 'am force-stop com.gathin.tvhome; input keyevent KEYCODE_HOME' >/dev/null 2>&1 || true

HOME_ACTIVITY="$(adb -s "$TARGET" shell 'cmd package resolve-activity --brief -a android.intent.action.MAIN -c android.intent.category.HOME' 2>/dev/null | tail -1 | tr -d '\r')"
ok "Home is now: $HOME_ACTIVITY"
echo
echo "  Restore the stock launcher with:  bash scripts/jio-restore-home.sh $TARGET"
