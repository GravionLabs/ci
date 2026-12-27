#!/usr/bin/env bash
# Invariants of the reusable workflow .github/workflows/pr-checks.yml, read structurally with yq (mikefarah) and jq,
# plus the conditions of its steps and the script that looks for changed files under .github/ (stub gh).
# Run: bash tests/pr-checks-workflow.test.sh
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd)
WF="$ROOT/.github/workflows/pr-checks.yml"
failures=0 total=0

ok()   { total=$((total + 1)); echo "ok   - $1"; }
fail() { total=$((total + 1)); failures=$((failures + 1)); echo "FAIL - $1"; }
eq()   { if [ "$2" = "$3" ]; then ok "$1"; else fail "$1 (expected '$2', got '$3')"; fi; }
q()    { yq -r "$1" "$WF"; }
qj()   { yq -o=json -I=0 "$1" "$WF"; }

command -v yq >/dev/null || { echo "yq is required"; exit 1; }
command -v jq >/dev/null || { echo "jq is required"; exit 1; }

# --- inputs ---
eq "inputs" 'adr,not-ready-labels,persistence,readiness,release-branch,require-issue,retarget,spec,title,workflows,workflows-baseline' "$(q '.on.workflow_call.inputs | keys | sort | join(",")')"
input() { q ".on.workflow_call.inputs[\"$1\"] | .type + \" \" + (.default | tostring)"; }
for name in readiness adr spec title persistence require-issue retarget; do
  eq "input $name is a boolean defaulting to true" 'boolean true' "$(input "$name")"
done
eq "input workflows is a boolean defaulting to false" 'boolean false' "$(input workflows)"
eq "input workflows-baseline default" 'string .github/workflows-baseline.json' "$(input workflows-baseline)"
eq "input not-ready-labels default" 'string needs-refinement,needs-decision' "$(input not-ready-labels)"
eq "input release-branch default" 'string release/next' "$(input release-branch)"
eq "no input is required" 0 "$(q '[.on.workflow_call.inputs[] | select(.required != false)] | length')"
eq "no secrets" 'null' "$(q '.on.workflow_call.secrets')"

# --- one job ---
eq "one job" 'checks' "$(q '.jobs | keys | join(",")')"
eq "job name is PR checks" 'PR checks' "$(q '.jobs.checks.name')"
eq "the job always runs" 'null' "$(q '.jobs.checks.if')"
eq "the job needs no other job" 'null' "$(q '.jobs.checks.needs')"

# --- permissions ---
eq "top-level permissions empty" '{}' "$(qj '.permissions')"
eq "job permissions" '{"contents":"read","issues":"read","pull-requests":"read"}' "$(qj '.jobs.checks.permissions')"

# --- the steps: one per check, in this order, each with its own name, condition and action ---
steps=$(q '.jobs.checks.steps | length')
eq "number of steps" 8 "$steps"
step() { # index name condition uses
  eq "step $1 name" "$2" "$(q ".jobs.checks.steps[$1].name")"
  eq "step '$2' condition" "\${{ !cancelled() && $3 }}" "$(q ".jobs.checks.steps[$1].if")"
  eq "step '$2' uses" "$4" "$(q ".jobs.checks.steps[$1].uses")"
}
CHECKOUT='actions/checkout@11d5960a326750d5838078e36cf38b85af677262'
step 0 'Readiness: the closed issues are ready' 'inputs.readiness' 'GravionLabs/ci/pr-checks/readiness@v1'
step 1 'ADR: the decision is recorded' 'inputs.adr' 'GravionLabs/ci/pr-checks/adr@v1'
step 2 'Spec: the mapped spec changes with the code' 'inputs.spec' 'GravionLabs/ci/pr-checks/spec@v1'
step 3 'Title: Conventional Commit title and commits' 'inputs.title' 'GravionLabs/ci/pr-checks/title@v1'
step 4 'Persistence: no background persistence' 'inputs.persistence' 'GravionLabs/ci/pr-checks/persistence@v1'
step 5 'Workflows: look for changed files under .github/' 'inputs.workflows' 'null'
step 6 'Workflows: check out the repository' "inputs.workflows && steps.files.outputs.workflows == 'true'" "$CHECKOUT"
step 7 'Workflows: lint against the baseline' "steps.checkout.outcome == 'success'" 'GravionLabs/ci/pr-checks/workflows@v1'
# a failed step turns the job red; `!cancelled()` above lets the later ones run all the same
eq "no step hides a failure" 0 "$(q '[.jobs.checks.steps[] | select(has("continue-on-error"))] | length')"
eq "the job hides no failure" 'null' "$(q '.jobs.checks["continue-on-error"]')"

