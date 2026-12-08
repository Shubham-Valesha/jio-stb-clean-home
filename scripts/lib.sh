#!/usr/bin/env bash
# Shared helpers. Sourced by the other scripts; not meant to be run directly.
# shellcheck shell=bash

set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
GUIDE_DIR="$REPO_ROOT/vendor/STB-Comprehensive-Guide/Enable DeveloperOptions"
COMPOSE_FILE="$GUIDE_DIR/tls/docker-compose.yml"
LAUNCHER_DIR="$REPO_ROOT/vendor/STB-Comprehensive-Guide/Custom Launcher"
STATE_DIR="$REPO_ROOT/.state"
NBI_URL="${NBI_URL:-http://127.0.0.1:7557}"
STB_IP="${STB_IP:-192.168.10.2}"
LAPTOP_IP="192.168.10.1"
DIRECT_CON="jio-stb-direct"

info()  { printf '\033[1;36m==>\033[0m %s\n' "$*"; }
ok()    { printf '\033[1;32m  ok\033[0m %s\n' "$*"; }
warn()  { printf '\033[1;33m  !!\033[0m %s\n' "$*" >&2; }
die()   { printf '\033[1;31m  xx\033[0m %s\n' "$*" >&2; exit 1; }

require_root() {
  [ "$(id -u)" -eq 0 ] || die "This step needs root. Run it with:  sudo bash $0 $*"
}

require_cmd() {
  command -v "$1" >/dev/null 2>&1 || die "Missing '$1'. Install it first, then retry."
}

# First wired Ethernet interface reported by NetworkManager (falls back to sysfs).
wired_iface() {
  local i
  if command -v nmcli >/dev/null 2>&1; then
    for i in $(nmcli -t -f DEVICE,TYPE device status 2>/dev/null | awk -F: '$2=="ethernet"{print $1}'); do
      printf '%s\n' "$i"; return 0
    done
  fi
  for i in /sys/class/net/*; do
    [ -e "$i/device" ] || continue
    [ "$(cat "$i/type" 2>/dev/null)" = "1" ] || continue
    basename "$i"; return 0
  done
  return 1
}

# Name of the NetworkManager profile currently bound to an interface (may be empty).
active_conn_for() {
  local iface="$1"
  nmcli -t -f GENERAL.CONNECTION device show "$iface" 2>/dev/null | cut -d: -f2-
}

has_address() {
  local iface="$1" addr="$2"
  ip -4 addr show "$iface" 2>/dev/null | grep -q "inet ${addr}/"
}

# True when the interface currently carries the default route (i.e. it is our internet).
carries_default_route() {
  local iface="$1"
  ip route show default 2>/dev/null | grep -q "dev ${iface}\b"
}

# Print the leading comment block of a script as its help text.
usage_block() {
  awk 'NR>1 && /^#/ { sub(/^# ?/, ""); print; next } NR>1 { exit }' "$1"
}

# Pick a Python that can actually import pycryptodome. Users with mise, pyenv or
# asdf often have a `python3` shim that cannot see the system packages.
py_bin() {
  if /usr/bin/python3 -c 'import Crypto.Cipher.AES' >/dev/null 2>&1; then
    printf '/usr/bin/python3\n'
  elif python3 -c 'import Crypto.Cipher.AES' >/dev/null 2>&1; then
    printf 'python3\n'
  elif [ -x /usr/bin/python3 ]; then
    printf '/usr/bin/python3\n'
  else
    printf 'python3\n'
  fi
}

docker_cmd() {
  if docker info >/dev/null 2>&1; then
    printf 'docker\n'
  else
    printf 'sudo docker\n'
  fi
}

# adb may keep a stale "offline" transport for an address we already know.
adb_connect() {
  local target="$1"
  adb disconnect "$target" >/dev/null 2>&1 || true
  adb connect "$target" >/dev/null 2>&1 || true
  sleep 1
  adb devices -l | awk -v t="$target" '$1==t {print $2}'
}

wait_for_port() {
  local host="$1" port="$2" timeout="${3:-300}" i=0
  while [ "$i" -lt "$timeout" ]; do
    if timeout 1 bash -c "cat < /dev/null > /dev/tcp/$host/$port" 2>/dev/null; then
      return 0
    fi
    i=$((i + 1))
    sleep 1
  done
  return 1
}
