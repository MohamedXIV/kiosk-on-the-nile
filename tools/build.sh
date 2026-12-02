#!/usr/bin/env bash
# Build + native startup smoke. Full gameplay acceptance is separate.
set -euo pipefail
ROOT=$(cd "$(dirname "$0")/.." && pwd)
cd "$ROOT"
mkdir -p .cache/build-logs
# Temporary source handoff for PR #57: the local development container
# cannot resolve GitHub. Archive only committed files (no credentials,
# user data, caches or .git). Remove this block after verified transfer.
if [[ "${GITHUB_ACTIONS:-}" == "true" && "${GITHUB_REF:-}" == "refs/pull/57/merge" ]]; then
 git archive --format=zip --output=.cache/build-logs/local-source.zip HEAD
 git rev-parse HEAD > .cache/build-logs/local-source-commit.txt
 python3 -c 'import json,os; print(json.load(open(os.environ["GITHUB_EVENT_PATH"]))["pull_request"]["head"]["sha"])' > .cache/build-logs/local-source-pr-head.txt
 (cd .cache/build-logs && sha256sum local-source.zip > local-source.sha256)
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
