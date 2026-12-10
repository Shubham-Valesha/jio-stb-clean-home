#!/usr/bin/env bash
# macOS-only helpers, sourced by lib.sh on Darwin. Not run directly.
#
# The Linux setup uses NetworkManager; macOS has networksetup, an application
# firewall instead of ufw, and Docker Desktop (or colima) instead of a systemd
# service. Everything else is the same lab link: 192.168.10.1/24 on the cable.
# shellcheck shell=bash

MAC_FIREWALL="/usr/libexec/ApplicationFirewall/socketfilterfw"

# First hardware port that is a real cable, skipping Wi-Fi, tethering and
# bridge ports. networksetup lists one block per port, separated by blank lines.
mac_wired_iface() {
  networksetup -listallhardwareports 2>/dev/null | awk -v RS= '
    /^Hardware Port: / {
      if ($0 ~ /Wi-Fi|AirPort|iPhone|Bluetooth|Bridge/) next
      n = split($0, lines, "\n")
      for (i = 1; i <= n; i++) {
        if (lines[i] ~ /^Device: /) {
          sub(/^Device: /, "", lines[i])
          print lines[i]
          exit
        }
      }
    }'
}

# Map a BSD device (en5) to its networksetup service name ("USB 10/100/1000 LAN").
mac_iface_service() {
  local dev="$1"
  [ -n "$dev" ] || return 1
  networksetup -listnetworkserviceorder 2>/dev/null | awk -v dev="$dev" '
    /^\([^)]*\) / {
      name = $0
      sub(/^\([^)]*\) /, "", name)
      sub(/^\* ?/, "", name)
    }
    /Device: / {
      d = $0
      sub(/.*Device: /, "", d)
      sub(/\).*/, "", d)
      if (d == dev) {
        print name
        exit
      }
    }'
}

mac_firewall_enabled() {
  [ -x "$MAC_FIREWALL" ] \
    && "$MAC_FIREWALL" --getglobalstate 2>/dev/null | grep "enabled" >/dev/null
}

mac_firewall_allows() {
  local app="$1"
  [ -n "$app" ] && [ -x "$MAC_FIREWALL" ] || return 1
  # setup adds the app and unblocks it, so being listed means it is allowed.
  # (`--getappblocked` prints "not blocked" too, so do not grep for "blocked".)
  "$MAC_FIREWALL" --listapps 2>/dev/null | grep -F "$app" >/dev/null
}

# Remember exactly what the cable service looked like, so cleanup can put it
# back: manual vs DHCP, IPv4 address/mask/router, DNS servers and IPv6 mode.
mac_save_network_state() {
  local svc="$1"
  # Re-running setup must not overwrite the *original* snapshot with the lab
  # address; cleanup would then "restore" 192.168.10.1 and never get DHCP back.
  if [ -f "$STATE_DIR/macos-service" ] && [ -f "$STATE_DIR/macos-network-state" ]; then
    return 0
  fi
  mkdir -p "$STATE_DIR"
  printf '%s\n' "$svc" > "$STATE_DIR/macos-service"
  networksetup -getinfo "$svc" > "$STATE_DIR/macos-network-state" 2>/dev/null || true
  networksetup -getdnsservers "$svc" > "$STATE_DIR/macos-dns" 2>/dev/null || true
  networksetup -getnetworkserviceenabled "$svc" \
    > "$STATE_DIR/macos-service-enabled" 2>/dev/null || true
}

