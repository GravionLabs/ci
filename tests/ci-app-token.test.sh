#!/usr/bin/env bash
# The GitHub App token wiring (#127): every workflow that used GH_PAT mints a token with actions/create-github-app-token
# (SHA-pinned with a version comment) and keeps a github.token fallback. Run: bash tests/ci-app-token.test.sh
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd)
W="$ROOT/.github/workflows"
failures=0 total=0
ok()   { total=$((total + 1)); echo "ok   - $1"; }
fail() { total=$((total + 1)); failures=$((failures + 1)); echo "FAIL - $1"; }
eq()   { if [ "$2" = "$3" ]; then ok "$1"; else fail "$1 (expected '$2', got '$3')"; fi; }
q()    { yq -r "$1" "$2"; }
command -v yq >/dev/null || { echo "yq is required"; exit 1; }

PIN='actions/create-github-app-token@64ab729a6294000f5aa4a4bc0b73d1f32bc45510'
APP_ID='${{ secrets.CI_APP_ID }}'
KEY='${{ secrets.CI_APP_PRIVATE_KEY }}'
TOKEN_FALLBACK='${{ steps.app-token.outputs.token || github.token }}'

for f in nuget-package python-package docker-package tauri-app release-branch; do
  file="$W/$f.yml"
  step='.. | select(has("id") and .id == "app-token")'
  eq "$f: mints the token with the pinned action" "$PIN" "$(q "[$step | .uses] | .[0]" "$file")"
  grep -qE "uses: actions/create-github-app-token@[0-9a-f]{40} # v[0-9]+\.[0-9]+\.[0-9]+$" "$file" && ok "$f: pin carries a version comment" || fail "$f: pin carries a version comment"
  eq "$f: app-id" "$APP_ID" "$(q "[$step | .with[\"app-id\"]] | .[0]" "$file")"
  eq "$f: private-key" "$KEY" "$(q "[$step | .with[\"private-key\"]] | .[0]" "$file")"
  # tauri-app also has a recreate-branch step (#138) that runs only with that input set; every app-token step must still require the secrets
  conds="$(q "[$step | .if] | .[]" "$file" | sed -E "s/^\\$\\{\\{ inputs\\.recreate-branch != '' && (.*) \\}\\}$/\\1/" | sort -u)"
  eq "$f: only when both secrets are set" "steps.app.outputs.present == 'true'" "$conds"
  eq "$f: CI_APP_ID is an optional secret" false "$(q '.on.workflow_call.secrets.CI_APP_ID.required' "$file")"
  eq "$f: CI_APP_PRIVATE_KEY is an optional secret" false "$(q '.on.workflow_call.secrets.CI_APP_PRIVATE_KEY.required' "$file")"
  eq "$f: GH_PAT stays an optional (ignored) secret" false "$(q '.on.workflow_call.secrets.GH_PAT.required' "$file")"
done

# GH_PAT fallback removed (#245): the secret stays declared (callers that still pass it do not fail) but no code reads it
for f in nuget-package python-package docker-package tauri-app release-branch; do
  eq "$f: no GH_PAT read in the code" 0 "$(grep -v '^ *#' "$W/$f.yml" | grep -c 'secrets\.GH_PAT')"
  eq "$f: GH_PAT is declared as ignored" 1 "$(q '.on.workflow_call.secrets.GH_PAT.description | test("ignored") | if . then 1 else 0 end' "$W/$f.yml")"
  eq "$f: a caller without the app gets an error" 1 "$(q '[.. | select(has("name") and .name == "Require CI app")] | length | if . > 0 then 1 else 0 end' "$W/$f.yml")"
done
for f in nuget-package python-package docker-package tauri-app; do
  eq "$f: token is app, else github.token" "$TOKEN_FALLBACK" "$(q '[.. | select(has("token")) | .token] | map(select(test("app-token"))) | unique | .[0]' "$W/$f.yml")"
done
eq "release-branch: release-pr token is the app token only" '${{ steps.app-token.outputs.token }}' "$(q '.jobs[].steps[] | select(.uses == "GravionLabs/ci/versioning/release-pr@v1") | .with.token' "$W/release-branch.yml")"

# ci.yml: the app, else github.token (this repository has no GH_PAT any more)
eq "ci.yml: release token is app, else github.token" '${{ steps.app-token.outputs.token || github.token }}' "$(q '.jobs.release.steps[] | select(.uses == "./versioning/gh-release") | .with.token' "$W/ci.yml")"
eq "ci.yml: mints the token" "$PIN" "$(q '.jobs.release.steps[] | select(.id == "app-token") | .uses' "$W/ci.yml")"
# the major tag is moved with the app token (#249): the app is created, and required, before the tag steps
R='.jobs.release.steps'
idx() { q "[$R | to_entries[] | select($1) | .key] | .[0]" "$W/ci.yml"; }
eq "ci.yml: move-major-tag pushes with the app token" '${{ steps.app-token.outputs.token }}' "$(q "$R[] | select(.uses == \"./versioning/move-major-tag\") | .with.token" "$W/ci.yml")"
[ "$(idx '.value.id == "app-token"')" -lt "$(idx '.value.uses == "./versioning/move-major-tag"')" ] && ok "ci.yml: the app token exists before the major tag moves" || fail "ci.yml: the app token exists before the major tag moves"
[ "$(idx '.value.id == "app-token"')" -lt "$(idx '.value.uses == "./versioning/create-version-tag"')" ] && ok "ci.yml: the release stops without the app before it tags" || fail "ci.yml: the release stops without the app before it tags"
eq "ci.yml: a release without the app fails with a message" "steps.app.outputs.present != 'true'" "$(q "$R[] | select(.name == \"Require CI app\") | .if" "$W/ci.yml")"
eq "ci.yml: no GH_PAT in the code" 0 "$(grep -v '^ *#' "$W/ci.yml" | grep -c GH_PAT)"

# renovate runs as the app
eq "renovate: mints the token" "$PIN" "$(q '.jobs.renovate.steps[] | select(.id == "app-token") | .uses' "$W/renovate.yml")"
eq "renovate: uses the app token" '${{ steps.app-token.outputs.token }}' "$(q '.jobs.renovate.steps[] | select(.uses | test("^renovatebot/")) | .with.token' "$W/renovate.yml")"
eq "renovate: no GH_PAT in the code" 0 "$(grep -v '^ *#' "$W/renovate.yml" | grep -c GH_PAT)"
# without a repository Renovate ends green and does nothing (#250)
eq "renovate: names its repository" '${{ github.repository }}' "$(q '.jobs.renovate.steps[] | select(.uses | test("^renovatebot/")) | .env.RENOVATE_REPOSITORIES' "$W/renovate.yml")"
# Renovate sets commit statuses on its branch; without the permission it aborts with "repository-changed" (#358)
eq "renovate: may set commit statuses" write "$(q '.jobs.renovate.steps[] | select(.id == "app-token") | .with["permission-statuses"]' "$W/renovate.yml")"
# vulnerabilityAlerts needs the Dependabot alerts; without them every run warns "Cannot access vulnerability alerts" (#365)
eq "renovate: may read the Dependabot alerts" read "$(q '.jobs.renovate.steps[] | select(.id == "app-token") | .with["permission-vulnerability-alerts"]' "$W/renovate.yml")"
# a run that ends with another result than "done" fails (#358)
RLOG=$(q '.jobs.renovate.steps[] | select(.uses | test("^renovatebot/")) | .env.LOG_FILE' "$W/renovate.yml")
eq "renovate: writes a JSON log under the mounted /tmp" /tmp/renovate-log.ndjson "$RLOG"
eq "renovate: LOG_FILE reaches the container" LOG_FILE "$(q '.jobs.renovate.steps[] | select(.uses | test("^renovatebot/")) | .with["additional-env-list"]' "$W/renovate.yml" | grep -x LOG_FILE)"
eq "renovate: checks the result on that log" "$RLOG" "$(q '.jobs.renovate.steps[] | select(.uses == "./renovate/check-result") | .with["log-file"]' "$W/renovate.yml")"
eq "renovate: the check runs after a failed step" '${{ !cancelled() }}' "$(q '.jobs.renovate.steps[] | select(.uses == "./renovate/check-result") | .if' "$W/renovate.yml")"
eq "renovate: log level is an input" '${{ inputs.log-level || '"'"'info'"'"' }}' "$(q '.jobs.renovate.steps[] | select(.uses | test("^renovatebot/")) | .env.LOG_LEVEL' "$W/renovate.yml")"

# the project callers pass only PROJECT_TOKEN (a GitHub App cannot write to a user-owned project)
for f in issue-events project-needs; do
  eq "$f.yml: no GH_PAT in the code" 0 "$(grep -v '^ *#' "$W/$f.yml" | grep -c GH_PAT)"
done

# every app token names its scope (#313): the calling repository and the permissions the job needs
for file in "$W"/*.yml; do
  f=$(basename "$file" .yml)
  steps="$(q '[.. | select(type == "!!map" and has("uses") and (.uses | test("^actions/create-github-app-token@")))] | length' "$file")"
  [ "$steps" -gt 0 ] || continue
  eq "$f: every app token has owner" "$steps" "$(q '[.. | select(type == "!!map" and has("uses") and (.uses | test("^actions/create-github-app-token@"))) | select(.with.owner != null)] | length' "$file")"
  eq "$f: every app token has repositories" "$steps" "$(q '[.. | select(type == "!!map" and has("uses") and (.uses | test("^actions/create-github-app-token@"))) | select(.with.repositories != null)] | length' "$file")"
  eq "$f: every app token has a permission-* input" "$steps" "$(q '[.. | select(type == "!!map" and has("uses") and (.uses | test("^actions/create-github-app-token@"))) | select(.with | keys | map(select(test("^permission-"))) | length > 0)] | length' "$file")"
done

echo "$((total - failures))/$total passed"
[ "$failures" -eq 0 ]
