#!/usr/bin/env bash
# The release commit and tag of TAG.
# `commit-release.sh prepare` runs right after the checkout, before anything is written. It puts the checkout
# on the commit to release: the commit of TAG when the tag is on origin already, else the tip of the branch,
# or with EXPECTED_COMMIT and COMMIT=false that commit itself. It fails when EXPECTED_COMMIT (the commit that
# was built) does not fit: it must be the commit to release, or the parent of its release commit of TAG.
# It removes the local tag, so that git-cliff sees the same unreleased commits as in the first run.
# `commit-release.sh` commits CHANGELOG and every file changed by the version command in one [skip ci] commit
# and pushes it together with the tag in one atomic push: the remote gets both or neither. With the tag on
# origin it commits nothing and fetches the tag back. A release commit without a tag at the tip (left by an
# earlier version of this action) is not committed again; the caller of this script then pushes the tag.
# Env: TAG, CHANGELOG, VERSION_COMMAND (empty = only the changelog is staged), COMMIT (default true;
# false = the action has nothing to commit), EXPECTED_COMMIT (prepare only; empty = not checked).
set -euo pipefail
message="docs: update $CHANGELOG for $TAG [skip ci]"
commit=${COMMIT:-true}

fail() { echo "::error::$1" >&2; exit 1; }

tag_on_origin() {
  local rc=0
  git ls-remote --exit-code origin "refs/tags/$TAG" >/dev/null || rc=$?
  case $rc in
    0) return 0 ;;
    2) return 1 ;;
    *) fail "Could not query origin for the tag $TAG (exit $rc)." ;;
  esac
}

# $1 is the release commit of TAG directly on top of $2.
is_release_commit_of() {
  [ "$(git log -1 --format=%s "$1")" = "$message" ] &&
    [ "$(git rev-list --parents -n 1 "$1")" = "$(git rev-parse "$1") $2" ]
}

prepare() {
  local expected="" head target
  if [ -n "${EXPECTED_COMMIT:-}" ]; then
    if ! expected=$(git rev-parse -q --verify "$EXPECTED_COMMIT^{commit}"); then
      git fetch -q origin "$EXPECTED_COMMIT" || fail "expected-commit $EXPECTED_COMMIT is not on origin."
      expected=$(git rev-parse --verify 'FETCH_HEAD^{commit}')
    fi
  fi
  head=$(git rev-parse HEAD)
  target=$head
  git tag -d "$TAG" >/dev/null 2>&1 || true
  if tag_on_origin; then
    git fetch -q --no-tags origin "refs/tags/$TAG"
    target=$(git rev-parse 'FETCH_HEAD^{commit}')
    if [ -n "$expected" ] && [ "$target" != "$expected" ] && ! is_release_commit_of "$target" "$expected"; then
      fail "The tag $TAG is on commit $target, not on the built commit $expected or its release commit."
    fi
  elif [ -n "$expected" ]; then
    if [ "$commit" != "true" ]; then
      target=$expected
    elif [ "$head" != "$expected" ] && ! is_release_commit_of "$head" "$expected"; then
      fail "The tip of the branch is $head, but the built commit is $expected: the branch has moved on. Nothing was written."
    fi
  fi
  if [ "$target" != "$head" ]; then
    echo "Releasing $target instead of the tip $head."
    git checkout -q --detach "$target"
  fi
}

release() {
  local branch
  if tag_on_origin; then
    echo "The tag $TAG is on origin already — nothing to commit."
    # drop what was regenerated: the tree must match the tagged commit
    if [ "$commit" = "true" ]; then git reset -q --hard HEAD; fi
    git fetch -q --no-tags origin "+refs/tags/$TAG:refs/tags/$TAG"
    # prepare checked the tagged commit out: another one here means the tag appeared during this run
    [ "$(git rev-parse "$TAG^{commit}")" = "$(git rev-parse HEAD)" ] ||
      fail "The tag $TAG appeared on origin on another commit than the one being released."
    return 0
  fi
  [ "$commit" = "true" ] || return 0
  if [ "$(git log -1 --format=%s)" = "$message" ]; then
    echo "HEAD is already the changelog commit of $TAG — skipping."
    git reset -q --hard HEAD # drop what was regenerated: the tree must match the commit to be tagged
    return 0
  fi
  git config user.name "github-actions[bot]"
  git config user.email "github-actions[bot]@users.noreply.github.com"
  if [ -n "${VERSION_COMMAND:-}" ]; then
    git add -A
  else
    git add "$CHANGELOG"
  fi
  if git diff --cached --quiet; then
    echo "No changes to commit — skipping."
    return 0
  fi
  branch=$(git symbolic-ref -q --short HEAD) || fail "No branch is checked out; the release commit cannot be pushed."
  git commit -m "$message"
  git tag -f "$TAG"
  if ! git push --atomic origin "HEAD:refs/heads/$branch" "refs/tags/$TAG"; then
    # nothing reached origin: forget the tag and the commit, or a retry in this checkout believes in them
    git tag -d "$TAG"
    git reset -q HEAD~1
    fail "The push of the release commit and the tag $TAG was rejected; neither is on origin."
  fi
}

if [ "${1:-}" = prepare ]; then prepare; else release; fi
