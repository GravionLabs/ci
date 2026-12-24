#!/usr/bin/env bash
# Invariants of .github/workflows/tauri-app.yml for recreate-branch, read structurally with yq.
# Run: bash tests/tauri-app-workflow.test.sh
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd)
WF="$ROOT/.github/workflows/tauri-app.yml"
failures=0

eq() { if [ "$2" = "$3" ]; then echo "ok   - $1"; else echo "FAIL - $1 (expected '$2', got '$3')"; failures=$((failures + 1)); fi; }
q()  { yq -r "$1" "$WF"; }

command -v yq >/dev/null || { echo "yq is required"; exit 1; }

P='.jobs.publish'
STEP="$P.steps[] | select(.name == \"Recreate the release branch\")"
eq "recreate-branch input is a string" string "$(q '.on.workflow_call.inputs["recreate-branch"].type')"
eq "recreate-branch default empty (off)" '' "$(q '.on.workflow_call.inputs["recreate-branch"].default')"
eq "same description as node-package.yml" \
  "$(yq -r '.on.workflow_call.inputs["recreate-branch"].description' "$ROOT/.github/workflows/node-package.yml")" \
  "$(q '.on.workflow_call.inputs["recreate-branch"].description')"
eq "publish has contents: write" write "$(q "$P.permissions.contents")"
eq "recreate step runs recreate-branch.sh" 1 "$(q "[$STEP | select(.run | test(\"gh-release/recreate-branch.sh\"))] | length")"
eq "recreate step is off without the input" "\${{ inputs.recreate-branch != '' }}" "$(q "$STEP | .if")"
eq "recreate step passes the branch through env" '${{ inputs.recreate-branch }}' "$(q "$STEP | .env.BRANCH")"
eq "recreate step pushes with app token, then github.token" '${{ steps.app-token.outputs.token || github.token }}' "$(q "$STEP | .env.PUSH_TOKEN")"
eq "recreate step never forces" 0 "$(q "[$STEP | select(.run | test(\"--force|-f \"))] | length")"
idx() { yq -r "$P.steps | to_entries | .[] | select(.value.name == \"$1\") | .key" "$WF"; }
if [ "$(idx 'Recreate the release branch')" -gt "$(idx 'Publish the release')" ]; then r=after; else r=before; fi
eq "recreate step comes after the release is published" after "$r"

CO="$P.steps[] | select((.uses // \"\" | test(\"^actions/checkout@\")) and .with.path == null)"
eq "publish checkout does not persist github.token (would shadow the push token)" false "$(q "$CO | .with[\"persist-credentials\"]")"
eq "no extraheader is set back in the publish job" 0 "$(q "[$P.steps[] | select(.run != null) | select(.run | test(\"extraheader\"))] | length")"
for s in CI_APP_ID CI_APP_PRIVATE_KEY GH_PAT; do
  eq "secret $s is declared optional" false "$(q ".on.workflow_call.secrets.$s.required")"
done

CS="$P.steps[] | select(.name == \"Checksum the release assets\")"
AT="$P.steps[] | select(.name == \"Attest the build provenance\")"
eq "publish has id-token: write" write "$(q "$P.permissions[\"id-token\"]")"
eq "publish has attestations: write" write "$(q "$P.permissions.attestations")"
eq "checksum step uploads with --clobber" 1 "$(q "[$CS | select(.run | test(\"upload .*SHA256SUMS. --clobber\"))] | length")"
eq "checksum step verifies with sha256sum -c" 1 "$(q "[$CS | select(.run | test(\"sha256sum -c\"))] | length")"
eq "checksum step leaves out sig, latest.json and SHA256SUMS" 1 "$(q "[$CS | select(.run | test(\"rm -f -- \\\\*\\\\.sig latest\\\\.json SHA256SUMS\"))] | length")"
eq "attestation runs only for public repositories" '${{ github.event.repository.private == false }}' "$(q "$AT | .if")"
eq "attestation uses subject-checksums outside the checkout" '${{ env.SHA256SUMS_PATH }}' "$(q "$AT | .with[\"subject-checksums\"]")"
eq "attestation action is pinned to a SHA" 1 "$(q "[$AT | select(.uses | test(\"@[0-9a-f]{40}\"))] | length")"
if [ "$(idx 'Checksum the release assets')" -gt "$(idx 'Pin the updater URLs to the release')" ]; then r=after; else r=before; fi
eq "checksums come after the last asset upload" after "$r"
if [ "$(idx 'Attest the build provenance')" -gt "$(idx 'Checksum the release assets')" ]; then r=after; else r=before; fi
eq "attestation comes after the checksums" after "$r"

# #243: the release stays a draft until every asset is uploaded; publishing is the last write to the release.
PUB="$P.steps[] | select(.name == \"Publish the release\")"
PREP="$P.steps[] | select(.name == \"Prepare the draft release\")"
eq "publish step sets --draft=false" 1 "$(q "[$PUB | select(.run | test(\"--draft=false\"))] | length")"
eq "no other step undrafts the release" 0 "$(q "[$P.steps[] | select(.name != \"Publish the release\") | select(.run != null) | select(.run | test(\"--draft=false\"))] | length")"
eq "prepare step creates a draft" 1 "$(q "[$PREP | select(.run | test(\"release create .*--draft\"))] | length")"
eq "prepare step fails on a published release" 1 "$(q "[$PREP | select(.run | test(\"already published\"))] | length")"
pubidx=$(idx 'Publish the release')
late=$(yq -r "[$P.steps | to_entries | .[] | select(.key > $pubidx) | select(.value.run != null) | select(.value.run | test(\"release (upload|create|edit|delete)\"))] | length" "$WF")
eq "no upload step after the publish step" 0 "$late"
if [ "$(idx 'Publish the release')" -gt "$(idx 'Attest the build provenance')" ]; then r=after; else r=before; fi
eq "publish comes after the attestation" after "$r"
if [ "$(idx 'Pin the updater URLs to the release')" -gt "$(idx 'Prepare the draft release')" ]; then r=after; else r=before; fi
eq "pinning comes after the draft is prepared" after "$r"
eq "pinned URLs name the tag of the release" 1 "$(q "$P.steps[] | select(.name == \"Pin the updater URLs to the release\") | .run" | grep -c 'releases/download/\$tag/')"

# The README usage example must grant every permission the publish job requests (a caller granting less fails at startup, #207).
EX=$(awk '/^## Reusable Workflow: `tauri-app.yml`/{s=1;next} s&&/^## /{exit} s&&/^```yaml/{b=1;buf="";hit=0;next} s&&/^```/{if(b&&hit){printf "%s",buf;exit} b=0;next} b{buf=buf $0 "\n"; if($0~/tauri-app\.yml@/)hit=1}' "$ROOT/README.md")
eq "publish requests exactly five permissions" 5 "$(q "$P.permissions | length")"
for perm in $(q "$P.permissions | keys | .[]"); do
  want=$(q "$P.permissions[\"$perm\"]")
  got=$(printf '%s' "$EX" | yq -r ".jobs.release.permissions[\"$perm\"]")
  eq "README example grants $perm: $want" "$want" "$got"
done

# #208: a caller repository with its own assets/ directory must neither fail the step nor leak into SHA256SUMS.
eq "checksum step uses no relative assets directory" 0 "$(q "[$CS | select(.run | test(\"mkdir assets|--dir assets\"))] | length")"
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
mkdir -p "$T/bin" "$T/repo/assets" "$T/runner"
echo caller > "$T/repo/assets/caller-file.txt"
cat > "$T/bin/gh" <<'GH'
#!/usr/bin/env bash
if [ "$1 $2" = "release download" ]; then
  while [ $# -gt 0 ]; do [ "$1" = "--dir" ] && d=$2; shift; done
  echo binary > "$d/app.tar.gz"; echo sig > "$d/app.sig"; echo '{}' > "$d/latest.json"
elif [ "$1 $2" = "release upload" ]; then
  cp "$4" "$UPLOADED"
fi
GH
chmod +x "$T/bin/gh"
# BSD xargs (macOS) lacks -d; the workflow runs on Linux.
printf '#!/usr/bin/env bash\nshift 2\ntr "\\n" "\\0" | /usr/bin/xargs -0 "$@"\n' > "$T/bin/xargs"
chmod +x "$T/bin/xargs"
command -v sha256sum >/dev/null || { printf '#!/usr/bin/env bash\nexec shasum -a 256 "$@"\n' > "$T/bin/sha256sum"; chmod +x "$T/bin/sha256sum"; }
q "$CS | .run" | sed -e 's/\${{ needs.determine-version.outputs.semver }}/1.0.0/' -e 's/\${{ github.repository }}/o\/r/' > "$T/step.sh"
(cd "$T/repo" && PATH="$T/bin:$PATH" RUNNER_TEMP="$T/runner" GITHUB_ENV="$T/env" UPLOADED="$T/uploaded" bash -e "$T/step.sh" > "$T/out" 2>&1)
rc=$?; [ "$rc" = 0 ] || cat "$T/out"
eq "step succeeds in a repository with assets/" 0 "$rc"
eq "SHA256SUMS lists only the release binaries" "app.tar.gz" "$(awk '{print $2}' "$T/uploaded" 2>/dev/null | paste -sd' ' -)"
sums=$(sed -n 's/^SHA256SUMS_PATH=//p' "$T/env")
case "$sums" in "$T/runner"/*) r=under-runner-temp;; *) r="$sums";; esac
eq "SHA256SUMS path is exported under RUNNER_TEMP" under-runner-temp "$r"

# macOS signing (#305): off by default, Apple secrets optional, passed on only for a non-PR run of the default or a release/** branch.
I='.jobs.installers.steps[] | select(.uses != null and (.uses | test("tauri/installers@")))'
eq "sign-macos input is a boolean" boolean "$(q '.on.workflow_call.inputs["sign-macos"].type')"
eq "sign-macos defaults to false" false "$(q '.on.workflow_call.inputs["sign-macos"].default')"
for s in APPLE_CERTIFICATE APPLE_CERTIFICATE_PASSWORD APPLE_SIGNING_IDENTITY APPLE_API_ISSUER APPLE_API_KEY APPLE_API_KEY_CONTENT; do
  eq "secret $s is declared optional" false "$(q ".on.workflow_call.secrets.$s.required")"
done
SIGN="$(q "$I | .with[\"sign-macos\"]")"
case "$SIGN" in *"inputs.sign-macos"*"event_name != 'pull_request'"*"default_branch"*"refs/heads/release/"*) r=ok;; *) r="$SIGN";; esac
eq "sign-macos is passed on only for the default branch and release/** outside pull requests" ok "$r"
for i in apple-certificate apple-certificate-password apple-signing-identity apple-api-issuer apple-api-key apple-api-key-content; do
  v="$(q "$I | .with[\"$i\"]")"
  case "$v" in *"event_name != 'pull_request'"*"secrets."*"|| ''"*) r=ok;; *) r="$v";; esac
  eq "$i is passed only when the run signs" ok "$r"
done

# Environments: off by default; the signing one only where a run may sign, the app one in every job that reads the app key.
for i in signing-environment app-environment; do
  eq "$i input is a string" string "$(q ".on.workflow_call.inputs[\"$i\"].type")"
  eq "$i defaults to empty (off)" '' "$(q ".on.workflow_call.inputs[\"$i\"].default")"
done
eq "installers name the signing environment only on the default branch and release/** outside pull requests" \
  "\${{ github.event_name != 'pull_request' && (github.ref == format('refs/heads/{0}', github.event.repository.default_branch) || startsWith(github.ref, 'refs/heads/release/')) && inputs.signing-environment || '' }}" \
  "$(q '.jobs.installers.environment')"
for j in $(q '.jobs | keys | .[]'); do
  body="$(yq -o=json ".jobs[\"$j\"]" "$WF")"
  case "$body" in *secrets.TAURI_SIGNING_*|*secrets.APPLE_*) eq "only installers reads a signing key" installers "$j" ;; esac
  case "$body" in *secrets.CI_APP_*) eq "$j reads the app key and names the app environment" '${{ inputs.app-environment }}' "$(q ".jobs[\"$j\"].environment")" ;; esac
done

[ "$failures" = 0 ] && echo "all passed" || { echo "$failures failed"; exit 1; }
