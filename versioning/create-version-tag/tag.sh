#!/usr/bin/env bash
# Creates the tag TAG and pushes it to origin; a tag that exists already is skipped. A push the remote rejects with
# "missing necessary objects" (GitHub does not see the commit pushed just before it yet) is tried again after a
# wait; every other rejection fails at once.
# Env: TAG (required), TAG_PUSH_WAITS (seconds before each further try, default "5 15 45": four tries in total).
set -euo pipefail

TAG=${TAG:?TAG is required}
read -r -a waits <<<"${TAG_PUSH_WAITS:-5 15 45}"
tries=$((${#waits[@]} + 1))

if git rev-parse "$TAG" >/dev/null 2>&1; then
  echo "Tag $TAG already exists — skipping."
  exit 0
fi
git config user.name "github-actions[bot]"
git config user.email "github-actions[bot]@users.noreply.github.com"
git tag "$TAG"

# A tag that did not reach the remote must not count as existing in a later run in the same workspace.
fail() {
  git tag -d "$TAG" >/dev/null 2>&1 || true
  echo "::error::$1"
  exit 1
}

try=1
reason="first push"
while true; do
  echo "Push of tag $TAG: try $try of $tries ($reason)."
  if output=$(git push origin "$TAG" 2>&1); then
    echo "$output"
    break
  fi
  echo "$output"
  grep -qF "missing necessary objects" <<<"$output" ||
    fail "Push of tag $TAG was rejected on try $try, see the message of git above. Not tried again."
  [ "$try" -lt "$tries" ] || fail "Push of tag $TAG failed: tried $tries times, each rejected with 'missing necessary objects'."
  wait=${waits[$((try - 1))]}
  echo "Try $try was rejected with 'missing necessary objects'; next try in ${wait}s."
  sleep "$wait"
  try=$((try + 1))
  reason="the remote rejected the last try with 'missing necessary objects'"
done
echo "Created and pushed tag $TAG."
