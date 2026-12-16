#!/usr/bin/env bash
set -euo pipefail

PROJECT="Doraemon.xcodeproj"
SCHEME="Doraemon"
CONFIGURATION="Debug"
DERIVED_DATA=".build/DerivedData"

if ! command -v xcrun >/dev/null 2>&1 || ! command -v xcodebuild >/dev/null 2>&1; then
  echo "Error: Xcode command line tools (xcrun, xcodebuild) are required." >&2
  exit 1
fi

if ! command -v python3 >/dev/null 2>&1; then
  echo "Error: python3 is required to parse available iOS Simulators." >&2
  exit 1
fi

list_available_simulators() {
  local sim_json
  sim_json=$(xcrun simctl list devices available --json)
  SIM_JSON_INPUT="$sim_json" python3 - <<'PY'
import json
import os
import re

data = json.loads(os.environ["SIM_JSON_INPUT"])
devices_by_runtime = data.get("devices", {})

entries = []
for runtime, devices in devices_by_runtime.items():
    if "iOS" not in runtime:
        continue
    match = re.search(r"iOS[- ](\d+)[-.](\d+)", runtime)
    if match:
        major, minor = int(match.group(1)), int(match.group(2))
        runtime_label = f"iOS {major}.{minor}"
        version_key = (major, minor)
    else:
        runtime_label = runtime.rsplit(".", 1)[-1]
        version_key = (0, 0)

    for dev in devices:
        if not dev.get("isAvailable", False):
            continue
        name = dev.get("name", "Unknown")
        udid = dev.get("udid", "")
        state = dev.get("state", "Shutdown")
        if not udid:
            continue
        is_iphone = 1 if "iPhone" in name else 0
        is_booted = 1 if state == "Booted" else 0
        entries.append((is_booted, is_iphone, version_key, name, udid, runtime_label, state))

entries.sort(key=lambda item: (-item[0], -item[1], (-item[2][0], -item[2][1]), item[3]))

for _, _, _, name, udid, runtime_label, state in entries:
    print(f"{udid}\t{name}\t{runtime_label}\t{state}")
PY
}

DEVICE_LINES=$(list_available_simulators)

if [[ -z "$DEVICE_LINES" ]]; then
  echo "No iOS Simulators are currently available on this Mac (no iOS Simulator runtime is installed)."
  read -r -p "Download and install the iOS Simulator platform now? (several GB) [y/N]: " download_choice
  if [[ "$download_choice" =~ ^[Yy]$ ]]; then
    echo "-> Downloading iOS platform via xcodebuild -downloadPlatform iOS..."
    xcodebuild -downloadPlatform iOS
    DEVICE_LINES=$(list_available_simulators)
  fi
fi

if [[ -z "$DEVICE_LINES" ]]; then
  echo "No available iOS Simulators found." >&2
  echo "Install an iOS runtime in Xcode > Settings > Components, or run:" >&2
  echo "  make install-ios   (runs: xcodebuild -downloadPlatform iOS)" >&2
  exit 1
fi

UDIDS=()
LABELS=()
while IFS=$'\t' read -r udid name runtime_label state; do
  UDIDS+=("$udid")
  if [[ "$state" == "Booted" ]]; then
    LABELS+=("$name ($runtime_label) [Booted]")
  else
    LABELS+=("$name ($runtime_label)")
  fi
done <<< "$DEVICE_LINES"

echo "Select an iOS Simulator for Doraemon:"
for idx in "${!LABELS[@]}"; do
  printf "  %2d) %s\n" "$((idx + 1))" "${LABELS[$idx]}"
done

echo ""
read -r -p "Enter number [1]: " choice
choice="${choice:-1}"

if ! [[ "$choice" =~ ^[0-9]+$ ]] || (( choice < 1 || choice > ${#UDIDS[@]} )); then
  echo "Invalid selection: '$choice'. Expected 1..${#UDIDS[@]}." >&2
  exit 1
fi

SELECTED_INDEX=$((choice - 1))
TARGET_UDID="${UDIDS[$SELECTED_INDEX]}"
TARGET_LABEL="${LABELS[$SELECTED_INDEX]}"

echo ""
echo "-> Preparing simulator: $TARGET_LABEL ($TARGET_UDID)"
open -a Simulator --args -CurrentDeviceUDID "$TARGET_UDID" || open -a Simulator

CURRENT_STATE=$(xcrun simctl list devices | grep "$TARGET_UDID" | grep -o "Booted" || true)
if [[ "$CURRENT_STATE" != "Booted" ]]; then
  echo "-> Booting simulator..."
  xcrun simctl boot "$TARGET_UDID" >/dev/null 2>&1 || true
fi
xcrun simctl bootstatus "$TARGET_UDID" -b

echo "-> Building $SCHEME for $TARGET_LABEL..."
xcodebuild \
  -project "$PROJECT" \
  -scheme "$SCHEME" \
  -configuration "$CONFIGURATION" \
  -destination "id=$TARGET_UDID" \
  -derivedDataPath "$DERIVED_DATA" \
  CODE_SIGNING_ALLOWED=NO \
  build

BUILD_SETTINGS=$(xcodebuild \
  -project "$PROJECT" \
  -scheme "$SCHEME" \
  -configuration "$CONFIGURATION" \
  -destination "id=$TARGET_UDID" \
  -derivedDataPath "$DERIVED_DATA" \
  -showBuildSettings)

TARGET_BUILD_DIR=$(echo "$BUILD_SETTINGS" | awk -F ' = ' '/TARGET_BUILD_DIR = / {print $2; exit}')
FULL_PRODUCT_NAME=$(echo "$BUILD_SETTINGS" | awk -F ' = ' '/FULL_PRODUCT_NAME = / {print $2; exit}')
BUNDLE_ID=$(echo "$BUILD_SETTINGS" | awk -F ' = ' '/PRODUCT_BUNDLE_IDENTIFIER = / {print $2; exit}')

APP_PATH="$TARGET_BUILD_DIR/$FULL_PRODUCT_NAME"
if [[ ! -d "$APP_PATH" ]]; then
  echo "Error: Built app not found at $APP_PATH" >&2
  exit 1
fi

echo "-> Installing $FULL_PRODUCT_NAME..."
xcrun simctl install "$TARGET_UDID" "$APP_PATH"

echo "-> Launching $BUNDLE_ID..."
xcrun simctl launch "$TARGET_UDID" "$BUNDLE_ID"

echo "Done. Doraemon is running on $TARGET_LABEL."
