#!/usr/bin/env bash
# Checkout credentials (#314): every `actions/checkout` step in .github/workflows and in the composite actions (`*/action.yml`) sets `persist-credentials` explicitly
# in its `with:` block. `false` unless a later step of the job pushes with the checkout token (then `true`, with a comment).
# Run: bash tests/checkout-credentials.test.sh [<root>]
set -uo pipefail
ROOT=${1:-$(cd "$(dirname "$0")/.." && pwd)}

# Prints `file:line` of every checkout step whose with-block has no persist-credentials.
missing() {
  local root=$1 file
  for file in "$root"/.github/workflows/*.yml "$root"/*/action.yml "$root"/*/*/action.yml; do
    [ -f "$file" ] || continue
    awk -v f="${file#"$root"/}" '
      function flush() { if (inco && !found) print f ":" start; inco = 0 }
      /uses:[ \t]+actions\/checkout@/ { flush(); inco = 1; found = 0; start = NR
        match($0, /^[ \t]*(- )?/); base = RLENGTH; next }
      inco {
        match($0, /^[ \t]*/)
        if ($0 ~ /^[ \t]*$/ || $0 ~ /^[ \t]*#/) next
        if (RLENGTH <= base - 1 && $0 !~ /^[ \t]*(with|name):/) { flush(); next }
        if ($0 ~ /persist-credentials:/) found = 1
        if ($0 ~ /^[ \t]*- / && RLENGTH < base) flush()
      }
      END { flush() }' "$file"
  done
}

failures=0
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/.github/workflows"
printf '%s\n' 'jobs:' '  a:' '    steps:' \
  '      - uses: actions/checkout@abc # v4.4.0' \
  '      - run: x' \
  '      - uses: actions/checkout@abc # v4.4.0' \
  '        with:' '          fetch-depth: 0' \
  '      - uses: actions/checkout@abc # v4.4.0' \
  '        with:' '          persist-credentials: false' \
  '      - name: c' '        uses: actions/checkout@abc # v4.4.0' \
  '        with:' '          fetch-depth: 0' '          persist-credentials: true' > "$tmp/.github/workflows/w.yml"
found=$(missing "$tmp" | wc -l | tr -d ' ')
if [ "$found" = 2 ]; then echo "ok   - self-test: checkouts without persist-credentials are reported"
else echo "FAIL - self-test: expected 2 findings, got $found"; missing "$tmp"; failures=1; fi

out=$(missing "$ROOT")
if [ -z "$out" ]; then echo "ok   - every workflow and action checkout sets persist-credentials"
else echo "FAIL - checkouts without persist-credentials:"; echo "$out"; failures=1; fi
exit $failures
