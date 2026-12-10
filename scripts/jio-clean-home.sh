#!/usr/bin/env bash
# One command: clean home + ad/telemetry lockdown.
#
#   bash scripts/jio-clean-home.sh [ip:5555] [--strict]
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"

TARGET=""
STRICT=0
for a in "$@"; do
  case "$a" in
    --strict) STRICT=1 ;;
    *) TARGET="$a" ;;
  esac
done

ARGS=()
[ -n "$TARGET" ] && ARGS+=("$TARGET")
[ "$STRICT" -eq 1 ] && ARGS+=(--strict)

# bash 3.2 (macOS) treats an empty array expansion under `set -u` as an error.
bash "$HERE/install-launcher.sh" ${ARGS[@]+"${ARGS[@]}"}
echo
bash "$HERE/jio-ads-off.sh" ${ARGS[@]+"${ARGS[@]}"}
echo
echo "Done. Reboot the box once and confirm it lands on the clean home."
