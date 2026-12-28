#!/usr/bin/env bash
# Env: GH_TOKEN, GITHUB_REPOSITORY, RELEASE_BRANCH; optional BASE, DRY_RUN=true, AUTO_MERGE=true
set -euo pipefail

REPO="${GITHUB_REPOSITORY:?}"
BRANCH="${RELEASE_BRANCH:?}"
BASE="${BASE:-}"
DRY_RUN="${DRY_RUN:-false}"
AUTO_MERGE="${AUTO_MERGE:-false}"

if ! [[ "$BRANCH" =~ ^release/([0-9]+\.[0-9]+|next)$ ]]; then
  echo "$BRANCH is not a release/<x.y> or release/next branch; nothing to do."
  exit 0
fi
version="${BRANCH#release/}"

if [ -z "$BASE" ]; then
  BASE=$(gh repo view "$REPO" --json defaultBranchRef --jq .defaultBranchRef.name)
fi

cmp=$(gh api "repos/$REPO/compare/$BASE...$BRANCH" --jq '{ahead: .ahead_by, since: .merge_base_commit.commit.committer.date, nofile: (.files == [])}')
ahead=$(printf '%s' "$cmp" | jq -r .ahead)
since=$(printf '%s' "$cmp" | jq -r .since)
if [ "$ahead" = 0 ]; then
  echo "$BRANCH has no commits ahead of $BASE; nothing to do."
  exit 0
fi
# commits without a file change (the merge that carries a release tag back) would open an empty release PR (#398);
# an open one is left as it is
if [ "$(printf '%s' "$cmp" | jq -r .nofile)" = true ]; then
  echo "$BRANCH changes no file against $BASE; no release PR is opened or changed."
  exit 0
fi

# only PRs merged since the branch left the base: a reused branch name (release/1.1 deleted and cut
# again) would otherwise list the PRs of its earlier life
merged=$(gh pr list -R "$REPO" --base "$BRANCH" --state merged --limit 200 \
  --json number,title,author,body,mergedAt | jq --arg since "$since" '[.[] | select(.mergedAt > $since)]')
list=$(printf '%s' "$merged" | jq -r '.[] | "- #\(.number) \(.title) (@\(.author.login))"')
refs=$(printf '%s' "$merged" | jq -r '.[].body // ""' \
  | grep -ioE '\b(close[sd]?|fix(e[sd])?|resolve[sd]?)[: ]+#[0-9]+' | grep -oE '[0-9]+$' | sort -un || true)

title="release: $version"
body=$(
  echo "## Release $version"
  echo
  if [ -n "$list" ]; then
    echo "Merged into \`$BRANCH\`:"
    echo
    echo "$list"
  else
    echo "No pull requests merged into \`$BRANCH\` yet."
  fi
  if [ -n "$refs" ]; then
    echo
    for n in $refs; do echo "Closes #$n"; done
  fi
  echo
  echo "Merge with a merge commit (\`gh pr merge --merge\`), never squash."
  echo
  echo "_Maintained by GravionLabs/ci versioning/release-pr; regenerated on every push to \`$BRANCH\`._"
)

existing=$(gh pr list -R "$REPO" --head "$BRANCH" --base "$BASE" --state open --json number --jq '.[0].number // empty')

if [ "$DRY_RUN" = true ]; then
  if [ -n "$existing" ]; then echo "would update PR #$existing"; else echo "would create PR $BRANCH -> $BASE"; fi
  echo "title: $title"
  echo "$body"
  if [ "$AUTO_MERGE" = true ]; then echo "would enable auto-merge (merge commit)"; fi
  exit 0
fi

url=""
file=$(mktemp)
printf '%s\n' "$body" > "$file"
if [ -z "$existing" ]; then
  url=$(gh pr create -R "$REPO" --base "$BASE" --head "$BRANCH" --title "$title" --body-file "$file")
  echo "Created $url"
else
  current=$(gh pr view "$existing" -R "$REPO" --json title,body --jq '.title + "\n" + .body')
  if [ "$current" = "$title"$'\n'"$body" ]; then
    echo "PR #$existing is current."
  else
    gh pr edit "$existing" -R "$REPO" --title "$title" --body-file "$file" >/dev/null
    echo "Updated PR #$existing"
  fi
fi

# Auto-merge (#347): GitHub merges the release PR with a merge commit once its required checks pass. A failure to
# enable it (the repository does not allow auto-merge, the token may not merge) is a warning: the PR stays open
# for a person, as without auto-merge.
if [ "$AUTO_MERGE" = true ]; then
  number="${existing:-${url##*/}}"
  if [ -z "$number" ]; then
    echo "::warning::auto-merge: the number of the release PR is unknown; merge it by hand."
  elif err=$(gh pr merge "$number" -R "$REPO" --auto --merge 2>&1 >/dev/null); then
    echo "Auto-merge enabled on PR #$number (merge commit)."
  elif grep -qi "clean status" <<<"$err" && gh pr merge "$number" -R "$REPO" --merge >/dev/null 2>&1; then
    # nothing left to wait for: GitHub refuses auto-merge on a PR that can merge now
    echo "Merged PR #$number (merge commit): its checks had already passed."
  else
    echo "::warning::auto-merge could not be enabled on PR #$number: $(tr "\n" " " <<<"$err")"
  fi
fi
