#!/bin/bash
set -e

# -----------------------------------------------------------------------------
# Configuration variables
# -----------------------------------------------------------------------------
TEMP_DIR=tmp-tcl-debloater
STATE_DIR="${XDG_STATE_HOME:-$HOME/.local/state}/tcl-debloat"
FLAUNCHER_URL="https://github.com/CocoCR300/flauncher/releases/download/v2024.12.004/flauncher-armeabi-v7a-release.apk"
KODI_URL="https://mirrors.kodi.tv/releases/android/arm/kodi-21.2-Omega-armeabi-v7a.apk"
SMARTTUBE_URL="https://github.com/yuliskov/SmartTube/releases/download/27.03s/SmartTube_stable_27.03_armeabi-v7a.apk"

# List of packages to process
BLOAT=(
  android.autoinstalls.config.google.gtvpai
  au.com.stan.and
  com.amazon.amazonvideo.livingroom
  com.android.cts.ctsshim
  com.android.cts.priv.ctsshim
  com.android.dreams.basic
  com.android.hotspot2.osulogin
  com.android.htmlviewer
  com.android.providers.userdictionary
  com.android.settings.intelligence
  com.android.soundpicker
  com.android.statementservice
  com.android.vending
  com.google.android.apps.mediashell
  com.google.android.apps.nbu.smartconnect.tv
  com.google.android.apps.tv.dreamx
  com.google.android.feedback
  com.google.android.inputmethod.latin
  com.google.android.katniss
  com.google.android.marvin.talkback
  com.google.android.onetimeinitializer
  com.google.android.overlay.modules.permissioncontroller
  com.google.android.partnersetup
  com.google.android.play.games
  com.google.android.sss.authbridge
  com.google.android.syncadapters.calendar
  com.google.android.tts
  com.google.android.tungsten.setupwraith
  com.google.android.tv.remote.service
  com.google.android.videos
  com.google.android.youtube.tv
  com.google.android.youtube.tvmusic
  com.netflix.ninja
  com.tcl.accessibility
  com.tcl.android.webview
  com.tcl.magiconnectfree
  org.chromium.webview_shell
  tv.wuaki.apptv
)

BLOAT_EX=(
  com.tcl.MultiScreenInteraction_TV
  com.tcl.assistant
  com.tcl.bi
  com.tcl.browser
  com.tcl.channelplus
  com.tcl.dashboard
  com.tcl.esticker
  com.tcl.gallery
  com.tcl.gamebar
  com.tcl.guard
  com.tcl.hearaid
  com.tcl.keyhelp
  com.tcl.logkit
  com.tcl.messagebox
  com.tcl.micmanager
  com.tcl.notereminder
  com.tcl.ocean.instructions
  com.tcl.overseasappshow
  com.tcl.smartalexa
  com.tcl.t_solo
  com.tcl.tcl_bt_rcu_service # although the name, seems not related to rc auto-pair
  com.tcl.ttvs # TCL telemetry, also provides casting from the TCL phone app
  com.tcl.tv.tclhome_passive
  com.tcl.ui_mediaCenter
  com.tcl.useragreement
  com.tcl.usercenter
  com.tcl.waterfall.overseas
  com.tcl.xian.StartandroidService
)

# Never disabled, only re-enabled by --enable-all (older versions disabled them)
KEEP=(
  com.google.android.gms
  com.google.android.gsf
  com.tcl.versionUpdateApp # needed for OTA updates (.zip using the USB)
)

# -----------------------------------------------------------------------------
# Defaults & Usage
# -----------------------------------------------------------------------------
ACTION="list" # default action

usage() {
  echo "Usage: $0 [--enable | --enable-all | --disable | --extras | --list]"
  echo "   --enable      Enable the packages that --disable turned off on this TV"
  echo "   --enable-all  Enable all the packages, even those that were already off"
  echo "   --disable     Disable the packages and save which ones to restore"
  echo "   --extras      Install Kodi and SmartTube"
  echo "   --list        List all the packages (default)"
}

# -----------------------------------------------------------------------------
# Parse Arguments
# -----------------------------------------------------------------------------
if [ "$#" -gt 1 ]; then
  usage
fi

if [ "$#" -eq 1 ]; then
  case "$1" in
    --enable)
      ACTION="enable"
      ;;
    --enable-all)
      ACTION="enable-all"
      ;;
    --disable)
      ACTION="disable"
      ;;
    --extras)
      ACTION="extras"
      ;;
    --list)
      ACTION="list"
      ;;
    *)
      usage
      ;;
  esac
fi

