#!/usr/bin/env bash
# Tests tauri/installers/check-latest-json.sh and the tag tauri/installers passes to tauri-action (#369).
# Run: bash tests/latest-json.test.sh
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd)
SCRIPT="$ROOT/tauri/installers/check-latest-json.sh"
ACTION="$ROOT/tauri/installers/action.yml"
failures=0
ok()   { echo "ok   - $1"; }
fail() { failures=$((failures + 1)); echo "FAIL - $1"; }
eq()   { if [ "$2" = "$3" ]; then ok "$1"; else fail "$1 (expected '$2', got '$3')"; fi; }
has()  { if grep -qF -- "$2" "$ACTION"; then ok "$1"; else fail "$1"; fi; }

DIR=$(mktemp -d)
trap 'rm -rf "$DIR"' EXIT
base=https://github.com/o/r/releases

# manifest <url...>: a latest.json with one platform per URL.
manifest() {
  printf '%s\n' "$@" | jq -R . | jq -s '{version: "1.2.3", notes: "", platforms: (to_entries | map({key: "p\(.key)", value: {signature: "s", url: .value}}) | from_entries)}' > "$DIR/latest.json"
}
check() { (cd "$DIR" && bash "$SCRIPT" >"$DIR/log" 2>&1); }

manifest "$base/download/v1.2.3/app_1.2.3_amd64.deb" "$base/download/v1.2.3/app_1.2.3_x64-setup.exe"
check; eq "URLs under the tag pass" 0 $?
manifest "$base/download/v1.2.3/app_1.2.3_amd64.deb" "$base/latest/download/app_1.2.3_x64-setup.exe"
check; eq "one URL under releases/latest/download/ fails" 1 $?
grep -qF "$base/latest/download/app_1.2.3_x64-setup.exe" "$DIR/log" && ok "the failing URL is named" || fail "the failing URL is named"
echo 'not json' > "$DIR/latest.json"
check && fail "an unreadable manifest fails" || ok "an unreadable manifest fails"
rm "$DIR/latest.json"
check; eq "no latest.json (no signed updater) passes" 0 $?

has "action: tagName is v<version> by default, empty without a release-id" \
  "tagName: \${{ inputs.release-id != '' && (inputs.tag-name || format('v{0}', inputs.version)) || '' }}"
has "action: the release is a draft" 'releaseDraft: true'
has "action: the check runs after the build" 'run: bash "$GITHUB_ACTION_PATH/check-latest-json.sh"'

[ "$failures" -eq 0 ] && echo "all passed" || { echo "$failures failed"; exit 1; }
