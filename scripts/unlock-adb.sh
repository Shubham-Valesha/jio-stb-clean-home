#!/usr/bin/env bash
# Queue the ADB-enable task and wait for the box to pick it up.
#
#   bash scripts/unlock-adb.sh [--device DEVICE_ID] [--stb-ip 192.168.10.2] [--wait 360]
#
# Run this while the box is on the direct cable and the ACS stack is up.
# It queues ONE task (USBDebugging=true), clears anything that could fault
# ahead of it, restarts the ACS, then asks you to cold-boot the box.
set -euo pipefail
source "$(dirname "$0")/lib.sh"

DEVICE=""
WAIT=360
while [ $# -gt 0 ]; do
  case "$1" in
    --device) DEVICE="$2"; shift 2 ;;
    --stb-ip) STB_IP="$2"; shift 2 ;;
    --wait)   WAIT="$2"; shift 2 ;;
    -h|--help)
      usage_block "$0"; exit 0 ;;
    *) die "Unknown argument: $1" ;;
  esac
done
TARGET="$STB_IP:5555"

require_cmd curl
require_cmd adb
ACS="$REPO_ROOT/scripts/acs.py"
PY="$(py_bin)"
"$PY" -c 'import urllib.request' 2>/dev/null \
  || die "No usable Python 3 found. Install python3 and retry."

curl -s -o /dev/null --max-time 3 "$NBI_URL/devices/" \
  || die "GenieACS is not reachable at $NBI_URL. Start it with: sudo bash scripts/start-acs.sh"

if [ -z "$DEVICE" ]; then
  info "Waiting for the box to check in (up to 2 min)"
  echo "  If it is already on, power-cycle it: unplug the power plug, wait 5 s, plug it back in."
  DEVICE="$("$PY" "$ACS" wait --url "$NBI_URL" --timeout 120)" \
    || die "No box checked in. Is the stack running and the cable in the LAN port?"
fi
info "Box: $DEVICE"

info "Clearing queued tasks that could fault ahead of ours"
"$PY" "$ACS" clear --url "$NBI_URL" --device "$DEVICE"

info "Queuing Device.JioSTB.USB.USBDebugging=true"
"$PY" "$ACS" queue --url "$NBI_URL" --device "$DEVICE"

info "Restarting the ACS so it reloads the task queue"
read -r -a DOCKER <<<"$(docker_cmd)"
"${DOCKER[@]}" restart genieacs >/dev/null
sleep 6

if wait_for_port "$STB_IP" 5555 2; then
  ok "ADB is already open"
else
  echo
  echo "  ------------------------------------------------------------------"
  echo "   COLD-BOOT THE BOX NOW"
  echo "   Unplug the 12 V power plug (not standby), wait 5 seconds,"
  echo "   plug it back in. The task is applied during boot."
  echo "  ------------------------------------------------------------------"
  echo
  info "Waiting up to ${WAIT}s for ADB on $TARGET ..."
  if ! wait_for_port "$STB_IP" 5555 "$WAIT"; then
    die "ADB did not open. See README.md#troubleshooting (the box may have missed the Inform)."
  fi
  ok "Port 5555 is open"
fi

info "Connecting"
state="$(adb_connect "$TARGET" || true)"
if [ "$state" != "device" ]; then
  echo
  echo "  A dialog should be on the TV: 'Allow USB debugging?'"
  echo "  Tick 'Always allow' and press Allow with the remote."
  echo
  for _ in $(seq 1 60); do
    sleep 2
    state="$(adb_connect "$TARGET" || true)"
    [ "$state" = "device" ] && break
  done
fi
[ "$state" = "device" ] || die "Still '$state'. Re-run: adb kill-server && adb connect $TARGET"

MODEL="$(adb -s "$TARGET" shell getprop ro.product.model 2>/dev/null | tr -d '\r')"
BUILD="$(adb -s "$TARGET" shell getprop ro.build.display.id 2>/dev/null | tr -d '\r')"
ok "ADB connected: $MODEL ($BUILD)"

echo
echo "Next:  bash scripts/jio-clean-home.sh $TARGET"
