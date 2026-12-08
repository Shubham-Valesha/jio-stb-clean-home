#!/usr/bin/env bash
# Read-only health check for the whole unlock chain. Safe to run any time.
#
#   bash scripts/doctor.sh
#
# Prints PASS / WARN / FAIL for each piece and tells you the next command.
set -uo pipefail
source "$(dirname "$0")/lib.sh"
set +e

PASS=0; WARN=0; FAIL=0
pass() { printf '  \033[1;32mPASS\033[0m  %s\n' "$*"; PASS=$((PASS + 1)); }
warn() { printf '  \033[1;33mWARN\033[0m  %s\n' "$*"; WARN=$((WARN + 1)); }
fail() { printf '  \033[1;31mFAIL\033[0m  %s\n' "$*"; FAIL=$((FAIL + 1)); }

echo
echo "Jio STB doctor"
echo "=============="

echo
echo "Tools"
for c in docker adb python3 curl nmcli; do
  if command -v "$c" >/dev/null 2>&1; then pass "$c"; else fail "$c missing"; fi
done
if docker compose version >/dev/null 2>&1; then pass "docker compose"; else fail "docker compose plugin missing"; fi
PY="$(py_bin)"
if "$PY" -c 'import Crypto.Cipher.AES' >/dev/null 2>&1; then
  pass "pycryptodome ($PY)"
else
  fail "pycryptodome missing for $PY"
fi

echo
echo "Docker"
if docker info >/dev/null 2>&1; then
  pass "daemon reachable"
  for name in genieacs genieacs-mongo; do
    if docker ps --format '{{.Names}}' 2>/dev/null | grep -qx "$name"; then
      pass "container $name running"
    else
      warn "container $name not running"
    fi
  done
else
  warn "daemon not reachable without sudo (or Docker is stopped)"
fi

echo
echo "Direct cable"
IFACE="${IFACE:-$(wired_iface)}"
if [ -n "$IFACE" ]; then
  pass "wired interface $IFACE"
  if has_address "$IFACE" "$LAPTOP_IP"; then
    pass "$LAPTOP_IP/24 on $IFACE"
  else
    warn "$IFACE does not have $LAPTOP_IP/24 (run setup-laptop.sh)"
  fi
  if carries_default_route "$IFACE"; then
    warn "$IFACE carries your default route - run the image pull before switching"
  fi
else
  fail "no wired Ethernet interface"
fi

if nmcli -t -f NAME connection show 2>/dev/null | grep -qxF "$DIRECT_CON"; then
  pass "profile $DIRECT_CON exists"
else
  warn "profile $DIRECT_CON missing (run setup-laptop.sh)"
fi

if command -v ufw >/dev/null 2>&1 && ufw status 2>/dev/null | grep -q "Status: active"; then
  if [ -n "$IFACE" ] && ufw status 2>/dev/null | grep -q "on $IFACE"; then
    pass "ufw allows $IFACE"
  else
    warn "ufw is active and has no rule for $IFACE"
  fi
else
  pass "ufw inactive or not installed"
fi

echo
echo "Local server"
if curl -s -o /dev/null --max-time 2 -w '' "$NBI_URL/devices/" 2>/dev/null; then
  pass "NBI reachable at $NBI_URL"
else
  warn "NBI not reachable (run start-acs.sh)"
fi
if ss -ltn 2>/dev/null | grep -q ':8443'; then pass "TLS front-end on :8443"; else warn "TLS front-end not listening"; fi
if ss -lun 2>/dev/null | grep -q ':67 '; then pass "DHCP on :67"; else warn "DHCP helper not listening"; fi
if pgrep -f eth_server.py >/dev/null 2>&1; then pass "eth_server.py running"; else warn "eth_server.py not running"; fi

echo
echo "Box"
if ping -c 1 -W 1 "$STB_IP" >/dev/null 2>&1; then
  pass "$STB_IP answers ping"
  if wait_for_port "$STB_IP" 5555 1; then
    pass "ADB port 5555 open"
  else
    warn "ADB port 5555 closed (run unlock-adb.sh)"
  fi
else
  warn "$STB_IP not reachable (cable plugged in? box power-cycled?)"
fi

if command -v adb >/dev/null 2>&1; then
  if adb devices 2>/dev/null | grep -q "device$"; then
    pass "adb has an authorised device"
  else
    warn "adb has no authorised device"
  fi
fi

echo
echo "----------------------------------------------"
printf '  %d pass, %d warn, %d fail\n' "$PASS" "$WARN" "$FAIL"
echo

echo "Next step"
if ! command -v docker >/dev/null 2>&1 || ! command -v adb >/dev/null 2>&1; then
  echo "  sudo bash scripts/setup-laptop.sh"
elif ! has_address "${IFACE:-none}" "$LAPTOP_IP"; then
  echo "  sudo bash scripts/setup-laptop.sh"
elif ! curl -s -o /dev/null --max-time 2 "$NBI_URL/devices/" 2>/dev/null; then
  echo "  sudo bash scripts/start-acs.sh"
elif ! ping -c 1 -W 1 "$STB_IP" >/dev/null 2>&1; then
  echo "  plug the cable into the box's LAN port, then power-cycle the box"
elif ! wait_for_port "$STB_IP" 5555 1; then
  echo "  bash scripts/unlock-adb.sh"
elif adb devices 2>/dev/null | grep -q "device$"; then
  echo "  bash scripts/jio-clean-home.sh $STB_IP:5555"
else
  echo "  adb connect $STB_IP:5555   (accept the prompt on the TV)"
fi
echo

[ "$FAIL" -eq 0 ] && exit 0 || exit 1
