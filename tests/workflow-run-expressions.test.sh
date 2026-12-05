#!/usr/bin/env bash
# Template injection (#318): no `run:` step of .github/workflows contains `${{ inputs.` or `${{ github.event.`.
# Inputs and event data reach a shell step through `env:` (`"$NAME"`), never through the expansion of the script text.
# Run: bash tests/workflow-run-expressions.test.sh [<root>]   (needs python3 with PyYAML)
set -uo pipefail
ROOT=${1:-$(cd "$(dirname "$0")/.." && pwd)}

# Prints `file: <line>` for every line of a run script with such an expression.
offenders() {
  local root=$1 file
  for file in "$root"/.github/workflows/*.yml; do
    [ -f "$file" ] || continue
    python3 -I -c '
import sys, yaml
for job in (yaml.safe_load(open(sys.argv[1])).get("jobs") or {}).values():
    for step in (job or {}).get("steps") or []:
        if step.get("run"): print(step["run"])' "$file" \
      | grep -E '\$\{\{[[:space:]]*(inputs\.|github\.event\.)' | sed "s|^|${file#"$root"/}: |"
  done
}

failures=0
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/.github/workflows"
printf '%s\n' 'jobs:' '  a:' '    steps:' \
  '      - run: echo "${{ inputs.x }}"' \
  '      - run: echo "${{github.event.issue.title}}"' \
  '      - env:' '          X: ${{ inputs.x }}' '        run: echo "$X"' \
  '      - run: echo "${{ github.run_number }}"' > "$tmp/.github/workflows/w.yml"
found=$(offenders "$tmp" | wc -l | tr -d ' ')
if [ "$found" -eq 2 ]; then echo "PASS: the detector finds the two expressions in run (not in env)"
else echo "FAIL: the detector found $found, expected 2"; failures=$((failures + 1)); fi

list=$(offenders "$ROOT")
if [ -z "$list" ]; then echo "PASS: no run step of .github/workflows has \${{ inputs. or \${{ github.event."
else echo "FAIL: expressions in run steps (move them to env:):"; echo "$list"; failures=$((failures + 1)); fi

[ "$failures" -eq 0 ]
