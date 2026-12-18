#!/usr/bin/env bash
# Fails when an update URL of latest.json follows releases/latest/download/ instead of the tag of its
# release: the bundle names carry the version, so the URL returns 404 once a newer release exists (#369).
# tauri-action writes the file it uploads into the working directory; no file (no signed updater) passes.
# Usage: check-latest-json.sh [file]
set -euo pipefail

file=${1:-latest.json}
if [ ! -f "$file" ]; then
  echo "No $file: nothing to check."
  exit 0
fi

urls=$(jq -r '.platforms[].url' "$file")
if grep -F 'releases/latest/download/' <<< "$urls"; then
  echo "::error::$file has update URLs under releases/latest/download/ (above): they return 404 once a newer release is published."
  exit 1
fi
echo "$file: every update URL points at a tag."
