#!/usr/bin/env bash
# Unit tests for the macOS network parsers. No Mac, cable or admin needed: a
# stub networksetup feeds the same text a real Mac prints.
#
#   bash scripts/tests/macos-net-test.sh
set -euo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(cd "$HERE/../.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
mkdir -p "$TMP/bin"

cat > "$TMP/bin/uname" <<'EOF'
#!/bin/sh
echo Darwin
EOF

cat > "$TMP/bin/networksetup" <<'EOF'
#!/bin/sh
case "$1" in
  -listallhardwareports)
    cat <<'OUT'
Hardware Port: Bluetooth DUN
Device: Bluetooth-Modem
Ethernet Address: N/A

Hardware Port: Wi-Fi
Device: en0
Ethernet Address: aa:aa:aa:aa:aa:aa

Hardware Port: Thunderbolt Bridge
Device: bridge0
Ethernet Address: bb:bb:bb:bb:bb:bb

Hardware Port: USB 10/100/1000 LAN
Device: en5
Ethernet Address: cc:cc:cc:cc:cc:cc
OUT
    ;;
  -listnetworkserviceorder)
    cat <<'OUT'
An asterisk (*) denotes that a network service is disabled.
(1) Wi-Fi
(Hardware Port: Wi-Fi, Device: en0)

(2) Thunderbolt Bridge
(Hardware Port: Thunderbolt Bridge, Device: bridge0)

(3) *USB 10/100/1000 LAN
(Hardware Port: USB 10/100/1000 LAN, Device: en5)
OUT
    ;;
  *) exit 0 ;;
esac
EOF

chmod +x "$TMP/bin/uname" "$TMP/bin/networksetup"
PATH="$TMP/bin:$PATH"
export PATH

# shellcheck source=../lib.sh
. "$ROOT/scripts/lib.sh"

fail=0
expect() {
  local what="$1" want="$2" got="$3"
  if [ "$want" = "$got" ]; then
    printf '  ok   %s = %s\n' "$what" "$got"
  else
    printf '  FAIL %s: want %q, got %q\n' "$what" "$want" "$got" >&2
    fail=1
  fi
}

expect "platform" "macos" "$PLATFORM"
expect "wired_iface skips Wi-Fi/Bridge/Bluetooth" "en5" "$(mac_wired_iface)"
expect "service for en5" "USB 10/100/1000 LAN" "$(mac_iface_service en5)"
expect "service for en0" "Wi-Fi" "$(mac_iface_service en0)"

if [ "$fail" -ne 0 ]; then
  exit 1
fi
echo "macos net: OK"