# --- the inputs of the checks ---
eq "readiness inputs" '{"not-ready-labels":"${{ inputs.not-ready-labels }}","require-issue":"${{ inputs.require-issue }}","token":"${{ github.token }}"}' "$(qj '.jobs.checks.steps[0].with')"
for i in 1 2 3 4; do
  eq "step $i gets the token only" '{"token":"${{ github.token }}"}' "$(qj ".jobs.checks.steps[$i].with")"
done
eq "lint gets the baseline" '{"baseline":"${{ inputs.workflows-baseline }}"}' "$(qj '.jobs.checks.steps[7].with')"

# --- untrusted data and checkout ---
eq "nothing else checks out" 1 "$(q '[.jobs[].steps[] | select(.uses != null and (.uses | test("^actions/checkout@")))] | length')"
eq "the checkout keeps no credentials" 'false' "$(q '.jobs.checks.steps[6].with["persist-credentials"]')"
eq "the changed files step has the id the checkout reads" 'files' "$(q '.jobs.checks.steps[5].id')"
eq "the checkout step has the id the lint reads" 'checkout' "$(q '.jobs.checks.steps[6].id')"
eq "no run script expands an expression" 0 "$(q '[.jobs[].steps[].run | select(. != null and test("\$\{\{"))] | length')"
eq "no title/body expressions" 0 "$(grep -cE '\$\{\{[^}]*github\.event\.(issue|pull_request|comment)\.(title|body)' "$WF")"

# --- the changed files script, against a stub gh ---
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
printf '#!/usr/bin/env bash\nprintf "%%s\\n" $FILES\n' > "$tmp/gh"
chmod +x "$tmp/gh"
script=$(q '.jobs.checks.steps[5].run')
changed() {
  : > "$tmp/out"
  PATH="$tmp:$PATH" FILES="$1" REPO=o/r PR=1 GITHUB_OUTPUT="$tmp/out" bash -c "$script" >/dev/null 2>&1
  cat "$tmp/out"
}
eq "a file under .github/ starts the lint" 'workflows=true' "$(changed 'README.md .github/workflows/a.yml')"
eq "no file under .github/ skips the lint" 'workflows=false' "$(changed 'README.md docs/.github.md')"

CALLER="$(dirname "$WF")/pr-checks-caller.yml"
cq() { yq -r "$1" "$CALLER"; }
eq "caller runs on pull_request edited" 'true' "$(cq '.on.pull_request.types | contains(["opened","edited","synchronize","reopened"])')"
eq "caller job id is pr-checks" 'pr-checks' "$(cq '.jobs | keys | .[0]')"
eq "caller uses the local workflow" './.github/workflows/pr-checks.yml' "$(cq '.jobs.pr-checks.uses')"
eq "caller turns readiness on" 'true' "$(cq '.jobs.pr-checks.with.readiness')"
eq "caller keeps adr off" 'false' "$(cq '.jobs.pr-checks.with.adr')"
eq "caller keeps spec off" 'false' "$(cq '.jobs.pr-checks.with.spec')"
eq "caller keeps persistence off" 'false' "$(cq '.jobs.pr-checks.with.persistence')"
# the workflows check stays off here until the release carries pr-checks/workflows (a v1 caller reads the action at @v1)
eq "caller keeps workflows off" 'false' "$(cq '.jobs.pr-checks.with.workflows')"

echo
echo "$((total - failures))/$total passed"
[ "$failures" -eq 0 ]
