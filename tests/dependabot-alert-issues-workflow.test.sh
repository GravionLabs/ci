#!/usr/bin/env bash
# Invariants of the reusable workflow dependabot-alert-issues.yml (#386): the token reads Dependabot alerts and writes
# issues, nothing else; without the CI app the run fails. Run: bash tests/dependabot-alert-issues-workflow.test.sh
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd)
W="$ROOT/.github/workflows/dependabot-alert-issues.yml"
ACTION="$ROOT/security/dependabot-issues/action.yml"
failures=0 total=0
ok()   { total=$((total + 1)); echo "ok   - $1"; }
fail() { total=$((total + 1)); failures=$((failures + 1)); echo "FAIL - $1"; }
eq()   { if [ "$2" = "$3" ]; then ok "$1"; else fail "$1 (expected '$2', got '$3')"; fi; }
q()    { yq -r "$1" "$W"; }
command -v yq >/dev/null || { echo "yq is required"; exit 1; }

J='.jobs["dependabot-alert-issues"]'
step() { q "$J.steps[] | select($1) | $2"; }

eq "only workflow_call" workflow_call "$(q '.on | keys | join(",")')"
eq "no permission for the workflow" 0 "$(q '.permissions | length')"
eq "no permission for the GITHUB_TOKEN of the job" 0 "$(q "$J.permissions | length")"
eq "one job" 1 "$(q '.jobs | length')"
eq "the token has exactly these permissions" "permission-issues=write permission-vulnerability-alerts=read" \
  "$(step '.id == "app-token"' '.with | to_entries | .[] | select(.key | test("^permission-")) | .key + "=" + .value' | sort | tr '\n' ' ' | sed 's/ $//')"
eq "the token is for the calling repository only" '${{ github.event.repository.name }}' "$(step '.id == "app-token"' '.with.repositories')"
eq "the action gets the app token" '${{ steps.app-token.outputs.token }}' "$(step '.uses == "GravionLabs/ci/security/dependabot-issues@v1"' '.with.token')"
eq "no github.token and no PAT" 0 "$(grep -v '^ *#' "$W" | grep -cE 'github\.token|secrets\.(GITHUB_TOKEN|GH_PAT|PROJECT_TOKEN)')"
eq "a caller without the app fails" "steps.app.outputs.present != 'true'" "$(step '.name == "Require CI app"' '.if')"
step '.name == "Require CI app"' '.run' | bash >/dev/null 2>&1
eq "the Require CI app step exits 1" 1 "$?"
eq "nothing is allowed to fail" 0 "$(q '[.. | select(type == "!!map" and has("continue-on-error"))] | length')"
eq "runs are serialized" false "$(q "$J.concurrency[\"cancel-in-progress\"]")"
eq "no checkout" 0 "$(grep -c 'actions/checkout' "$W")"
eq "environment of the app keys" '${{ inputs.app-environment }}' "$(q "$J.environment")"
eq "the action has no default token" null "$(yq -r '.inputs.token.default' "$ACTION")"

echo "$((total - failures))/$total passed"
[ "$failures" -eq 0 ]
