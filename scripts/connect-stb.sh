#!/usr/bin/env bash
# Find the box on the LAN over mDNS and connect ADB. No root needed.
#
#   bash scripts/connect-stb.sh
set -euo pipefail
source "$(dirname "$0")/lib.sh"

require_cmd adb

target="$(adb mdns services 2>/dev/null | awk '/_adb\._tcp/ {print $3; exit}' || true)"
if [ -z "$target" ]; then
  die "Box not found over mDNS.
  - Is it powered on and on the same network as this laptop?
  - Try: adb kill-server && adb start-server
  - Or pass the address directly: adb connect <ip>:5555"
fi

info "Found $target"
state="$(adb_connect "$target" || true)"
[ "$state" = "device" ] || die "Connected but state is '$state'. Accept the prompt on the TV, then retry."
adb devices -l
