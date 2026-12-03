#!/usr/bin/env bash
# Build + native startup smoke. Full gameplay acceptance is separate.
set -euo pipefail
ROOT=$(cd "$(dirname "$0")/.." && pwd)
cd "$ROOT"
mkdir -p .cache/build-logs
# Temporary local-development source transfer, not for merge.
if [[ "${GITHUB_ACTIONS:-}" == "true" && "${GITHUB_HEAD_REF:-}" == "tools/local-source-snapshot-276bcae" ]]; then
  git fetch --no-tags --depth=1 origin 276bcae559b0d65e57fa6358016ed5741e4f69d5
  git archive --format=tar.gz --output=.cache/build-logs/kiosk-source-276bcae.tar.gz 276bcae559b0d65e57fa6358016ed5741e4f69d5
  sha256sum .cache/build-logs/kiosk-source-276bcae.tar.gz > .cache/build-logs/kiosk-source-276bcae.sha256
fi
python3 tools/release.py check
python3 tools/release.py toolchain > .cache/build-logs/toolchain.json
bash tools/compile-ink.sh --check
python3 tools/extract-localization.py --check
if ! bash tools/godot.sh --headless --editor --path . --import > .cache/build-logs/import.log 2>&1; then
 cat .cache/build-logs/import.log
 exit 1
fi
if rg -n 'SCRIPT ERROR:|Parse Error:|Compile Error:' .cache/build-logs/import.log; then
 exit 1
fi
bash tools/check-ui-startup.sh
if ! bash tools/export-web.sh "$@" > .cache/build-logs/export.log 2>&1; then
 cat .cache/build-logs/export.log
 exit 1
fi
if rg -n 'SCRIPT ERROR:|Parse Error:|Compile Error:' .cache/build-logs/export.log; then
 exit 1
fi
# Reuse the existing pull-request build and retained diagnostic artifact.
# No new workflow or release-time screenshot dependency.
if [[ "${GITHUB_ACTIONS:-}" == "true" && "${GITHUB_EVENT_NAME:-}" == "pull_request" ]]; then
 bash tools/capture-cozy-review.sh
fi
echo 'Ink compilation, Godot import, native startup smoke and Web export completed. Logs: .cache/build-logs/'
