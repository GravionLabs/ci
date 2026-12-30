#!/usr/bin/env bash
# The shared Renovate presets (#241, #326, #365): default.json holds releases back for 7 days, pins action digests (not those of
# GravionLabs/ci, #287), exempts security fixes, GravionLabs/ci itself, the helix packages (#253) and agent-scripts (#374); this repository extends it and npm has the same age on install.
# Run: bash tests/renovate-preset.test.sh
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd)
failures=0 total=0
ok()   { total=$((total + 1)); echo "ok   - $1"; }
fail() { total=$((total + 1)); failures=$((failures + 1)); echo "FAIL - $1"; }
eq()   { if [ "$2" = "$3" ]; then ok "$1"; else fail "$1 (expected '$2', got '$3')"; fi; }
command -v jq >/dev/null || { echo "jq is required"; exit 1; }
P="$ROOT/default.json"
R="$ROOT/renovate.json"

eq "preset: minimum release age" "7 days" "$(jq -r '.minimumReleaseAge' "$P")"
eq "preset: a version that is too young is not proposed" "strict" "$(jq -r '.internalChecksFilter' "$P")"
eq "preset: action digests are pinned" true "$(jq -r '.extends | index("helpers:pinGitHubActionDigests") != null' "$P")"
eq "preset: security fixes are not held back" null "$(jq -r '.vulnerabilityAlerts | if has("minimumReleaseAge") then .minimumReleaseAge else "missing" end' "$P")"
own='.packageRules[] | select((.matchPackageNames // []) | index("GravionLabs/ci") != null)'
eq "preset: GravionLabs/ci is exempt from the age" null "$(jq -r "$own | if has(\"minimumReleaseAge\") then .minimumReleaseAge else \"missing\" end" "$P")"
eq "preset: GravionLabs/ci gets no digest pin" false "$(jq -r "$own | .pinDigests" "$P")"
eq "preset: the exemption covers the action paths" true "$(jq -r "$own | .matchPackageNames | index(\"GravionLabs/ci/**\") != null" "$P")"
helix='.packageRules[] | select((.matchPackageNames // []) | index("@gravionlabs/helix-*") != null)'
eq "preset: the helix packages are exempt from the age" null "$(jq -r "$helix | if has(\"minimumReleaseAge\") then .minimumReleaseAge else \"missing\" end" "$P")"
eq "preset: the helix rule is for the npm datasource" '["npm"]' "$(jq -c "$helix | .matchDatasources" "$P")"
eq "preset: the helix rule matches nothing but @gravionlabs/helix-*" '["@gravionlabs/helix-*"]' "$(jq -c "$helix | .matchPackageNames" "$P")"
scripts='.packageRules[] | select((.matchPackageNames // []) | index("GravionLabs/agent-scripts") != null)'
eq "preset: agent-scripts is exempt from the age" null "$(jq -r "$scripts | if has(\"minimumReleaseAge\") then .minimumReleaseAge else \"missing\" end" "$P")"
eq "preset: the agent-scripts rule is for the github-tags datasource" '["github-tags"]' "$(jq -c "$scripts | .matchDatasources" "$P")"
eq "preset: the agent-scripts rule matches nothing but the repository" '["GravionLabs/agent-scripts"]' "$(jq -c "$scripts | .matchPackageNames" "$P")"
eq "preset: the agent-scripts rule says it is own code" true "$(jq -r "$scripts | .description | test(\"[Oo]wn code\")" "$P")"
eq "preset: only GravionLabs/ci, the helix packages and agent-scripts are exempt from the age" 3 "$(jq -r '[.packageRules[] | select(has("minimumReleaseAge") and .minimumReleaseAge == null)] | length' "$P")"
eq "preset: the helix rule says it is own code" true "$(jq -r "$helix | .description | test(\"[Oo]wn code\")" "$P")"
ts='.packageRules[] | select((.matchPackageNames // []) | index("typescript") != null)'
eq "preset: typescript stays in the range Angular supports" "<6.1" "$(jq -r "$ts | .allowedVersions" "$P")"
eq "preset: the typescript rule is for the npm datasource" '["npm"]' "$(jq -c "$ts | .matchDatasources" "$P")"
eq "preset: the typescript rule matches nothing but typescript" '["typescript"]' "$(jq -c "$ts | .matchPackageNames" "$P")"
eq "preset: at most two open pull requests" 2 "$(jq -r '.prConcurrentLimit' "$P")"
eq "preset: no base branch (the default branch)" null "$(jq -r '.baseBranchPatterns' "$P")"
eq "preset: no schedule, labels or automerge (the repository decides)" 0 "$(jq -r '[.schedule, .labels, .automerge] | map(select(. != null)) | length' "$P")"

