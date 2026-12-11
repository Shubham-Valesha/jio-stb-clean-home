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
  TARGET="$(discover_adb_target)"
fi
TARGET="$(resolve_adb_target "$TARGET")"

APK="$LAUNCHER_DIR/app-release.apk"
[ -f "$APK" ] || die "Launcher APK missing at: $APK"

info "Installing CleanYourTV"
if box_shell "$TARGET" pm path com.gathin.tvhome >/dev/null 2>&1; then
  ok "Already installed"
else
  adb -s "$TARGET" install -r "$APK" >/dev/null
  ok "Installed"
fi

info "Making it the home screen"
box_shell "$TARGET" 'pm enable com.gathin.tvhome' >/dev/null 2>&1 || true
box_shell "$TARGET" 'cmd package set-home-activity --user 0 com.gathin.tvhome/.MainActivity' >/dev/null 2>&1 || true

# Bind the Home key guard and the clock screensaver.
box_shell "$TARGET" 'settings put secure enabled_accessibility_services com.gathin.tvhome/.HomeKeyService' >/dev/null 2>&1 || true
box_shell "$TARGET" 'settings put secure accessibility_enabled 1' >/dev/null 2>&1 || true
box_shell "$TARGET" 'settings put secure screensaver_components com.gathin.tvhome/.ClockDream' >/dev/null 2>&1 || true
box_shell "$TARGET" 'settings put secure screensaver_enabled 1' >/dev/null 2>&1 || true

info "Removing the stock Jio launcher for this user (reversible)"
box_shell "$TARGET" 'pm uninstall --user 0 com.iwedia.ui.rjio.launcher.reliance' >/dev/null 2>&1 || true

box_shell "$TARGET" 'am force-stop com.gathin.tvhome; input keyevent KEYCODE_HOME' >/dev/null 2>&1 || true

HOME_ACTIVITY="$(box_shell "$TARGET" 'cmd package resolve-activity --brief -a android.intent.action.MAIN -c android.intent.category.HOME' 2>/dev/null | tail -1 | tr -d '\r')"
ok "Home is now: $HOME_ACTIVITY"
echo
echo "  Restore the stock launcher with:  bash scripts/jio-restore-home.sh $TARGET"
