#!/usr/bin/env bash
# Apple signing helpers of tauri/installers (#305). All values come in through the environment, never as arguments.
#   require   fails, naming every missing secret, so a signing run never publishes an unsigned macOS bundle
#   export    exports the APPLE_* variables to $GITHUB_ENV (only a signing run calls it) and writes the
#             App Store Connect API key to $RUNNER_TEMP/AuthKey.p8 (APPLE_API_KEY_PATH)
#   verify    checks every .app bundle under the repository: signature, hardened runtime, notarization ticket
#   cleanup   removes the API key file
# Test: bash tests/apple-signing.test.sh
set -euo pipefail

NAMES=(APPLE_CERTIFICATE APPLE_CERTIFICATE_PASSWORD APPLE_SIGNING_IDENTITY APPLE_API_ISSUER APPLE_API_KEY APPLE_API_KEY_CONTENT)

require() {
  local missing=0 name
  for name in "${NAMES[@]}"; do
    if [ -z "${!name:-}" ]; then
      echo "::error::Secret $name is not set; refusing to build an unsigned macOS bundle (sign-macos is true)"
      missing=1
    fi
  done
  [ "$missing" -eq 0 ]
}

export_variables() {
  : "${GITHUB_ENV:?GITHUB_ENV is not set}" "${RUNNER_TEMP:?RUNNER_TEMP is not set}"
  require
  umask 077
  # Tauri checks that these variables exist, not that they are non-empty: they are exported only on a signing
  # run and never as empty strings. Each value gets a random delimiter, so a line break in a value cannot end
  # the entry or inject another variable.
  local name delimiter
  for name in APPLE_CERTIFICATE APPLE_CERTIFICATE_PASSWORD APPLE_SIGNING_IDENTITY APPLE_API_ISSUER APPLE_API_KEY; do
    delimiter="EOF_$(openssl rand -hex 16)"
    {
      echo "$name<<$delimiter"
      printf '%s\n' "${!name}"
      echo "$delimiter"
    } >> "$GITHUB_ENV"
  done
  printf '%s' "$APPLE_API_KEY_CONTENT" > "$RUNNER_TEMP/AuthKey.p8"
  echo "APPLE_API_KEY_PATH=$RUNNER_TEMP/AuthKey.p8" >> "$GITHUB_ENV"
}

verify() {
  local apps=() app info
  while IFS= read -r app; do apps+=("$app"); done < <(find . -type d -name '*.app' -path '*/release/bundle/macos/*' -not -path '*/node_modules/*' -prune | sort)
  if [ "${#apps[@]}" -eq 0 ]; then echo "::error::no .app bundle found to verify"; return 1; fi
  for app in "${apps[@]}"; do
    codesign --verify --deep --strict --verbose=2 "$app"
    info=$(codesign -dv "$app" 2>&1)
    if ! grep -q 'flags=.*runtime' <<<"$info"; then echo "::error::$app has no hardened runtime"; return 1; fi
    xcrun stapler validate "$app"
    spctl -a -vv "$app"
  done
}

cleanup() {
  rm -f "${RUNNER_TEMP:-/nonexistent}/AuthKey.p8"
}

case "${1:-}" in
  require) require ;;
  export) export_variables ;;
  verify) verify ;;
  cleanup) cleanup ;;
  *) echo "usage: apple-signing.sh require|export|verify|cleanup" >&2; exit 2 ;;
esac