X="$ROOT/release-next.json"
group='all non-major dependencies'
eq "release-next: pull requests target release/next" '["release/next"]' "$(jq -c '.baseBranchPatterns' "$X")"
eq "release-next: one group for every non-major update" '["minor","patch","pin","digest"]' "$(jq -c --arg g "$group" '[.packageRules[] | select(.groupName == $g)][0].matchUpdateTypes' "$X")"
eq "release-next: no major in the non-major group" 0 "$(jq -r --arg g "$group" '[.packageRules[] | select(.groupName == $g) | .matchUpdateTypes[]? | select(. == "major")] | length' "$X")"
majors='all major dependencies'
eq "release-next: one group for every major update (#365)" '["major"]' "$(jq -c --arg g "$majors" '[.packageRules[] | select(.groupName == $g)][0].matchUpdateTypes' "$X")"
eq "release-next: the majors' branch" all-major "$(jq -r --arg g "$majors" '[.packageRules[] | select(.groupName == $g)][0].groupSlug' "$X")"
# a minor below 1.0 is breaking, so it joins the majors (#406)
zero='[.packageRules | to_entries[] | select(.value | has("matchCurrentVersion"))]'
eq "release-next: one rule for dependencies below 1.0" 1 "$(jq -r "$zero | length" "$X")"
eq "release-next: below 1.0 only a minor joins the majors, not a patch, pin or digest" '["minor"]' "$(jq -c "$zero[0].value.matchUpdateTypes" "$X")"
eq "release-next: the rule below 1.0 holds for every package manager" '["description","groupName","groupSlug","matchCurrentVersion","matchUpdateTypes"]' "$(jq -c "$zero[0].value | keys" "$X")"
eq "release-next: a minor below 1.0 is in the group of the majors" "$majors" "$(jq -r "$zero[0].value.groupName" "$X")"
eq "release-next: a minor below 1.0 is on the branch of the majors (Renovate adds major- to a major only)" "major-$(jq -r --arg g "$majors" '[.packageRules[] | select(.groupName == $g)][0].groupSlug' "$X")" "$(jq -r "$zero[0].value.groupSlug" "$X")"
eq "release-next: the rule below 1.0 says why" true "$(jq -r "$zero[0].value.description | test(\"Below 1.0\")" "$X")"
eq "release-next: the rule below 1.0 comes after the non-major group (the last match wins)" true "$(jq -r --arg g "$group" "$zero[0].key > ([.packageRules | to_entries[] | select(.value.groupName == \$g)][0].key)" "$X")"
current=$(jq -r "$zero[0].value.matchCurrentVersion" "$X")
current=${current#/}; current=${current%/}
for v in 0.10.8 0.5 '^0.5.0' '~0.5' '>=0.5, <0.6' v0.3.1; do
  eq "release-next: $v is below 1.0" true "$(jq -rn --arg v "$v" --arg re "$current" '$v | test($re)')"
done
for v in 1.0.0 10.2.0 '^1.0' v2.0.1 2026.10.0; do
  eq "release-next: $v is not below 1.0" false "$(jq -rn --arg v "$v" --arg re "$current" '$v | test($re)')"
done
eq "release-next: exactly two groups, at most two pull requests" 2 "$(jq -r '[.packageRules[] | .groupName // empty] | unique | length' "$X")"
eq "release-next: the two groups fill the open pull request limit of default.json" "$(jq -r '.prConcurrentLimit' "$P")" "$(jq -r '[.packageRules[] | .groupName // empty] | unique | length' "$X")"
eq "release-next: security fixes join the group" "$group" "$(jq -r '.vulnerabilityAlerts.groupName' "$X")"
eq "release-next: security fixes use the group's branch" all-non-major "$(jq -r '.vulnerabilityAlerts.groupSlug' "$X")"
eq "release-next: the group's branch" all-non-major "$(jq -r --arg g "$group" '[.packageRules[] | select(.groupName == $g)][0].groupSlug' "$X")"
eq "release-next: does not extend default.json itself (a repository lists both)" null "$(jq -r '.extends' "$X")"
eq "release-next: no schedule, labels or automerge (the repository decides)" 0 "$(jq -r '[.schedule, .labels, .automerge] | map(select(. != null)) | length' "$X")"
eq "release-next: no age of its own (default.json sets it)" 0 "$(jq -r '[.. | objects | select(has("minimumReleaseAge"))] | length' "$X")"

eq "renovate.json: extends the preset" true "$(jq -r '.extends | index("github>GravionLabs/ci") != null' "$R")"
eq "renovate.json: sets no minimum release age of its own" 0 "$(jq -r '[.. | objects | select(has("minimumReleaseAge"))] | length' "$R")"
eq "renovate.json: extends release-next.json right after the preset (#327)" '["github>GravionLabs/ci","github>GravionLabs/ci:release-next"]' "$(jq -c '.extends as $e | ($e | index("github>GravionLabs/ci")) as $i | $e[$i:$i + 2]' "$R")"
eq "renovate.json: no base branch of its own (release-next.json sets release/next)" null "$(jq -r '.baseBranchPatterns // .baseBranches' "$R")"
eq "renovate.json: no group of its own (it would split the one group)" 0 "$(jq -r '[.. | objects | select(has("groupName"))] | length' "$R")"
eq "renovate.json: self-references are left alone" false "$(jq -r "$own | .enabled" "$R")"

eq ".npmrc: npm holds releases back for 7 days" "min-release-age=7" "$(grep -E '^min-release-age=' "$ROOT/.npmrc" 2>/dev/null)"

echo "$((total - failures))/$total passed"
[ "$failures" -eq 0 ]
