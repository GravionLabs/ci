#!/usr/bin/env bash
# Tests versioning/gh-release/version-command.sh and commit-release.sh against a local bare origin.
# Run: bash tests/version-command.test.sh
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd)
D="$ROOT/versioning/gh-release"
failures=0 total=0
ok()   { total=$((total + 1)); echo "ok   - $1"; }
fail() { total=$((total + 1)); failures=$((failures + 1)); echo "FAIL - $1"; }
eq()   { if [ "$2" = "$3" ]; then ok "$1"; else fail "$1 (expected '$2', got '$3')"; fi; }

DIR=$(mktemp -d)
trap 'rm -rf "$DIR"' EXIT
git init -q --bare "$DIR/origin.git"
git init -q -b main "$DIR/work" && cd "$DIR/work" || exit 1
git config user.name test && git config user.email test@example.com && git config commit.gpgsign false
git remote add origin "$DIR/origin.git"
echo 0.0.0 > version.txt; echo old > CHANGELOG.md
git add -A && git commit -qm init && git push -q -u origin main

COMMAND="" VERSION=1.0.0 bash "$D/version-command.sh" >/dev/null; eq "empty command exits 0" 0 $?
eq "empty command changes nothing" "" "$(git status --porcelain)"

COMMAND='echo "$VERSION" > version.txt' VERSION=1.0.0-rc.1 bash "$D/version-command.sh" >/dev/null
eq "command sees prerelease VERSION" "1.0.0-rc.1" "$(cat version.txt)"

COMMAND='echo "$VERSION" > v2.txt' VERSION='1.0.0; touch pwned' bash "$D/version-command.sh" >/dev/null
eq "VERSION is data, not code" "no" "$([ -e pwned ] && echo yes || echo no)"
rm -f v2.txt

COMMAND='exit 3' VERSION=1.0.0 bash "$D/version-command.sh" >/dev/null 2>&1; eq "failing command fails" 3 $?

echo new > CHANGELOG.md; echo x > extra.txt
TAG=v1.0.0-rc.1 CHANGELOG=CHANGELOG.md VERSION_COMMAND='x' bash "$D/commit-release.sh" >/dev/null 2>&1
eq "one commit added" 2 "$(git rev-list --count HEAD)"
eq "commit holds changelog and command files" "CHANGELOG.md
extra.txt
version.txt" "$(git show --name-only --format= HEAD | sort)"
eq "commit message" "docs: update CHANGELOG.md for v1.0.0-rc.1 [skip ci]" "$(git log -1 --format=%s)"
eq "pushed" "$(git rev-parse HEAD)" "$(git ls-remote origin refs/heads/main | cut -f1)"

echo again > CHANGELOG.md; echo y > other.txt
TAG=v1.0.1 CHANGELOG=CHANGELOG.md VERSION_COMMAND='' bash "$D/commit-release.sh" >/dev/null 2>&1
eq "empty command stages only changelog" "CHANGELOG.md" "$(git show --name-only --format= HEAD)"

TAG=v1.0.2 CHANGELOG=CHANGELOG.md VERSION_COMMAND='' bash "$D/commit-release.sh" >/dev/null 2>&1; eq "nothing staged exits 0" 0 $?
eq "nothing staged: no new commit" 3 "$(git rev-list --count HEAD)"

# Re-run after a failed tag push (#281): the first attempt pushed the changelog commit, the second one
# checks out that tip, regenerates the changelog (here with another content) and must not commit again.
echo first > CHANGELOG.md
TAG=v1.1.0 CHANGELOG=CHANGELOG.md VERSION_COMMAND='' bash "$D/commit-release.sh" >/dev/null 2>&1
released=$(git rev-parse HEAD)
for cmd in '' x; do
  git clone -q -b main "$DIR/origin.git" "$DIR/rerun$cmd" && cd "$DIR/rerun$cmd" || exit 1
  git config commit.gpgsign false
  echo regenerated > CHANGELOG.md; echo changed > version.txt
  TAG=v1.1.0 CHANGELOG=CHANGELOG.md VERSION_COMMAND="$cmd" bash "$D/commit-release.sh" >/dev/null 2>&1
  eq "re-run (command '$cmd') exits 0" 0 $?
  eq "re-run (command '$cmd'): HEAD stays on the changelog commit" "$released" "$(git rev-parse HEAD)"
  eq "re-run (command '$cmd'): nothing pushed" "$released" "$(git ls-remote origin refs/heads/main | cut -f1)"
  eq "re-run (command '$cmd'): tree matches the commit to be tagged" "" "$(git status --porcelain --untracked-files=no)"
  cd "$DIR/work" || exit 1
done

# The changelog commit of another version at the tip does not stop the commit of this one.
echo next > CHANGELOG.md
TAG=v1.1 CHANGELOG=CHANGELOG.md VERSION_COMMAND='' bash "$D/commit-release.sh" >/dev/null 2>&1
eq "other version at the tip: commits" "docs: update CHANGELOG.md for v1.1 [skip ci]" "$(git log -1 --format=%s)"

# Commit and tag go in one push (#277).
remote_tag() { git ls-remote "$DIR/origin.git" "refs/tags/$1" | cut -f1; }
remote_main() { git ls-remote "$DIR/origin.git" refs/heads/main | cut -f1; }
checkout() { # a fresh checkout like the one of the action
  cd "$DIR" && rm -rf "$DIR/co" && git clone -q -b main "$DIR/origin.git" "$DIR/co" && cd "$DIR/co" || exit 1
  git config user.name test && git config user.email test@example.com && git config commit.gpgsign false
}
# run <tag> <COMMIT> <EXPECTED_COMMIT> [prepare]
run() { TAG=$1 CHANGELOG=CHANGELOG.md VERSION_COMMAND='' COMMIT="$2" EXPECTED_COMMIT="$3" \
  bash "$D/commit-release.sh" ${4:+"$4"} >"$DIR/out" 2>&1; }

