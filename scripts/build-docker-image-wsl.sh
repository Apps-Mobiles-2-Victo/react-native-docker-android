#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd -- "$SCRIPT_DIR/.." && pwd)"

GHCR_IMAGE="ghcr.io/apps-mobiles-2-victo/react-native-docker-android:latest"

if docker pull "$GHCR_IMAGE"; then
  docker tag "$GHCR_IMAGE" react-native-android
else
  echo "GHCR image unavailable; building the Docker image locally."
  docker build --tag react-native-android "$REPO_ROOT"
fi
