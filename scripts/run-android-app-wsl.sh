#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd -- "$SCRIPT_DIR/.." && pwd)"

BUILD_VARIANT="Release"
DEBUG_OPTION=""
PROJECT_NAME=""
for arg in "$@"; do
  case "$arg" in
    --debug|--metro)
      if [[ -n "$DEBUG_OPTION" && "$DEBUG_OPTION" != "$arg" ]]; then
        echo "Usage: $0 [--debug|--metro] [ProjectName]" >&2
        exit 1
      fi
      DEBUG_OPTION="$arg"
      BUILD_VARIANT="Debug"
      ;;
    -*)
      echo "Usage: $0 [--debug|--metro] [ProjectName]" >&2
      exit 1
      ;;
    *)
      if [[ -n "$PROJECT_NAME" ]]; then
        echo "Usage: $0 [--debug|--metro] [ProjectName]" >&2
        exit 1
      fi
      PROJECT_NAME="$arg"
      ;;
  esac
done

if [[ "$DEBUG_OPTION" == "--metro" ]]; then
  METRO_PORT="${METRO_PORT:-8081}"
  if [[ ! "$METRO_PORT" =~ ^[0-9]{1,5}$ ]] || (( 10#$METRO_PORT < 1 || 10#$METRO_PORT > 65535 )); then
    echo "METRO_PORT must be an integer between 1 and 65535." >&2
    exit 1
  fi
  METRO_PORT=$((10#$METRO_PORT))
fi

if [[ -z "$PROJECT_NAME" ]]; then
  if [[ ! -t 0 ]]; then
    echo "Provide a project name as an argument when running non-interactively." >&2
    exit 1
  fi
  if ! read -r -p "Nom du projet React Native à exécuter : " PROJECT_NAME; then
    echo "Could not read the project name." >&2
    exit 1
  fi
fi

if [[ -z "$PROJECT_NAME" || "$PROJECT_NAME" == "." || "$PROJECT_NAME" == ".." || "$PROJECT_NAME" == */* ]]; then
  echo "The project name must be a non-empty name without path separators." >&2
  exit 1
fi

APP_ROOT="${APP_ROOT:-$REPO_ROOT/examples/$PROJECT_NAME}"
if [[ "$BUILD_VARIANT" == "Debug" ]]; then
  APK="$APP_ROOT/android/app/build/outputs/apk/debug/app-debug.apk"
else
  APK="$APP_ROOT/android/app/build/outputs/apk/release/app-release.apk"
fi
source "$SCRIPT_DIR/interne/wsl-adb-host.sh"
ADB_HOST="${ADB_HOST:-$(get_default_adb_host)}"
ADB_PORT="${ADB_PORT:-5037}"

if ! command -v adb >/dev/null 2>&1; then
  echo "adb is not installed or is not on PATH in WSL." >&2
  exit 1
fi

if [[ ! -d "$APP_ROOT" ]]; then
  echo "Project directory not found: $APP_ROOT" >&2
  exit 1
fi

if [[ ! -f "$APK" ]]; then
  BUILD_COMMAND="./scripts/build-android-app-wsl.sh"
  if [[ -n "$DEBUG_OPTION" ]]; then
    BUILD_COMMAND+=" $DEBUG_OPTION"
  fi
  echo "APK not found. Build it first with $BUILD_COMMAND $PROJECT_NAME" >&2
  exit 1
fi

if [[ -z "${APP_PACKAGE:-}" ]]; then
  GRADLE_FILE="$APP_ROOT/android/app/build.gradle"
  if [[ ! -f "$GRADLE_FILE" ]]; then
    echo "Could not find $GRADLE_FILE to determine the Android application ID." >&2
    exit 1
  fi
  APP_PACKAGE="$(awk '
    /^[[:space:]]*applicationId[[:space:]]+/ {
      value = $2
      gsub(/["\047]/, "", value)
      print value
      exit
    }' "$GRADLE_FILE")"
  if [[ -z "$APP_PACKAGE" ]]; then
    echo "Could not determine the Android application ID. Set APP_PACKAGE and try again." >&2
    exit 1
  fi
fi

if [[ -z "$ADB_HOST" ]]; then
  echo "Could not detect the Windows host. Set ADB_HOST and try again." >&2
  exit 1
fi

ADB=(adb -H "$ADB_HOST" -P "$ADB_PORT")
DEVICES="$("${ADB[@]}" devices)" || {
  echo "Could not connect to the Windows ADB server at $ADB_HOST:$ADB_PORT." >&2
  exit 1
}
mapfile -t EMULATORS < <(printf '%s\n' "$DEVICES" | awk 'NR > 1 && $2 == "device" && $1 ~ /^emulator-/ { print $1 }')

if [[ -n "${ANDROID_SERIAL:-}" ]]; then
  DEVICE="$ANDROID_SERIAL"
  DEVICE_FOUND=false
  for EMULATOR in "${EMULATORS[@]}"; do
    if [[ "$EMULATOR" == "$DEVICE" ]]; then
      DEVICE_FOUND=true
      break
    fi
  done
  if [[ "$DEVICE_FOUND" != true ]]; then
    echo "AVD '$DEVICE' is not connected to the Windows ADB server." >&2
    exit 1
  fi
elif [[ "${#EMULATORS[@]}" -eq 1 ]]; then
  DEVICE="${EMULATORS[0]}"
elif [[ "${#EMULATORS[@]}" -eq 0 ]]; then
  echo "No online AVD found. Start an AVD and check the Windows ADB server." >&2
  exit 1
else
  echo "Multiple AVDs found: ${EMULATORS[*]}. Set ANDROID_SERIAL to choose one." >&2
  exit 1
fi

if [[ "$DEBUG_OPTION" == "--metro" ]]; then
  echo "Forwarding emulator port 8081 to port $METRO_PORT on ADB host $ADB_HOST..."
  "${ADB[@]}" -s "$DEVICE" reverse tcp:8081 "tcp:$METRO_PORT"
fi

"${ADB[@]}" -s "$DEVICE" install -r "$APK"
"${ADB[@]}" -s "$DEVICE" shell am start -n "$APP_PACKAGE/.MainActivity"
