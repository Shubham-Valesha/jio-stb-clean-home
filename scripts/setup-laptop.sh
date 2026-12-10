#!/usr/bin/env bash
# One-time laptop preparation for the Jio STB unlock.
#
#   sudo bash scripts/setup-laptop.sh
#
# Installs the few tools we need, starts Docker, opens the firewall on the
# *direct* cable only, and gives that cable the fixed lab address 192.168.10.1.
# Nothing here touches your normal Wi-Fi or your router.
set -euo pipefail
source "$(dirname "$0")/lib.sh"
require_root

# macOS uses Homebrew + Docker Desktop/colima + networksetup, a different
# enough world to live in its own helper file.
if is_macos; then
  mac_setup
  exit $?
fi

# The whole direct-link setup is NetworkManager-based. Fail early with a
# readable message instead of dying inside `nmcli connection add`.
command -v nmcli >/dev/null 2>&1 \
  || die "NetworkManager (nmcli) is required for the direct cable. Install and enable NetworkManager, then re-run."

install_pkgs() {
  if command -v pacman >/dev/null 2>&1; then
    pacman -S --needed --noconfirm "$@"
  elif command -v apt-get >/dev/null 2>&1; then
    apt-get update -qq
    DEBIAN_FRONTEND=noninteractive apt-get install -y "$@"
  elif command -v dnf >/dev/null 2>&1; then
    dnf install -y "$@"
  elif command -v zypper >/dev/null 2>&1; then
    zypper --non-interactive install "$@"
  else
    warn "Unknown package manager. Install these yourself: $*"
    return 1
  fi
}

# Package names differ per distro. Try each candidate on its own and stop at the
# first that exists: `pacman -S android-tools adb` would fail entirely because
# Arch has no `adb` package, and Debian has no `android-tools`.
install_one_of() {
  local p
  for p in "$@"; do
    if install_pkgs "$p" >/dev/null 2>&1; then
      ok "installed $p"
      return 0
    fi
  done
  return 1
}

info "Finding the wired Ethernet interface"
IFACE="${IFACE:-}"
if [ -z "$IFACE" ]; then
  IFACE="$(wired_iface)" || die "No wired Ethernet interface found. Plug in a USB/ethernet adapter or set IFACE=enpXsY."
fi
ok "Interface: $IFACE"

info "Checking dependencies"
PY="$(py_bin)"
need=()
command -v docker >/dev/null 2>&1 || need+=(docker)
docker compose version >/dev/null 2>&1 || need+=(docker-compose-plugin)
command -v adb >/dev/null 2>&1 || need+=(adb)
command -v curl >/dev/null 2>&1 || need+=(curl)
"$PY" -c 'import Crypto.Cipher.AES' >/dev/null 2>&1 || need+=(python3-pycryptodome)

if [ "${#need[@]}" -gt 0 ]; then
  info "Installing: ${need[*]}"
  # Package names differ per distro; try the common ones. Docker first because
  # `docker compose` needs the daemon, and `docker.io` is the engine on
  # Debian/Ubuntu while `docker` is the engine on Arch/Fedora/openSUSE.
  for p in "${need[@]}"; do
    case "$p" in
      docker)                install_one_of docker.io docker-ce moby-engine docker || true ;;
      docker-compose-plugin) install_one_of docker-compose-plugin docker-compose-v2 docker-compose || true ;;
      adb)                   install_one_of android-tools adb || true ;;
      curl)                  install_one_of curl || true ;;
      python3-pycryptodome)  install_one_of python-pycryptodome python3-pycryptodome || true ;;
    esac
  done
else
  ok "Docker, docker compose, adb and pycryptodome are present"
fi

python3 -c 'import Crypto.Cipher.AES' >/dev/null 2>&1 \
  || "$PY" -c 'import Crypto.Cipher.AES' >/dev/null 2>&1 \
  || die "pycryptodome still missing. Install 'python-pycryptodome' (Arch) or 'python3-pycryptodome' (Debian/Fedora)."
command -v adb >/dev/null 2>&1 || die "adb still missing. Install android-tools / adb."
command -v curl >/dev/null 2>&1 || die "curl is still missing. Install the 'curl' package."
docker compose version >/dev/null 2>&1 || die "Docker Compose v2 is missing ('docker compose' does not work). Install docker-compose-plugin (Arch/Fedora) or docker-compose-v2 (Debian/Ubuntu), then re-run."

info "Enabling Docker"
systemctl enable --now docker
if [ -n "${SUDO_USER:-}" ] && [ "$SUDO_USER" != "root" ]; then
  usermod -aG docker "$SUDO_USER"
  ok "Added $SUDO_USER to the docker group (log out/in, or run 'newgrp docker')"
fi

info "Pulling the local ACS images (needs internet)"
if carries_default_route "$IFACE"; then
  warn "This wired port is currently your internet uplink."
  warn "Images are pulled now, before the port is switched to the lab address."
fi
compose_run -f "$COMPOSE_FILE" pull

info "Opening the firewall on $IFACE only"
if command -v ufw >/dev/null 2>&1 && ufw status 2>/dev/null | grep "Status: active" >/dev/null; then
  ufw allow in on "$IFACE" comment 'Jio STB unlock' >/dev/null
  ok "ufw: allow in on $IFACE"
else
  ok "ufw is not active - nothing to open"
fi

info "Creating the direct-link profile '$DIRECT_CON' (192.168.10.1/24)"
mkdir -p "$STATE_DIR"
active_conn_for "$IFACE" > "$STATE_DIR/previous-conn" || true

if nmcli -t -f NAME connection show | grep -xF "$DIRECT_CON" >/dev/null; then
  nmcli connection modify "$DIRECT_CON" \
    ifname "$IFACE" ipv4.method manual ipv4.addresses "$LAPTOP_IP/24" \
    ipv4.never-default yes ipv4.dns "" ipv6.method disabled \
    connection.autoconnect no
else
  nmcli connection add type ethernet ifname "$IFACE" con-name "$DIRECT_CON" \
    ipv4.method manual ipv4.addresses "$LAPTOP_IP/24" \
    ipv4.never-default yes ipv4.dns "" ipv6.method disabled \
    connection.autoconnect no >/dev/null
fi
nmcli connection up "$DIRECT_CON" >/dev/null 2>&1 || true

has_address "$IFACE" "$LAPTOP_IP" \
  || die "Could not put $LAPTOP_IP on $IFACE. Is the cable plugged in?"

own_state_for_user
ok "$IFACE is now $LAPTOP_IP/24 (this is a lab address, not your router's)"
echo
echo "Next:  sudo bash scripts/start-acs.sh"