mac_restore_network_state() {
  local svc state ip mask router v6 dns en dev="${1:-}"
  svc="$(cat "$STATE_DIR/macos-service" 2>/dev/null || true)"
  state="$STATE_DIR/macos-network-state"
  [ -n "$svc" ] || return 1

  if [ -f "$state" ]; then
    if grep -q '^Manual Configuration' "$state"; then
      ip="$(awk -F': ' '/^IP address: /{print $2; exit}' "$state")"
      mask="$(awk -F': ' '/^Subnet mask: /{print $2; exit}' "$state")"
      router="$(awk -F': ' '/^Router: /{print $2; exit}' "$state")"
      [ "$ip" = "none" ] && ip=""
      [ "$mask" = "none" ] && mask=""
      [ "$router" = "none" ] && router=""
      if [ -n "$ip" ] && [ -n "$mask" ]; then
        if [ -n "$router" ]; then
          networksetup -setmanual "$svc" "$ip" "$mask" "$router" >/dev/null 2>&1 || true
        elif ! networksetup -setmanual "$svc" "$ip" "$mask" 0.0.0.0 >/dev/null 2>&1; then
          if ! networksetup -setmanual "$svc" "$ip" "$mask" "" >/dev/null 2>&1 \
            && [ -n "$dev" ]; then
            ipconfig set "$dev" MANUAL "$ip" "$mask" >/dev/null 2>&1 || true
          fi
        fi
      else
        networksetup -setdhcp "$svc" >/dev/null 2>&1 || true
      fi
    else
      networksetup -setdhcp "$svc" >/dev/null 2>&1 || true
    fi

    dns="$(cat "$STATE_DIR/macos-dns" 2>/dev/null || true)"
    if printf '%s' "$dns" | grep -q "There aren't any DNS Servers"; then
      networksetup -setdnsservers "$svc" Empty >/dev/null 2>&1 || true
    elif [ -n "$dns" ]; then
      # The original list is one server per line. Word splitting is intentional.
      # shellcheck disable=SC2086
      networksetup -setdnsservers "$svc" $dns >/dev/null 2>&1 || true
    fi

    v6="$(awk -F': ' '/^IPv6: /{print $2; exit}' "$state")"
    case "$v6" in
      Off) networksetup -setv6off "$svc" >/dev/null 2>&1 || true ;;
      *)   networksetup -setv6automatic "$svc" >/dev/null 2>&1 || true ;;
    esac
  else
    networksetup -setdhcp "$svc" >/dev/null 2>&1 || true
  fi

  networksetup -setnetworkserviceenabled "$svc" on >/dev/null 2>&1 || true

  # Put a service that was disabled before setup back to disabled.
  en="$(cat "$STATE_DIR/macos-service-enabled" 2>/dev/null || true)"
  case "$en" in
    Off|off) networksetup -setnetworkserviceenabled "$svc" off >/dev/null 2>&1 || true ;;
  esac

  rm -f "$STATE_DIR/macos-service" "$STATE_DIR/macos-network-state" \
    "$STATE_DIR/macos-dns" "$STATE_DIR/macos-service-enabled"
  return 0
}

# Run Homebrew and Docker as the invoking user. Homebrew refuses to run as root,
# and the Docker context lives in that user's home.
mac_user() {
  local u="${SUDO_USER:-${USER:-}}"
  if [ "$(id -u)" -eq 0 ] && [ -n "$u" ] && [ "$u" != "root" ]; then
    sudo -u "$u" -H "$@"
  else
    "$@"
  fi
}

mac_brew_bin() {
  local b dir
  b="$(command -v brew 2>/dev/null || true)"
  [ -n "$b" ] && [ -x "$b" ] && { printf '%s\n' "$b"; return 0; }
  for b in /opt/homebrew/bin/brew /usr/local/bin/brew; do
    [ -x "$b" ] && { printf '%s\n' "$b"; return 0; }
  done
  # A custom prefix recorded by an earlier setup.
  if [ -f "$STATE_DIR/macos-path" ]; then
    dir="$(tr -d '\n' < "$STATE_DIR/macos-path")"
    [ -x "$dir/brew" ] && { printf '%s\n' "$dir/brew"; return 0; }
  fi
  # Last resort: ask the user's login shell, which sees their brew shellenv.
  # Try zsh (the default) and bash, so a custom prefix still works.
  for b in /bin/zsh /bin/bash; do
    [ -x "$b" ] || continue
    if [ "$(id -u)" -eq 0 ] && [ -n "${SUDO_USER:-}" ] && [ "$SUDO_USER" != "root" ]; then
      dir="$(sudo -u "$SUDO_USER" -H "$b" -lc 'command -v brew' 2>/dev/null || true)"
    else
      dir="$("$b" -lc 'command -v brew' 2>/dev/null || true)"
    fi
    [ -n "$dir" ] && [ -x "$dir" ] && { printf '%s\n' "$dir"; return 0; }
  done
  return 1
}

# The GenieACS image is amd64-only. Docker Desktop runs it through Rosetta, but
# a stock colima VM on Apple Silicon needs amd64 binfmt handlers first.
mac_engine_ready() {
  local prefix="$1" ctx
  if [ "$(uname -m)" = "arm64" ]; then
    ctx="$(mac_user "$prefix/bin/docker" context show 2>/dev/null || true)"
    case "$ctx" in
      colima*)
        info "Enabling amd64 emulation inside colima (the ACS image is amd64-only)"
        mac_user "$prefix/bin/docker" run --privileged --rm tonistiigi/binfmt \
          --install amd64 >/dev/null 2>&1 \
          || warn "Could not enable amd64 emulation; if the ACS container will not start, install Docker Desktop."
        ;;
    esac
  fi
  ok "Docker is ready"
  return 0
}

# Start whichever engine is installed and wait until the API answers.
mac_ensure_docker() {
  local prefix="$1" i=0
  docker_daemon_up && { mac_engine_ready "$prefix"; return 0; }

  if [ -d "/Applications/Docker.app" ]; then
    info "Starting Docker Desktop"
    mac_user open -a Docker >/dev/null 2>&1 || true
  elif [ -x "$prefix/bin/colima" ]; then
    info "Starting colima (the first start can take a minute)"
    mac_user "$prefix/bin/colima" start >/dev/null 2>&1 || true
  fi

  while [ "$i" -lt 90 ]; do
    if docker_daemon_up; then
      mac_engine_ready "$prefix"
      return 0
    fi
    i=$((i + 1))
    sleep 2
  done
  return 1
}

