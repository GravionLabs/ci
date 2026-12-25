#!/usr/bin/env bash
# Invariants of rust/setup/action.yml: the Linux apt packages are installed directly, without a package cache.
# Run: bash tests/rust-setup.test.sh
set -uo pipefail
ROOT=$(cd "$(dirname "$0")/.." && pwd)
A="$ROOT/rust/setup/action.yml"
failures=0
eq() { if [ "$2" = "$3" ]; then echo "ok   - $1"; else echo "FAIL - $1 (expected '$2', got '$3')"; failures=$((failures + 1)); fi; }
command -v yq >/dev/null || { echo "yq is required"; exit 1; }
q() { yq -r "$1" "$A"; }

eq "no package cache action" 0 "$(q '[.runs.steps[].uses | select(. != null and test("apt"))] | length')"
eq "one step installs the packages" "Install Linux packages" "$(q '[.runs.steps[] | select(.run != null and (.run | test("apt-get install"))) | .name] | join(",")')"
eq "install step skipped without packages" "\${{ steps.apt.outputs.packages != '' }}" "$(q '.runs.steps[] | select(.name == "Install Linux packages") | .if')"
eq "install step gets the computed list" '${{ steps.apt.outputs.packages }}' "$(q '.runs.steps[] | select(.name == "Install Linux packages") | .env.PACKAGES')"
eq "list step linux only" 1 "$(q '[.runs.steps[] | select(.id == "apt") | .if | select(test("runner.os == .Linux."))] | length')"
eq "list step covers tauri deps and extra packages" 1 "$(q '[.runs.steps[] | select(.id == "apt") | .if | select(test("tauri-linux-deps") and test("linux-packages"))] | length')"
eq "cache version input default" v1 "$(q '.inputs["apt-cache-version"].default')"

# apt-cache-version has no effect, but it stays in the action and its wrappers so that no caller breaks
W="$ROOT/.github/workflows/tauri-app.yml"
for f in rust/ci/action.yml tauri/installers/action.yml; do
  eq "$f has apt-cache-version default v1" v1 "$(yq -r '.inputs["apt-cache-version"].default' "$ROOT/$f")"
  eq "$f forwards apt-cache-version to rust/setup" '${{ inputs.apt-cache-version }}' "$(yq -r '.runs.steps[] | select(.uses != null and (.uses | test("rust/setup"))) | .with["apt-cache-version"]' "$ROOT/$f")"
done
eq "tauri-app.yml input apt-cache-version" v1 "$(yq -r '.on.workflow_call.inputs["apt-cache-version"].default' "$W")"
eq "tauri-app.yml forwards to rust/ci" '${{ inputs.apt-cache-version }}' "$(yq -r '.jobs[].steps[]? | select(.uses != null and (.uses | test("rust/ci"))) | .with["apt-cache-version"]' "$W")"
eq "tauri-app.yml forwards to tauri/installers" '${{ inputs.apt-cache-version }}' "$(yq -r '.jobs[].steps[]? | select(.uses != null and (.uses | test("tauri/installers"))) | .with["apt-cache-version"]' "$W")"
for f in rust/setup/action.yml rust/ci/action.yml tauri/installers/action.yml; do
  eq "$f describes apt-cache-version as without effect" true "$(yq -r '.inputs["apt-cache-version"].description | test("^Without effect")' "$ROOT/$f")"
done
eq "tauri-app.yml describes apt-cache-version as without effect" true "$(yq -r '.on.workflow_call.inputs["apt-cache-version"].description | test("^Without effect")' "$W")"

# the cargo cache: saved by default, restored only with cache-save: 'false'
eq "cache-save decides whether the cargo cache is saved" '${{ inputs.cache-save }}' "$(q '.runs.steps[] | select(.uses != null and (.uses | test("rust-cache"))) | .with["save-if"]')"
for f in rust/setup/action.yml rust/ci/action.yml; do
  eq "$f saves the cargo cache by default" true "$(yq -r '.inputs["cache-save"].default' "$ROOT/$f")"
done
eq "rust/ci forwards cache-save to rust/setup" '${{ inputs.cache-save }}' "$(yq -r '.runs.steps[] | select(.uses != null and (.uses | test("rust/setup"))) | .with["cache-save"]' "$ROOT/rust/ci/action.yml")"

# the package list script, run for real
step=$(q '.runs.steps[] | select(.id == "apt") | .run')
run() { local out; out=$(mktemp); TAURI=$1 EXTRA=$2 GITHUB_OUTPUT=$out bash -c "$step"; cat "$out"; rm -f "$out"; }
tauri="libwebkit2gtk-4.1-dev build-essential libssl-dev libayatana-appindicator3-dev librsvg2-dev patchelf libxdo-dev"
eq "extra only" "packages=libfoo-dev" "$(run false 'libfoo-dev')"
eq "tauri plus extra" "packages=$tauri libfoo-dev" "$(run true ' libfoo-dev ')"
eq "tauri only" "packages=$tauri" "$(run true '')"

# the install script, run for real with a stub for sudo: it logs each call; FAIL_UPDATE is how many
# `apt-get update` calls fail, FAIL_INSTALL=1 fails the install
install=$(q '.runs.steps[] | select(.name == "Install Linux packages") | .run')
stub=$(mktemp -d)
cat > "$stub/sudo" <<'STUB'
#!/usr/bin/env bash
echo "$*" >> "$LOG"
case "$*" in
  "apt-get update") [ "$(grep -c '^apt-get update$' "$LOG")" -gt "$FAIL_UPDATE" ] ;;
  "apt-get install"*) [ "$FAIL_INSTALL" != 1 ] ;;
esac
STUB
chmod +x "$stub/sudo"
# prints the exit status of the step and then its sudo calls, separated by '|'
inst() {
  local rc=0
  : > "$stub/log"
  PATH="$stub:$PATH" LOG="$stub/log" PACKAGES="libfoo-dev libbar-dev=1.2" FAIL_UPDATE=$1 FAIL_INSTALL=$2 \
    bash --noprofile --norc -eo pipefail -c "$install" >/dev/null 2>&1 || rc=$?
  { echo "$rc"; cat "$stub/log"; } | paste -sd '|' -
}
pkgs="apt-get install -y --no-install-recommends libfoo-dev libbar-dev=1.2"
eq "refreshes the index, then installs every package" "0|apt-get update|$pkgs" "$(inst 0 0)"
eq "a failed refresh is retried" "0|apt-get update|apt-get update|$pkgs" "$(inst 1 0)"
eq "two failed refreshes fail the step without an install" "1|apt-get update|apt-get update" "$(inst 2 0)"
eq "a failed install fails the step" "1|apt-get update|$pkgs" "$(inst 0 1)"
rm -rf "$stub"

[ "$failures" -eq 0 ] || { echo "$failures failed"; exit 1; }
