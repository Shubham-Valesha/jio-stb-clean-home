#!/usr/bin/env bash
# Stop the helper and the containers, but leave the laptop's network alone.
#
#   sudo bash scripts/stop-acs.sh
set -euo pipefail
source "$(dirname "$0")/lib.sh"
require_root

pkill -f pass_front.py 2>/dev/null || true
pkill -f eth_server.py  2>/dev/null || true
read -r -a DOCKER <<<"$(docker_cmd)"
"${DOCKER[@]}" compose -f "$COMPOSE_FILE" down
ok "Stopped. (Firewall rule and lab address are left in place; run cleanup.sh for a full restore.)"
