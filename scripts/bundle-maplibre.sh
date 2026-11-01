#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"
if [[ ! -f node_modules/esbuild/package.json ]]; then
  printf 'Run npm ci in the project folder before building MapLibre resources.\n' >&2
  exit 1
fi
node scripts/build-maplibre.mjs "$TARGET_BUILD_DIR/$UNLOCALIZED_RESOURCES_FOLDER_PATH" "$CONFIGURATION"
