#!/usr/bin/env bash
# Invariants of the reusable workflow .github/workflows/pages.yml (VitePress or Astro sites), read structurally with yq (mikefarah).
# Run: bash tests/pages-workflow.test.sh [path/to/pages.yml]   (default: .github/workflows/pages.yml)
# The output folder is set by a step whose run script tests for an Astro config in $SITE_PATH: dist when one exists,
# else .vitepress/dist. That step writes it as the output `folder` (relative to site-path); the upload uses that output.
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd)
WF=${1:-$ROOT/.github/workflows/pages.yml}
failures=0 total=0

ok()   { total=$((total + 1)); echo "ok   - $1"; }
fail() { total=$((total + 1)); failures=$((failures + 1)); echo "FAIL - $1"; }
eq()   { if [ "$2" = "$3" ]; then ok "$1"; else fail "$1 (expected '$2', got '$3')"; fi; }
q()    { yq -r "$1" "$WF"; }

command -v yq >/dev/null || { echo "yq is required"; exit 1; }
if [ ! -f "$WF" ]; then
  echo "FAIL - $WF does not exist: pages.yml is not written yet"
  exit 1
fi

# Inputs and defaults (same contract as vitepress-pages.yml)
eq "inputs" 'deploy,package-manager,pre-build,site-path' "$(q '.on.workflow_call.inputs | keys | sort | join(",")')"
eq "site-path default" 'site' "$(q '.on.workflow_call.inputs["site-path"].default')"
eq "package-manager default" 'npm' "$(q '.on.workflow_call.inputs["package-manager"].default')"
eq "pre-build optional, empty default" '' "$(q '.on.workflow_call.inputs["pre-build"].default')"
eq "deploy is a boolean defaulting to true" 'boolean true' "$(q '.on.workflow_call.inputs.deploy | .type + " " + (.default | tostring)')"
eq "no required input" 0 "$(q '[.on.workflow_call.inputs[] | select(.required == true)] | length')"

# Permissions and deploy condition
eq "top-level permissions" 'read' "$(q '.permissions.contents')"
eq "deploy permissions" 'pages: write id-token: write' "$(q '.jobs.deploy.permissions | "pages: " + .pages + " id-token: " + .["id-token"]')"
eq "deploy environment" 'github-pages' "$(q '.jobs.deploy.environment.name')"
eq "deploy needs build" 'build' "$(q '.jobs.deploy.needs')"
DEPLOY="inputs.deploy && github.event_name == 'push' && github.ref == 'refs/heads/main'"
eq "deploy only on push to main with deploy" "$DEPLOY" "$(q '.jobs.deploy.if')"
upload_step='.jobs.build.steps[] | select(.uses != null and (.uses | test("upload-pages-artifact")))'
eq "upload only on push to main with deploy" "$DEPLOY" "$(q "$upload_step | .if")"

# Concurrency: deploy runs share one group and are never cancelled; every other run cancels its own earlier run
eq "deploy runs share the group pages-deploy, others use their ref" "\${{ ($DEPLOY) && 'deploy' || github.ref }}" "$(q '.concurrency.group' | sed 's/^pages-//')"
eq "only non-deploy runs cancel" "\${{ !($DEPLOY) }}" "$(q '.concurrency["cancel-in-progress"]')"

# Pins and expressions
eq "third-party actions pinned to SHAs" 0 "$(q '[.jobs[].steps[].uses | select(. != null and (test("@[0-9a-f]{40}( |$)") | not))] | length')"
eq "no input expanded in a run script" 0 "$(q '[.jobs[].steps[].run | select(. != null and test("\$\{\{"))] | length')"

# SITE_BASE: https://<owner>.github.io/<repository>/
eq "SITE_BASE" '/${{ github.event.repository.name }}/' "$(q '.jobs.build.env.SITE_BASE')"

# Output folder: the step that tests for an Astro config
astro_step='.jobs.build.steps[] | select(.run != null and (.run | test("astro[.]config")))'
astro_id=$(q "$astro_step | .id")
if [ -n "$astro_id" ] && [ "$astro_id" != null ]; then ok "astro config step has an id"; else fail "astro config step has an id"; fi
astro_run=$(q "$astro_step | .run")
[ -n "$astro_run" ] || astro_run=':'

# The upload reads that step's output, and runs after it
upload_path=$(q "$upload_step | .with.path")
case "$upload_path" in
  *"inputs.site-path"*"steps.$astro_id.outputs.folder"*) ok "upload path is site-path plus the output of the astro step" ;;
  *) fail "upload path is site-path plus the output of the astro step (got '$upload_path')" ;;
esac
astro_index=$(q '[.jobs.build.steps | to_entries[] | select(.value.run != null and (.value.run | test("astro[.]config"))) | .key] | .[0]')
upload_index=$(q '[.jobs.build.steps | to_entries[] | select(.value.uses != null and (.value.uses | test("upload-pages-artifact"))) | .key] | .[0]')
if [ -n "$astro_index" ] && [ "$astro_index" != null ] && [ "$astro_index" -lt "$upload_index" ]; then
  ok "astro output step runs before the upload"
else
  fail "astro output step runs before the upload"
fi

# Behavior of the output step: dist with an Astro config in site-path, else .vitepress/dist.
run_folder() { # <repo dir> -> the GITHUB_OUTPUT lines
  local out; out=$(mktemp)
  (cd "$1" && SITE_PATH=site GITHUB_OUTPUT="$out" bash -c "$astro_run") || echo "exit=$?" >>"$out"
  cat "$out"; rm -f "$out"
}
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/mjs/site" "$tmp/ts/site" "$tmp/vp/site" "$tmp/root/site"
touch "$tmp/mjs/site/astro.config.mjs" "$tmp/ts/site/astro.config.ts" "$tmp/vp/site/index.md" "$tmp/root/astro.config.mjs"
eq "astro.config.mjs in site-path gives dist" 'folder=dist' "$(run_folder "$tmp/mjs")"
eq "astro.config.ts in site-path gives dist" 'folder=dist' "$(run_folder "$tmp/ts")"
eq "no astro config gives .vitepress/dist" 'folder=.vitepress/dist' "$(run_folder "$tmp/vp")"
eq "astro config outside site-path is ignored" 'folder=.vitepress/dist' "$(run_folder "$tmp/root")"

echo "$((total - failures))/$total passed"
[ "$failures" -eq 0 ]
