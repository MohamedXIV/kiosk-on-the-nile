#!/usr/bin/env bash
# Prebuilt pinned Android template only. No Play Store signing or publication.
set -euo pipefail
ROOT=$(cd "$(dirname "$0")/.." && pwd)
cd "$ROOT"
mkdir -p .cache/build-logs/android exports/android
python3 tools/release.py check
bash tools/compile-ink.sh --check
python3 tools/extract-localization.py --check
python3 tools/android_preview.py prepare > .cache/build-logs/android/toolchain.json
KEYSTORE="$ROOT/.cache/android-preview/debug.keystore"
mkdir -p "$(dirname "$KEYSTORE")"
if [[ ! -f "$KEYSTORE" ]]; then
  "$JAVA_HOME/bin/keytool" -genkeypair -keystore "$KEYSTORE" -storepass android -alias androiddebugkey -keypass android -keyalg RSA -keysize 2048 -validity 9999 -dname 'CN=Android Debug,O=Android,C=US' -storetype PKCS12
fi
export GODOT_ANDROID_KEYSTORE_DEBUG_PATH="$KEYSTORE"
export GODOT_ANDROID_KEYSTORE_DEBUG_USER=androiddebugkey
export GODOT_ANDROID_KEYSTORE_DEBUG_PASSWORD=android
VERSION=$(cat VERSION)
COMMIT=$(git rev-parse --short=12 HEAD)
APK="$ROOT/exports/android/kiosk-${VERSION}-${COMMIT}-android-arm64-debug.apk"
if ! bash tools/godot.sh --headless --path "$ROOT" --export-debug 'Android Playtest' "$APK" > .cache/build-logs/android/export.log 2>&1; then
  cat .cache/build-logs/android/export.log
  exit 1
fi
if grep -E 'SCRIPT ERROR:|Parse Error:|Compile Error:|^ERROR:' .cache/build-logs/android/export.log; then exit 1; fi
python3 tools/android_preview.py verify "$APK"
