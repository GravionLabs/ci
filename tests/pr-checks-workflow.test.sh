#!/usr/bin/env bash
# Invariants of the reusable workflow .github/workflows/pr-checks.yml, read structurally with yq (mikefarah) and jq,
# plus the aggregate script of the job "PR checks" run against sample `needs` results.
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
for name in readiness adr spec title persistence require-issue; do
  eq "input $name is a boolean defaulting to true" 'boolean true' "$(q ".on.workflow_call.inputs[\"$name\"] | .type + \" \" + (.default | tostring)")"
done
eq "not-ready-labels default" 'needs-refinement,needs-decision' "$(q '.on.workflow_call.inputs["not-ready-labels"].default')"
eq "no secrets" 'null' "$(q '.on.workflow_call.secrets')"

# --- permissions ---
eq "top-level permissions empty" '{}' "$(qj '.permissions')"
eq "readiness permissions" '{"issues":"read","pull-requests":"read"}' "$(qj '.jobs.readiness.permissions')"
eq "adr permissions" '{"contents":"read","issues":"read","pull-requests":"read"}' "$(qj '.jobs.adr.permissions')"
eq "spec permissions" '{"contents":"read","pull-requests":"read"}' "$(qj '.jobs.spec.permissions')"
eq "title permissions" '{"pull-requests":"read"}' "$(qj '.jobs.title.permissions')"
eq "persistence permissions" '{"contents":"read","pull-requests":"read"}' "$(qj '.jobs.persistence.permissions')"
# the retarget job is gone (ci#260): its inputs stay as no-ops, and no job asks for a write permission
eq "no retarget job" 'null' "$(q '.jobs.retarget')"
eq "retarget input is still accepted" 'boolean' "$(q '.on.workflow_call.inputs.retarget.type')"
eq "release-branch input is still accepted" 'string' "$(q '.on.workflow_call.inputs["release-branch"].type')"
eq "no job requests a write permission" 0 "$(q '[.jobs[].permissions | select(. != null) | to_entries[] | select(.value == "write")] | length')"
eq "result needs no retarget" 0 "$(q '[.jobs.result.needs[] | select(. == "retarget")] | length')"
eq "result permissions empty" '{}' "$(qj '.jobs.result.permissions')"
eq "every job sets permissions" 0 "$(q '[.jobs[] | select(has("permissions") | not)] | length')"

# --- untrusted data and checkout ---
# only the workflows job checks out the repository: read-only, no credentials kept
eq "only the workflows job checks out" 'workflows' "$(q '[.jobs | to_entries[] | select([.value.steps[].uses | select(. != null and test("^actions/checkout@"))] | length > 0) | .key] | join(",")')"
eq "the checkout keeps no credentials" 'false' "$(q '.jobs.workflows.steps[0].with["persist-credentials"]')"
eq "workflows job is read-only" '{"contents":"read"}' "$(qj '.jobs.workflows.permissions')"
eq "workflows input is a boolean defaulting to false" 'boolean false' "$(q '.on.workflow_call.inputs.workflows | .type + " " + (.default | tostring)')"
eq "workflows baseline default" '.github/workflows-baseline.json' "$(q '.on.workflow_call.inputs["workflows-baseline"].default')"
eq "changes permissions" '{"pull-requests":"read"}' "$(qj '.jobs.changes.permissions')"
eq "changes runs only with the input" 'inputs.workflows' "$(q '.jobs.changes.if')"
eq "workflows job waits for changes" 'changes' "$(q '.jobs.workflows.needs')"
eq "workflows job skips without a change under .github/" "inputs.workflows && needs.changes.outputs.workflows == 'true'" "$(q '.jobs.workflows.if')"
eq "workflows job uses the workflows action" 'GravionLabs/ci/pr-checks/workflows@v1' "$(q '.jobs.workflows.steps[1].uses')"
eq "no run script expands an expression" 0 "$(q '[.jobs[].steps[].run | select(. != null and test("\$\{\{"))] | length')"
eq "no title/body expressions" 0 "$(grep -cE '\$\{\{[^}]*github\.event\.(issue|pull_request|comment)\.(title|body)' "$WF")"

# --- the aggregate ---
eq "result job name is PR checks" 'PR checks' "$(q '.jobs.result.name')"
eq "result runs always" 'always()' "$(q '.jobs.result.if')"
needs=$(q '.jobs | to_entries | map(select(.key != "result") | .key) | sort | join(",")')
eq "result needs every other job" "$needs" "$(q '.jobs.result.needs | sort | join(",")')"
eq "readiness is skipped by its input" 'inputs.readiness' "$(q '.jobs.readiness.if')"
eq "adr is skipped by its input" 'inputs.adr' "$(q '.jobs.adr.if')"
eq "spec is skipped by its input" 'inputs.spec' "$(q '.jobs.spec.if')"
eq "spec job uses the spec action" 'GravionLabs/ci/pr-checks/spec@v1' "$(q '.jobs.spec.steps[0].uses')"

eq "title is skipped by its input" 'inputs.title' "$(q '.jobs.title.if')"
eq "title job uses the title action" 'GravionLabs/ci/pr-checks/title@v1' "$(q '.jobs.title.steps[0].uses')"
eq "persistence is skipped by its input" 'inputs.persistence' "$(q '.jobs.persistence.if')"
eq "persistence job uses the persistence action" 'GravionLabs/ci/pr-checks/persistence@v1' "$(q '.jobs.persistence.steps[0].uses')"

CALLER="$(dirname "$WF")/pr-checks-caller.yml"
cq() { yq -r "$1" "$CALLER"; }
eq "caller runs on pull_request edited" 'true' "$(cq '.on.pull_request.types | contains(["opened","edited","synchronize","reopened"])')"
eq "caller job id is pr-checks" 'pr-checks' "$(cq '.jobs | keys | .[0]')"
eq "caller uses the local workflow" './.github/workflows/pr-checks.yml' "$(cq '.jobs.pr-checks.uses')"
eq "caller turns readiness on" 'true' "$(cq '.jobs.pr-checks.with.readiness')"
eq "caller keeps adr off" 'false' "$(cq '.jobs.pr-checks.with.adr')"
eq "caller keeps spec off" 'false' "$(cq '.jobs.pr-checks.with.spec')"
eq "caller keeps persistence off" 'false' "$(cq '.jobs.pr-checks.with.persistence')"
# the workflows job stays off here until the release carries pr-checks/workflows (a v1 caller reads the action at @v1)
eq "caller keeps workflows off" 'false' "$(cq '.jobs.pr-checks.with.workflows')"

script=$(q '.jobs.result.steps[0].run')
aggregate() { NEEDS="$1" bash -c "$script" >/dev/null 2>&1; echo $?; }
eq "aggregate passes on success"  0 "$(aggregate '{"readiness":{"result":"success"}}')"
eq "aggregate passes on skipped"  0 "$(aggregate '{"readiness":{"result":"skipped"},"adr":{"result":"success"}}')"
eq "aggregate fails on failure"   1 "$(aggregate '{"readiness":{"result":"failure"}}')"
eq "aggregate fails on cancelled" 1 "$(aggregate '{"readiness":{"result":"success"},"adr":{"result":"cancelled"}}')"

echo
echo "$((total - failures))/$total passed"
[ "$failures" -eq 0 ]