checkout; built=$(git rev-parse HEAD)
printf '#!/bin/sh\ncase "$1" in refs/tags/*) exit 1 ;; esac\n' > "$DIR/origin.git/hooks/update"
chmod +x "$DIR/origin.git/hooks/update"
run v2.0.0 true "$built" prepare; eq "prepare: built commit at the tip passes" 0 $?
echo two > CHANGELOG.md
run v2.0.0 true "$built"; eq "rejected tag: fails" 1 $?
eq "rejected tag: no new commit on the branch" "$built" "$(remote_main)"
eq "rejected tag: no tag on origin" "" "$(remote_tag v2.0.0)"
eq "rejected tag: no local tag" "" "$(git tag -l v2.0.0)"
eq "rejected tag: no local commit" "$built" "$(git rev-parse HEAD)"
rm "$DIR/origin.git/hooks/update"

checkout
run v2.0.0 true "$built" prepare; echo two > CHANGELOG.md
run v2.0.0 true "$built"; eq "second run after a rejection succeeds" 0 $?
released=$(remote_main)
eq "second run: one commit" "$built" "$(git rev-parse "$released^")"
eq "second run: tag on the release commit" "$released" "$(remote_tag v2.0.0)"

# Complete push, then a re-run: no commit, also after the branch moved on.
for moved in no yes; do
  if [ "$moved" = yes ]; then
    checkout; git commit -q --allow-empty -m "feat: later" && git push -q origin main
  fi
  checkout; tip=$(git rev-parse HEAD)
  run v2.0.0 true "$built" prepare; eq "complete push, branch moved $moved: prepare passes" 0 $?
  eq "complete push, branch moved $moved: on the tagged commit" "$released" "$(git rev-parse HEAD)"
  eq "complete push, branch moved $moved: local tag removed for git-cliff" "" "$(git tag -l v2.0.0)"
  echo regenerated > CHANGELOG.md
  run v2.0.0 true ""; eq "complete push, branch moved $moved: succeeds" 0 $?
  eq "complete push, branch moved $moved: nothing pushed" "$tip" "$(remote_main)"
  eq "complete push, branch moved $moved: tag is back" "$released" "$(git rev-parse v2.0.0)"
  eq "complete push, branch moved $moved: tree clean" "" "$(git status --porcelain --untracked-files=no)"
done

tip=$(remote_main)
checkout
run v2.0.0 true "$tip" prepare; eq "tag on another commit than the built one: fails" 1 $?
grep -q "$released.*$tip" "$DIR/out" && ok "tag on another commit: names both" || fail "tag on another commit: names both"

checkout
run v2.0.0 true ""; eq "tag appeared on another commit than HEAD: fails" 1 $?
eq "tag appeared on another commit: nothing pushed" "$tip" "$(remote_main)"

# The branch moved on since the build.
checkout
run v3.0.0 true "$built" prepare; eq "moved branch: fails with something to commit" 1 $?
grep -q "$tip.*$built" "$DIR/out" && ok "moved branch: names both commits" || fail "moved branch: names both commits"
eq "moved branch: nothing pushed" "$tip" "$(remote_main)"

checkout
run v3.0.0 false "$built" prepare; eq "moved branch, nothing to commit: passes" 0 $?
eq "moved branch, nothing to commit: on the built commit" "$built" "$(git rev-parse HEAD)"
run v3.0.0 false ""; eq "nothing to commit: succeeds" 0 $?
eq "nothing to commit: nothing pushed" "$tip:" "$(remote_main):$(remote_tag v3.0.0)"

checkout
run v3.0.0 true "" prepare; eq "no expected-commit: releases the tip" "$tip" "$(git rev-parse HEAD)"

# Half-done state of an older version: release commit on the branch, no tag.
checkout; before=$(git rev-parse HEAD)
git commit -q --allow-empty -m "docs: update CHANGELOG.md for v3.0.0 [skip ci]" && git push -q origin main
half=$(git rev-parse HEAD)
checkout
run v3.0.0 true "$before" prepare; eq "half-done state: release commit on the built one passes" 0 $?
run v3.0.0 true ""; eq "half-done state: completed without a commit" "$half" "$(remote_main)"
run v3.1.0 true "$before" prepare; eq "release commit of another tag: fails" 1 $?
cd "$DIR/work" && git pull -q origin main || exit 1

# Neither cliff.toml lists the release tooling's own commits.
if command -v git-cliff >/dev/null 2>&1; then
  git init -q -b main "$DIR/cliff" && cd "$DIR/cliff" || exit 1
  git config user.name test && git config user.email test@example.com && git config commit.gpgsign false
  for m in 'feat: a feature' 'docs: update CHANGELOG.md for v1.0.0 [skip ci]' 'docs: describe the feature'; do
    git commit -q --allow-empty -m "$m"
  done
  out=$(git-cliff --config "$ROOT/cliff.toml" --tag v1.0.0 2>/dev/null)
  eq "cliff: other docs commits are listed" 1 "$(grep -c 'Describe the feature' <<<"$out")"
  eq "cliff: changelog commits are not listed" 0 "$(grep -c 'Update CHANGELOG.md for' <<<"$out")"
  cd "$DIR/work" || exit 1
fi
eq "cliff.toml skips changelog commits before the docs group" "skip" \
  "$(awk '/\^docs: update CHANGELOG/ && /skip = true/ { print "skip"; exit } /message = "\^doc"/ { exit }' "$ROOT/cliff.toml")"

echo "$((total - failures))/$total passed"
[ "$failures" -eq 0 ]
