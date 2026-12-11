#!/usr/bin/env bash
# One command: clean home + ad/telemetry lockdown.
#
#   bash scripts/jio-clean-home.sh [ip:5555] [--strict]
#
# Both steps take the same arguments, so this only forwards them.
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"

bash "$HERE/install-launcher.sh" ${@+"$@"}
echo
bash "$HERE/jio-ads-off.sh" ${@+"$@"}
echo
echo "Done. Reboot the box once and confirm it lands on the clean home."
