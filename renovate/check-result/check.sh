#!/usr/bin/env bash
# Fails unless every repository of a Renovate run ended with "result": "done" (#358).
# Renovate itself exits 0 when a repository ends with "repository-changed" (or another abort), so the workflow stays
# green while no pull request is opened. Reads the JSON log file Renovate writes with LOG_FILE.
# Env: LOG_FILE (path to the newline-delimited JSON log of Renovate). Writes a table to GITHUB_STEP_SUMMARY when set.
set -euo pipefail

: "${LOG_FILE:?LOG_FILE is required}"

if [ ! -s "$LOG_FILE" ]; then
  echo "::error::No Renovate log at $LOG_FILE: set LOG_FILE for Renovate (renovatebot/github-action: env LOG_FILE and additional-env-list) to the same path."
  exit 1
fi

# One line per repository: "<repository>\t<result>". Lines that are not JSON (a pretty LOG_FILE_FORMAT) are skipped.
results=$(jq -R -r 'fromjson? | select(.msg == "Repository finished") | "\(.repository // "?")\t\(.result // "?")"' "$LOG_FILE")

if [ -z "$results" ]; then
  echo "::error::The Renovate log $LOG_FILE has no \"Repository finished\" entry: Renovate stopped before a repository was done, or LOG_FILE_FORMAT is not json."
  exit 1
fi

summary="${GITHUB_STEP_SUMMARY:-/dev/null}"
{
  echo "### Renovate result"
  echo
  echo "| Repository | Result |"
  echo "|---|---|"
} >> "$summary"

failed=0
while IFS=$'\t' read -r repository result; do
  echo "| \`$repository\` | \`$result\` |" >> "$summary"
  if [ "$result" = "done" ]; then
    echo "$repository: done"
  else
    failed=1
    echo "::error::Renovate ended $repository with result \"$result\" instead of \"done\": no pull request or dashboard update is certain. Rerun with log-level debug to see the cause."
  fi
done <<< "$results"

if [ "$failed" -ne 0 ]; then
  # The warnings and errors of the run are the first hint at the cause.
  jq -R -r 'fromjson? | select((.level // 0) >= 40) | "  \(if .level >= 50 then "ERROR" else "WARN" end): \(.msg)\(if .branch then " (branch=\(.branch))" else "" end)"' "$LOG_FILE" | sort -u
  exit 1
fi
