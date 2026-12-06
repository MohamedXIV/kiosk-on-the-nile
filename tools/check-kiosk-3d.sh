#!/usr/bin/env bash
set -euo pipefail
ROOT=$(cd "$(dirname "$0")/.." && pwd)
cd "$ROOT"
mkdir -p .cache/build-logs
log=.cache/build-logs/kiosk-live-3d.log
capture="$ROOT/.cache/build-logs/kiosk-live-3d.png"
rm -f "$capture" "${capture%.png}-inventory.png" "${capture%.png}-payment.png"
status=0
timeout 60s xvfb-run -a bash tools/godot.sh --audio-driver Dummy --path . --resolution 1280x720 res://tests/qualification/kiosk_live_3d.tscn -- --smoke "--capture=$capture" > "$log" 2>&1 || status=$?
cat "$log"
if [ "$status" -ne 0 ]; then exit "$status"; fi
if grep -E 'SCRIPT ERROR:|^ERROR:|instances were leaked' "$log"; then exit 1; fi
grep -q 'LIVE_3D_SMOKE_PASS' "$log"
grep -q 'LIVE_3D_MODAL_SAVE_PASS' "$log"
grep -q 'LIVE_3D_DIALOGUE_PAYMENT_PASS' "$log"
test -s "$capture"
test -s "${capture%.png}-inventory.png"
test -s "${capture%.png}-payment.png"
