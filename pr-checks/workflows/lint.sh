#!/usr/bin/env bash
# Step "Lint the workflows" of action.yml: runs zizmor and actionlint over the repository in the working directory and
# leaves their JSON in $OUT for check.mjs. Findings are the result, a tool that fails ends the step.
# Env: TOOLS (directory with actionlint), OUT (result directory), GITHUB_OUTPUT.
set -euo pipefail

fail() {
  echo "::error::$1 failed with status $2"
  exit 1
}

mkdir -p "$OUT"
# --no-exit-codes: zizmor exits 0 with findings. --offline: the baseline must not change when an advisory appears; the
# online audits stay in the github-workflow-lint skill.
status=0
zizmor --offline --no-progress --no-exit-codes --format json . > "$OUT/zizmor.json" || status=$?
[ "$status" -eq 0 ] || fail zizmor "$status"

# actionlint exits 1 with findings (and prints them), 2 or 3 when it fails.
# actionlint runs with shellcheck off, as in the actionlint job of ci.yml: its findings depend on the runner image.
status=0
"$TOOLS/actionlint" -shellcheck= -format '{{json .}}' > "$OUT/actionlint.json" || status=$?
[ "$status" -eq 0 ] || { [ "$status" -eq 1 ] && [ -s "$OUT/actionlint.json" ]; } || fail actionlint "$status"

echo "out=$OUT" >> "$GITHUB_OUTPUT"
