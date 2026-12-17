#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."

# Cover the inputs shared by the app, both extensions and the XPC service.
# Docs, site work and tests do not change the shipping app.
revision=$(git rev-parse --verify "${1:?Pass the packaged source revision}^{commit}")
inputs=(Sources WebMap Configuration FITPreview.xcodeproj project.yml package.json package-lock.json
        scripts/build-signed.sh scripts/build-maplibre.mjs scripts/bundle-maplibre.sh)
if ! git diff --quiet "$revision" -- "${inputs[@]}" ||
   [[ -n "$(git ls-files --others --exclude-standard -- "${inputs[@]}")" ]]; then
  echo "This package differs from the current app source. Package the latest app with all features." >&2
  git diff --name-only "$revision" -- "${inputs[@]}" >&2
  git ls-files --others --exclude-standard -- "${inputs[@]}" >&2
  exit 1
fi