mac_setup() {
  local user="${SUDO_USER:-}" brew prefix py iface svc i=0
  local need=()
  local had_default=no

  if [ -z "$user" ] || [ "$user" = "root" ]; then
    die "Run setup with sudo from your normal account: sudo bash scripts/stb.sh setup"
  fi

  brew="$(mac_brew_bin || true)"
  if [ -z "$brew" ]; then
    warn "Homebrew is required to install Docker, adb and Python, and it is missing."
    echo "  Install it once, then re-run setup:"
    echo '    /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"'
    exit 1
  fi
  prefix="$(mac_user "$brew" --prefix)" \
    || die "Homebrew is installed but not working: $brew --prefix failed."
  mac_user mkdir -p "$STATE_DIR"
  printf '%s/bin\n' "$prefix" > "$STATE_DIR/macos-path"
  # A custom prefix is only in the file now; add it to this process too, so the
  # docker calls below do not need a re-run.
  case ":$PATH:" in
    *":$prefix/bin:"*) ;;
    *) PATH="$prefix/bin:$PATH" ;;
  esac
  export PATH
  info "Using Homebrew at $prefix"

  # Find the cable before installing anything or pulling images (both slow).
  iface="${IFACE:-}"
  if [ -z "$iface" ]; then
    iface="$(mac_wired_iface || true)"
  fi
  [ -n "$iface" ] \
    || die "No wired Ethernet interface found. Plug in a USB/Ethernet adapter, or set IFACE=en5."
  svc="$(mac_iface_service "$iface")"
  [ -n "$svc" ] || die "Could not find the macOS network service for $iface. Open System Settings > Network and check it is listed."
  ok "Interface: $iface ($svc)"

  # ---------------------------------------------------------------------
  # Tools
  # ---------------------------------------------------------------------
  [ -x "$prefix/bin/docker" ] || need+=(docker)
  if ! mac_user "$prefix/bin/docker" compose version >/dev/null 2>&1 \
    && [ ! -x "$prefix/bin/docker-compose" ]; then
    need+=(docker-compose)
  fi
  [ -x "$prefix/bin/adb" ] || need+=(android-platform-tools)
  [ -x "$prefix/bin/python3" ] || need+=(python)

  if [ "${#need[@]}" -gt 0 ]; then
    info "Installing: ${need[*]}"
    mac_user "$brew" install "${need[@]}" || die "Homebrew could not install: ${need[*]}"
  else
    ok "Docker CLI, docker compose, adb and python3 are present"
  fi

  for c in docker adb python3; do
    [ -x "$prefix/bin/$c" ] \
      || die "Homebrew did not provide '$c'. Run: brew install $c (adb: android-platform-tools)"
  done
  mac_user "$prefix/bin/docker" compose version >/dev/null 2>&1 \
    || [ -x "$prefix/bin/docker-compose" ] \
    || die "Docker Compose is missing. Run: brew install docker-compose"

  if [ ! -d "/Applications/Docker.app" ] && [ ! -x "$prefix/bin/colima" ]; then
    info "Installing colima (a lightweight Docker engine; Docker Desktop is optional)"
    mac_user "$brew" install colima || die "Could not install colima."
  fi

  # Homebrew Python is PEP 668 managed, so pycryptodome lives in a small venv
  # under .state/. py_bin() finds it automatically.
  mac_user mkdir -p "$STATE_DIR"
  if [ -x "$STATE_DIR/venv/bin/python3" ] \
    && "$STATE_DIR/venv/bin/python3" -c 'import Crypto.Cipher.AES' >/dev/null 2>&1; then
    ok "pycryptodome present in $STATE_DIR/venv"
  else
    info "Creating a Python venv for pycryptodome"
    [ -x "$prefix/bin/python3" ] || die "python3 is still missing. Run: brew install python"
    mac_user "$prefix/bin/python3" -m venv "$STATE_DIR/venv" \
      || die "Could not create $STATE_DIR/venv."
    mac_user "$STATE_DIR/venv/bin/python3" -m pip install --quiet --upgrade pip || true
    mac_user "$STATE_DIR/venv/bin/python3" -m pip install --quiet pycryptodome \
      || die "Could not install pycryptodome into the venv."
  fi
  py="$STATE_DIR/venv/bin/python3"

  # ---------------------------------------------------------------------
  # Docker engine and images
  # ---------------------------------------------------------------------
  mac_ensure_docker "$prefix" \
    || die "Docker is installed but its engine is not running. Open Docker Desktop (or run 'colima start'), then re-run setup."

  info "Pulling the local ACS images (needs internet)"
  compose_run -f "$COMPOSE_FILE" pull \
    || die "Could not pull the ACS images. Connect to Wi-Fi (or another network) and re-run setup."

  # ---------------------------------------------------------------------
  # Firewall: macOS filters by application, not by interface.
  # ---------------------------------------------------------------------
  if mac_firewall_enabled; then
    if mac_firewall_allows "$py"; then
      ok "macOS firewall already allows $py"
    elif "$MAC_FIREWALL" --add "$py" >/dev/null 2>&1 \
      && "$MAC_FIREWALL" --unblockapp "$py" >/dev/null 2>&1; then
      printf '%s\n' "$py" > "$STATE_DIR/macos-firewall-app"
      ok "macOS firewall: allowed incoming connections for $py"
    else
      warn "Could not add $py to the macOS firewall."
      warn "If the box cannot reach the laptop, allow incoming connections for python3 in System Settings > Network > Firewall."
    fi
  else
    ok "macOS firewall is off - nothing to open"
  fi

  # ---------------------------------------------------------------------
  # Direct link
  # ---------------------------------------------------------------------
  if carries_default_route "$iface"; then
    had_default=yes
  fi

  mac_save_network_state "$svc"
  info "Setting '$svc' to $LAPTOP_IP/24"
  networksetup -setnetworkserviceenabled "$svc" on >/dev/null 2>&1 || true
  # networksetup requires a router argument. 0.0.0.0 means "no router", so the
  # cable is persistent but never becomes the laptop's default route. If that
  # is rejected, ipconfig puts the address up for this session.
  if ! networksetup -setmanual "$svc" "$LAPTOP_IP" "$SUBNET_MASK" 0.0.0.0 >/dev/null 2>&1; then
    networksetup -setmanual "$svc" "$LAPTOP_IP" "$SUBNET_MASK" "" >/dev/null 2>&1 \
      || ipconfig set "$iface" MANUAL "$LAPTOP_IP" "$SUBNET_MASK" >/dev/null 2>&1 \
      || true
  fi
  # No router and no DNS: the port must never become the laptop's internet.
  networksetup -setdnsservers "$svc" Empty >/dev/null 2>&1 || true
  networksetup -setv6off "$svc" >/dev/null 2>&1 || true
  ifconfig "$iface" up 2>/dev/null || true

  while [ "$i" -lt 10 ] && ! has_address "$iface" "$LAPTOP_IP"; do
    i=$((i + 1))
    sleep 1
  done
  has_address "$iface" "$LAPTOP_IP" \
    || die "macOS did not apply $LAPTOP_IP to $iface. Replug the cable and re-run setup."

  if [ "$had_default" = no ] && carries_default_route "$iface"; then
    warn "$iface is now the laptop's default route. Your internet may stop working"
    warn "until 'cleanup' restores the service. Check the service order in System Settings > Network."
  fi

  own_state_for_user
  ok "$iface is now $LAPTOP_IP/24 (this is a lab address, not your router's)"
  echo
  echo "Next:  sudo bash scripts/stb.sh start"
}

