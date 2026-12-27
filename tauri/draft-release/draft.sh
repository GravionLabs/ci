#!/usr/bin/env bash
# Creates the draft release of TAG once, or uses the one that exists. A draft made for another commit than
# the one of this run (target_commitish) is used again after its files are deleted, and then names this commit.
# Fails when the release of TAG is published. No git tag is created.
# Env: TAG, REPO, GITHUB_SHA, GH_TOKEN, GITHUB_OUTPUT.
set -euo pipefail

releases=$(gh api "repos/$REPO/releases" --paginate \
  --jq ".[] | select(.tag_name == \"$TAG\") | \"\(.id) \(.draft) \(.target_commitish)\"")
if grep -q ' false ' <<<"$releases"; then
  echo "::error::Release $TAG is published already; a published version is not built again." >&2
  exit 1
fi

if [ -z "$releases" ]; then
  id=$(gh api -X POST "repos/$REPO/releases" \
    -f tag_name="$TAG" -f name="$TAG" -f target_commitish="$GITHUB_SHA" \
    -F draft=true --jq .id)
  echo "Created the draft $TAG ($id)"
else
  read -r id _ target <<<"$releases"
  echo "Found the draft $TAG ($id)"
  if [ "$target" != "$GITHUB_SHA" ]; then
    echo "It was made for $target, this run builds $GITHUB_SHA: deleting its files."
    assets=$(gh api "repos/$REPO/releases/$id/assets" --paginate --jq '.[].id')
    for asset in $assets; do
      gh api -X DELETE "repos/$REPO/releases/assets/$asset"
    done
    # after the files: an interrupted run finds the old commit again and deletes the rest
    gh api -X PATCH "repos/$REPO/releases/$id" \
      -f tag_name="$TAG" -f target_commitish="$GITHUB_SHA" >/dev/null
  fi
fi
echo "id=$id" >> "$GITHUB_OUTPUT"
echo "tag=$TAG" >> "$GITHUB_OUTPUT"
