#!/bin/bash
# Build and install the CleanYourTV launcher with the settings in config.json
set -euo pipefail

REPO_URL="https://github.com/Gathin23/cleanyourtv.git"
# Upstream commit to build (launcher 3.8). Change it to update the launcher.
COMMIT="0b7a4da4a9a55f29d5ab21090e84406cbc2d2fe6"

HERE="$(cd "$(dirname "$0")" && pwd)"
SRC="${SRC:-${XDG_CACHE_HOME:-$HOME/.cache}/tcl-debloat/cleanyourtv}"
APK="$SRC/launcher/app/build/outputs/apk/release/app-release.apk"
# The APK is signed with debug.keystore from this folder. Keep a backup of it:
# Android refuses an update signed with another key.
export ANDROID_USER_HOME="${ANDROID_USER_HOME:-$HOME/.config/.android}"

usage() {
  echo "Usage: $0 build | install <TV IP>"
  exit 2
}

build() {
  : "${ANDROID_HOME:?set it to the Android SDK folder}"
  mkdir -p "$SRC" "$ANDROID_USER_HOME"
  [ -d "$SRC/.git" ] || git init -q "$SRC"
  git -C "$SRC" fetch -q --depth 1 "$REPO_URL" "$COMMIT"
  # -f drops the patches of the previous build, and any other edit made in SRC
  git -C "$SRC" checkout -q -f --detach "$COMMIT"
  git -C "$SRC" apply "$HERE"/patches/*.patch
  (cd "$SRC/launcher" && ./gradlew testReleaseUnitTest assembleRelease --console=plain)
  echo "Built $APK"
}

install() {
  [ -f "$APK" ] || { echo "No APK, run: $0 build"; exit 1; }
  export TV_HOST="$1" TV_ADB_BINARY="${TV_ADB_BINARY:-adb}"
  case "$TV_HOST" in *:*) ;; *) TV_HOST="$TV_HOST:5555" ;; esac
  "$TV_ADB_BINARY" connect "$TV_HOST" | grep -q "connected" || { echo "Unable to connect to $TV_HOST"; exit 1; }
  if [ ! -x "$SRC/tools/venv/bin/pip" ]; then
    python3 -m venv "$SRC/tools/venv"
  fi
  "$SRC/tools/venv/bin/pip" install -q -r "$SRC/tools/requirements.txt"
  # HOME_KEY_SERVICE: the remote helper behind app_keys and settings_key_keycodes
  SKIP_BUILD=1 HOME_KEY_SERVICE=1 "$SRC/launcher/build-and-install.sh"
  "$SRC/tools/theme.sh" "$HERE"
}

case "${1:-}" in
  build) [ "$#" -eq 1 ] || usage; build ;;
  install) [ "$#" -eq 2 ] || usage; install "$2" ;;
  *) usage ;;
esac
