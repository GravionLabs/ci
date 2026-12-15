#!/usr/bin/env bash
# Tests renovate/check-result/check.sh (#358): a Renovate run that ends with another result than "done" fails.
# Run: bash tests/renovate-check-result.test.sh (needs jq)
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd)
SCRIPT="$ROOT/renovate/check-result/check.sh"
failures=0 total=0
ok()   { total=$((total + 1)); echo "ok   - $1"; }
fail() { total=$((total + 1)); failures=$((failures + 1)); echo "FAIL - $1"; }
eq()   { if [ "$2" = "$3" ]; then ok "$1"; else fail "$1 (expected '$2', got '$3')"; fi; }
has()  { if grep -qF -- "$2" "$3"; then ok "$1"; else fail "$1 (no '$2' in $(cat "$3"))"; fi; }

DIR=$(mktemp -d)
trap 'rm -rf "$DIR"' EXIT
run() { : > "$DIR/summary"; LOG_FILE="$1" GITHUB_STEP_SUMMARY="$DIR/summary" bash "$SCRIPT" >"$DIR/out" 2>&1; }

# Lines as Renovate 44 writes them with LOG_FILE (bunyan JSON, one record per line).
started='{"name":"renovate","level":30,"msg":"Repository started","repository":"GravionLabs/nixe"}'
finished() { printf '{"name":"renovate","level":30,"repository":"%s","cloned":true,"result":"%s","status":"onboarded","msg":"Repository finished"}\n' "$1" "$2"; }

{ echo "$started"; finished GravionLabs/nixe done; } > "$DIR/done.ndjson"
run "$DIR/done.ndjson"; eq "result done passes" 0 $?
has "summary names repository and result" '| `GravionLabs/nixe` | `done` |' "$DIR/summary"

# The failure of #358: the branch is pushed, setting its commit status fails, Renovate aborts and still exits 0.
{
  echo "$started"
  echo '{"name":"renovate","level":40,"repository":"GravionLabs/nixe","msg":"Cannot access vulnerability alerts. Please ensure permissions have been granted."}'
  echo '{"name":"renovate","level":40,"repository":"GravionLabs/nixe","branch":"renovate/all-non-major","packageFile":"package.json","msg":"Could not re-extract the packageFile after updating it"}'
  echo '{"name":"renovate","level":30,"repository":"GravionLabs/nixe","msg":"Repository has changed during renovation - aborting"}'
  finished GravionLabs/nixe repository-changed
} > "$DIR/changed.ndjson"
run "$DIR/changed.ndjson"; eq "result repository-changed fails" 1 $?
has "error names the result" 'Renovate ended GravionLabs/nixe with result "repository-changed"' "$DIR/out"
has "warnings are listed as hints" 'WARN: Could not re-extract the packageFile after updating it (branch=renovate/all-non-major)' "$DIR/out"
has "summary shows the failed result" '| `GravionLabs/nixe` | `repository-changed` |' "$DIR/summary"

{ finished GravionLabs/a done; finished GravionLabs/b external-host-error; } > "$DIR/mixed.ndjson"
run "$DIR/mixed.ndjson"; eq "one repository not done fails the run" 1 $?
has "the failing repository is named" 'GravionLabs/b with result "external-host-error"' "$DIR/out"

run "$DIR/missing.ndjson"; eq "missing log file fails" 1 $?
has "missing log names LOG_FILE" 'No Renovate log at' "$DIR/out"

echo "$started" > "$DIR/unfinished.ndjson"
run "$DIR/unfinished.ndjson"; eq "log without Repository finished fails" 1 $?

{ echo ' INFO: Repository finished (pretty format)'; finished GravionLabs/nixe done; } > "$DIR/noise.ndjson"
run "$DIR/noise.ndjson"; eq "non-JSON lines are skipped" 0 $?

echo
echo "$((total - failures))/$total passed"
[ "$failures" -eq 0 ]
