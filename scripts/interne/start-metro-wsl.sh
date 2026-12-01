#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd -- "$SCRIPT_DIR/.." && pwd)"

if [[ "$#" -gt 1 ]]; then
  echo "Usage: $0 [ProjectName]" >&2
  exit 1
fi

if [[ "$#" -eq 1 ]]; then
  PROJECT_NAME="$1"
else
  if [[ ! -t 0 ]]; then
    echo "Provide a project name as an argument when running non-interactively." >&2
    exit 1
  fi
  if ! read -r -p "Nom du projet React Native à servir : " PROJECT_NAME; then
    echo "Could not read the project name." >&2
    exit 1
  fi
fi

if [[ -z "$PROJECT_NAME" || "$PROJECT_NAME" == "." || "$PROJECT_NAME" == ".." || "$PROJECT_NAME" == */* ]]; then
  echo "The project name must be a non-empty name without path separators." >&2
  exit 1
fi

APP_ROOT="${APP_ROOT:-$REPO_ROOT/examples/$PROJECT_NAME}"
METRO_PORT="${METRO_PORT:-8081}"
if [[ ! "$METRO_PORT" =~ ^[0-9]{1,5}$ ]] || (( 10#$METRO_PORT < 1 || 10#$METRO_PORT > 65535 )); then
  echo "METRO_PORT must be an integer between 1 and 65535." >&2
  exit 1
fi

if [[ ! -d "$APP_ROOT" || ! -f "$APP_ROOT/package.json" ]]; then
  echo "React Native project not found: $APP_ROOT" >&2
  exit 1
fi

if ! command -v docker >/dev/null 2>&1; then
  echo "Docker is not installed or is not on PATH in WSL." >&2
  exit 1
fi

echo "Starting Metro for $PROJECT_NAME on port $METRO_PORT..."
docker run --rm --init \
  --publish "$METRO_PORT:$METRO_PORT" \
  --volume npm-cache:/npm-cache \
  --volume yarn-cache:/yarn-cache \
  --env npm_config_cache=/npm-cache \
  --env YARN_CACHE_FOLDER=/yarn-cache \
  --env METRO_PORT="$METRO_PORT" \
  --volume "$APP_ROOT:/workspace" \
  --workdir /workspace \
  react-native-android \
  sh -c '
    set -eu
    if [ ! -x node_modules/.bin/react-native ]; then
      if [ -f package-lock.json ]; then
        npm ci
      elif [ -f yarn.lock ]; then
        yarn install --frozen-lockfile
      else
        yarn install
      fi
    fi

    exec node_modules/.bin/react-native start --host 0.0.0.0 --port "$METRO_PORT"
  '