# Undo mac_setup: remove the firewall allowance we added and give the cable
# service back its saved configuration.
mac_cleanup_network() {
  local app iface svc
  iface="${IFACE:-$(mac_wired_iface || true)}"

  if [ -f "$STATE_DIR/macos-firewall-app" ]; then
    app="$(cat "$STATE_DIR/macos-firewall-app" 2>/dev/null || true)"
    if [ -n "$app" ] && [ -x "$MAC_FIREWALL" ]; then
      "$MAC_FIREWALL" --remove "$app" >/dev/null 2>&1 || true
    fi
    rm -f "$STATE_DIR/macos-firewall-app"
  fi

  if mac_restore_network_state "$iface"; then
    rm -f "$STATE_DIR/macos-path"
    ok "Restored the saved macOS network configuration"
    return 0
  fi

  # No snapshot (setup never ran, or .state was deleted). Only touch the
  # service if it still carries our lab address; otherwise leave the user's
  # network exactly as it is.
  svc="$(mac_iface_service "$iface" 2>/dev/null || true)"
  if [ -n "$svc" ]; then
    if has_address "$iface" "$LAPTOP_IP" \
      || networksetup -getinfo "$svc" 2>/dev/null | grep "IP address: $LAPTOP_IP" >/dev/null; then
      networksetup -setdhcp "$svc" >/dev/null 2>&1 || true
      networksetup -setv6automatic "$svc" >/dev/null 2>&1 || true
      ok "Asked macOS to use DHCP again on '$svc'"
    fi
  fi
  rm -f "$STATE_DIR/macos-service-enabled"
  rm -f "$STATE_DIR/macos-path"
}
