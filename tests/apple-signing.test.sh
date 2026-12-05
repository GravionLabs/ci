#!/usr/bin/env bash
# Tests tauri/installers/apple-signing.sh (#305): the secret check, the export to $GITHUB_ENV and the key file.
# verify needs macOS tooling (codesign, spctl) and is covered by a signing run of a real app.
# Run: bash tests/apple-signing.test.sh
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd)
SCRIPT="$ROOT/tauri/installers/apple-signing.sh"
ACTION="$ROOT/tauri/installers/action.yml"
failures=0
ok()   { echo "ok   - $1"; }
fail() { failures=$((failures + 1)); echo "FAIL - $1"; }
eq()   { if [ "$2" = "$3" ]; then ok "$1"; else fail "$1 (expected '$2', got '$3')"; fi; }

DIR=$(mktemp -d)
trap 'rm -rf "$DIR"' EXIT
ALL=(APPLE_CERTIFICATE APPLE_CERTIFICATE_PASSWORD APPLE_SIGNING_IDENTITY APPLE_API_ISSUER APPLE_API_KEY APPLE_API_KEY_CONTENT)

# run <cmd> [VAR=value ...]: a clean environment with only the given Apple variables.
run() {
  local cmd=$1; shift
  : > "$DIR/env"
  env -i PATH="$PATH" RUNNER_TEMP="$DIR" GITHUB_ENV="$DIR/env" "$@" bash "$SCRIPT" "$cmd" >"$DIR/log" 2>&1
}
full=(APPLE_CERTIFICATE=cert APPLE_CERTIFICATE_PASSWORD=pw "APPLE_SIGNING_IDENTITY=Developer ID Application: X (ABC)" APPLE_API_ISSUER=issuer APPLE_API_KEY=keyid "APPLE_API_KEY_CONTENT=-----BEGIN PRIVATE KEY-----
line2
-----END PRIVATE KEY-----")

run require "${full[@]}"; eq "require: all six set passes" 0 $?
run require; eq "require: none set fails" 1 $?
for n in "${ALL[@]}"; do
  args=(); for kv in "${full[@]}"; do [ "${kv%%=*}" = "$n" ] || args+=("$kv"); done
  run require "${args[@]}"; rc=$?
  eq "require: missing $n fails" 1 $rc
  grep -q "Secret $n is not set" "$DIR/log" && ok "require: names $n" || fail "require: names $n"
done
args=("${full[@]/APPLE_API_KEY=keyid/APPLE_API_KEY=}")
run require "${args[@]}"; eq "require: an empty value counts as missing" 1 $?

run export "${full[@]}"; eq "export: succeeds with all secrets" 0 $?
for n in APPLE_CERTIFICATE APPLE_CERTIFICATE_PASSWORD APPLE_SIGNING_IDENTITY APPLE_API_ISSUER APPLE_API_KEY; do
  grep -q "^$n<<EOF_" "$DIR/env" && ok "export: $n exported" || fail "export: $n exported"
done
grep -q '^APPLE_API_KEY_CONTENT' "$DIR/env" && fail "export: the key content stays out of GITHUB_ENV" || ok "export: the key content stays out of GITHUB_ENV"
eq "export: APPLE_API_KEY_PATH points at the key file" "APPLE_API_KEY_PATH=$DIR/AuthKey.p8" "$(grep '^APPLE_API_KEY_PATH=' "$DIR/env")"
eq "export: the key file has the content" "$(printf '%s' "${full[5]#APPLE_API_KEY_CONTENT=}")" "$(cat "$DIR/AuthKey.p8")"
eq "export: the key file is private (600)" 600 "$(stat -c %a "$DIR/AuthKey.p8" 2>/dev/null || stat -f %Lp "$DIR/AuthKey.p8")"
eq "export: no variable is exported empty" 0 "$(awk '/<<EOF_/{getline v; if (v == "") n++} END{print n+0}' "$DIR/env")"
# A line break in a value cannot inject a variable: every entry is closed by its own random delimiter.
inj=("${full[@]/APPLE_API_KEY=keyid/APPLE_API_KEY=keyid
EVIL=1}")
run export "${inj[@]}"
# Parsed as the runner does: an entry starts at NAME<<DELIM and ends at the line DELIM.
names=$(awk 'inside { if ($0 == d) inside = 0; next } /<<EOF_/ { split($0, p, "<<"); print p[1]; d = p[2]; inside = 1; next } { print }' "$DIR/env" | tr '\n' ' ')
eq "export: an injected line stays inside its entry" "APPLE_CERTIFICATE APPLE_CERTIFICATE_PASSWORD APPLE_SIGNING_IDENTITY APPLE_API_ISSUER APPLE_API_KEY APPLE_API_KEY_PATH=$DIR/AuthKey.p8 " "$names"

rm -f "$DIR/env"; run export; eq "export: without secrets fails" 1 $?
eq "export: without secrets writes no variable" 0 "$(wc -l < "$DIR/env" | tr -d ' ')"
run cleanup "${full[@]}"; eq "cleanup: succeeds" 0 $?
[ -e "$DIR/AuthKey.p8" ] && fail "cleanup: key file removed" || ok "cleanup: key file removed"
run bogus; eq "unknown command exits 2" 2 $?

# The action runs the macOS steps only for a signing run on macOS, and the key never reaches a run: block.
eq "action: the signing steps run on macOS only" 4 "$(grep -c "inputs.sign-macos == 'true' && runner.os == 'macOS'" "$ACTION")"
grep -A4 '^  sign-macos:' "$ACTION" | grep -q "default: 'false'" && ok "action: default is unsigned" || fail "action: default is unsigned"

[ "$failures" -eq 0 ] && echo "all passed" || { echo "$failures failed"; exit 1; }
