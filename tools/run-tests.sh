#!/usr/bin/env bash
set -uo pipefail
ROOT=$(cd "$(dirname "$0")/.." && pwd)
mkdir -p "$ROOT/.cache/test-logs" || exit 1
LOG=$(mktemp "$ROOT/.cache/test-logs/run-XXXXXX.log") || exit 1
status=0
bash "$ROOT/tools/godot.sh" --headless --path "$ROOT" --script res://tests/run.gd -- --suite "${1:-all}" > "$LOG" 2>&1 || status=$?
printf "godot_exit=%s\n" "$status" > "$LOG.result"
cat "$LOG" || exit 1
# grep is available on the supported build runners; do not silently skip diagnostics.
diagnostic_status=0
LC_ALL=C grep -E 'SCRIPT ERROR:|^ERROR:|instances were leaked' "$LOG" >/dev/null || diagnostic_status=$?
case "$diagnostic_status" in
  0) status=1; printf 'engine_diagnostic_error\n' >> "$LOG.result" ;;
  1) ;; # no matching diagnostics
  *) status=1; printf 'engine_diagnostic_scan_failed\n' >> "$LOG.result" ;;
esac
exit "$status"
