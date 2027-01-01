#!/usr/bin/env bash
# The reusable CodeQL workflow analyzes every event its caller triggers, so each pull request into main has results,
# and runs the build command of a caller as data, not as part of the script.
set -euo pipefail
f="$(cd "$(dirname "$0")/.." && pwd)/.github/workflows/codeql.yml"
fail() { echo "FAIL: $1" >&2; exit 1; }
has() { grep -qF -- "$1" "$f" || fail "$2"; }
if grep -E '^    if:' "$f"; then fail "a condition of the job leaves pull requests without results"; fi
has "BUILD_COMMAND: \${{ inputs.build-command }}" "the build command does not come by the environment"
if grep -E '^\s*run:.*\$\{\{' "$f"; then fail "an expression is part of a script"; fi
echo "codeql workflow: ok"
