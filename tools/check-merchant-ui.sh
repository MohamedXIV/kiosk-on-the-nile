#!/usr/bin/env bash
# Source runtime qualification in an isolated native session, not Android hardware.
set -euo pipefail
ROOT=$(cd "$(dirname "$0")/.." && pwd)
cd "$ROOT"
OUT="$ROOT/.cache/build-logs/merchant-ui"
mkdir -p "$OUT"
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
export XDG_DATA_HOME="$TMP/data" XDG_CONFIG_HOME="$TMP/config" XDG_CACHE_HOME="$TMP/cache"
export REFERRAL_CAPTURE_DIR="$OUT"
mkdir -p "$XDG_DATA_HOME" "$XDG_CONFIG_HOME" "$XDG_CACHE_HOME"
VERSION=$(python3 -c 'import json; print(json.load(open("tools/dependencies.lock.json"))["godot"]["version"])')
if ! xvfb-run -a timeout 90s "$ROOT/.cache/bin/godot-$VERSION" --path "$ROOT" --rendering-method gl_compatibility --audio-driver Dummy --resolution 844x390 --script res://tests/qualification/merchant_referral_smoke.gd > "$OUT/runtime.log" 2>&1; then
 cat "$OUT/runtime.log"
 exit 1
fi
cat "$OUT/runtime.log"
grep -qx REFERRAL_SMOKE_PASS "$OUT/runtime.log"
if sed '/^REFERRAL_SMOKE_PASS$/q' "$OUT/runtime.log" | grep -E 'SCRIPT ERROR:|^ERROR:|REFERRAL_SMOKE_FAILED'; then exit 1; fi
