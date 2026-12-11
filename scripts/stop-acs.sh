#!/usr/bin/env bash
# Stop the helper and the containers, but leave the laptop's network alone.
#
#   sudo bash scripts/stop-acs.sh
set -euo pipefail
source "$(dirname "$0")/lib.sh"
require_root

stop_stack
ok "Stopped. (Firewall rule and lab address are left in place; run cleanup.sh for a full restore.)"