# -----------------------------------------------------------------------------
# Main script functionality
# -----------------------------------------------------------------------------
echo -n "TCL IP: "
read TCL_IP

if ! adb connect "$TCL_IP" | grep -q "connected"; then
  echo "Unable to connect to TCL TV"
  exit 1
fi

# Always address this TV, even with other devices attached
case "$TCL_IP" in
  *:*) ADB=(adb -s "$TCL_IP") ;;
  *) ADB=(adb -s "$TCL_IP:5555") ;;
esac
FAILED=()

# Download and install Kodi and SmartTube Next extras.
if [ "$ACTION" = "extras" ]; then
  mkdir -p "$TEMP_DIR"

  echo "Downloading Kodi"
  wget "$KODI_URL" -O "$TEMP_DIR/kodi.apk"
  echo "Installing Kodi"
  "${ADB[@]}" install "$TEMP_DIR/kodi.apk"

  echo "Downloading SmartTube Next"
  wget "$SMARTTUBE_URL" -O "$TEMP_DIR/stn.apk"
  echo "Installing SmartTube Next"
  "${ADB[@]}" install "$TEMP_DIR/stn.apk"

  rm -r "$TEMP_DIR"
fi

if [ "$ACTION" = "list" ]; then
  echo "Listing all packages"
  "${ADB[@]}" shell pm list packages
fi

# Run a pm command on each package; the ones it failed on end up in FAILED
process_packages() {
  local action_command="$1"
  shift
  local package
  FAILED=()
  for package in "$@"; do
    echo "${action_command}: ${package}"
    "${ADB[@]}" shell pm "$action_command" --user 0 "$package" || FAILED+=("$package")
  done
}

# The record is named after the TV serial number, so it survives an IP change
set_state_file() {
  local id
  id=$("${ADB[@]}" shell getprop ro.serialno | tr -cd 'A-Za-z0-9._-')
  STATE_FILE="$STATE_DIR/${id:-${TCL_IP//[^A-Za-z0-9._-]/_}}.disabled"
}

if [ "$ACTION" = "disable" ]; then
  set_state_file
  ENABLED=$("${ADB[@]}" shell pm list packages -e --user 0 | tr -d '\r' | sed -n 's/^package://p')
  if [ -z "$ENABLED" ]; then
    echo "Unable to read the enabled packages, nothing was changed"
    exit 1
  fi

  # Skip what is missing or already off, so that --enable does not turn it on
  TARGETS=()
  for package in "${BLOAT[@]}" "${BLOAT_EX[@]}"; do
    if grep -qxF -- "$package" <<< "$ENABLED"; then
      TARGETS+=("$package")
    fi
  done

  if [ "${#TARGETS[@]}" -eq 0 ]; then
    echo "Nothing to disable"
  else
    # Saved before the first change; merged with the record of previous runs
    mkdir -p "$STATE_DIR"
    touch "$STATE_FILE"
    printf '%s\n' "${TARGETS[@]}" | sort -u -o "$STATE_FILE.tmp" - "$STATE_FILE"
    mv "$STATE_FILE.tmp" "$STATE_FILE"
    echo "Saved the packages to restore in $STATE_FILE"
    process_packages disable-user "${TARGETS[@]}"
  fi
elif [ "$ACTION" = "enable" ]; then
  set_state_file
  if [ ! -s "$STATE_FILE" ]; then
    echo "No saved state for this TV ($STATE_FILE), nothing was changed"
    echo "Use --enable-all to enable every package known to this script"
    exit 1
  fi
  mapfile -t TARGETS < "$STATE_FILE"
  process_packages enable "${TARGETS[@]}"
  if [ "${#FAILED[@]}" -eq 0 ]; then
    rm "$STATE_FILE"
  else
    printf '%s\n' "${FAILED[@]}" > "$STATE_FILE"
  fi
elif [ "$ACTION" = "enable-all" ]; then
  # Failures are expected here: not every TV has every package
  process_packages enable "${BLOAT[@]}" "${BLOAT_EX[@]}" "${KEEP[@]}"
  FAILED=()
fi

if [ "${#FAILED[@]}" -gt 0 ]; then
  echo "Failed on: ${FAILED[*]}"
  exit 1
fi

echo "Done."

# Not sure or needed
# com.android.providers.downloads
# com.android.providers.media
# com.android.providers.media.module
# com.tcl.autopair # seems that this disable bt rc pairing
# com.tcl.inputmethod.international
# com.tcl.miracast # disabling this, no screen sharing
# com.tcl.partnercustomizer # disabling this, kill rc tv button
