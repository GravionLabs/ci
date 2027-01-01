#!/usr/bin/env bash
# The reusable CodeQL workflow analyzes of the pull requests only those of a release branch, and runs the build
# command of a caller as data, not as part of the script.
set -euo pipefail
f="$(cd "$(dirname "$0")/.." && pwd)/.github/workflows/codeql.yml"
fail() { echo "FAIL: $1" >&2; exit 1; }
has() { grep -qF -- "$1" "$f" || fail "$2"; }
has "github.event_name != 'pull_request' ||" "other events are not analyzed in full"
has "github.event.pull_request.head.repo.full_name == github.repository" "a fork counts as a release"
has "startsWith(github.head_ref, 'release/')" "a release branch is not analyzed"
has "BUILD_COMMAND: \${{ inputs.build-command }}" "the build command does not come by the environment"
if grep -E '^\s*run:.*\$\{\{' "$f"; then fail "an expression is part of a script"; fi
echo "codeql workflow: ok"
