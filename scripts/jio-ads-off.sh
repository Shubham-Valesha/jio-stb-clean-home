#!/usr/bin/env bash
# Disable Jio's ad, telemetry, promo and OTA services. Idempotent and reversible.
#
#   bash scripts/jio-ads-off.sh [ip:5555] [--strict]
#
# Default  : removes ads/telemetry/OTA only. Every app you can open still opens.
# --strict : also disables Jio Store and the Jio promo apps (games, news, cloud PC).
set -euo pipefail
source "$(dirname "$0")/lib.sh"

STRICT=0
TARGET=""
for a in "$@"; do
  case "$a" in
    --strict) STRICT=1 ;;
    -h|--help) usage_block "$0"; exit 0 ;;
    *) TARGET="$a" ;;
  esac
done

if [ -z "$TARGET" ]; then
  TARGET="$(adb mdns services 2>/dev/null | awk '/_adb\._tcp/ {print $3; exit}' || true)"
fi
[ -n "$TARGET" ] || die "Box not found. Pass its address: $0 192.168.10.2:5555"
adb connect "$TARGET" >/dev/null 2>&1 || true
[ "$(adb_connect "$TARGET" || true)" = "device" ] || die "ADB is not connected to $TARGET"

info "Applying ad/telemetry/OTA lockdown on $TARGET"

# Advertising, analytics, telemetry, remote diagnostics and OTA.
CORE="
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
"

# Optional: Jio Store + promo apps. Not needed to kill ads, but removes clutter.
STRICT_PKGS="
com.jio.store
com.jio.media.jionewsstb
com.jio.jiocloudpc
com.jiostb.jiogames
com.aksys.jiogamepad
"

PKGS="$CORE"
if [ "$STRICT" -eq 1 ]; then
  PKGS="$CORE $STRICT_PKGS"
fi

n=0
for p in $PKGS; do
  if adb -s "$TARGET" shell "pm disable-user --user 0 $p" >/dev/null 2>&1; then
    n=$((n + 1))
  fi
  adb -s "$TARGET" shell "am force-stop $p" >/dev/null 2>&1 || true
done
adb -s "$TARGET" shell 'settings put global ota_disable_automatic_update 1' >/dev/null 2>&1 || true

ok "Disabled $n package(s); automatic OTA updates off"
if [ "$STRICT" -eq 1 ]; then
  ok "Strict mode: Jio Store and promo apps disabled"
fi
echo
echo "  Restore everything with:  bash scripts/jio-restore-home.sh $TARGET"
