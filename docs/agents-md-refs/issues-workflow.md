# Changing the issue, project and release-branch workflows

Behavior and inputs: README, "issues.yml", "release-branch.yml", "issues/conventions", "project/needs", "project/reopen-status". Keep these invariants.

## `issues.yml` and its actions

- Independent jobs, no checkout, no job-level `needs:` key. Caller and PR code is never checked out.
- Titles and bodies are untrusted: read them through the API only, never through `${{ }}`. Event data reaches scripts through `env:` only.
- `conventions` writes with the `GITHUB_TOKEN`, so its own edits trigger no rerun.
- A missing project token or an issue outside the project is a warning or notice and a green job.
- The secret keeps the name `GH_PAT` (not kebab-case) so it matches the repository secret under `secrets: inherit`.
- Callers trigger on `pull_request`, not `pull_request_target` (blocked by default in public repositories).
- The Needs sync and the project Status use REST only (no GraphQL budget). The script is the one of the skill `.agents/skills/github-project`.
- `issue-events.yml` is this repository's caller (top-level `permissions: {}`). `project-needs.yml` is the central nightly sync of the whole project; its job grants `issues: write` because GitHub validates all jobs of `issues.yml` at startup.

## `release-branch.yml`

- It has no triggers of its own; one job, no checkout, top-level `permissions: {}`. Runs of one release branch are serialized (no cancel).
- The inputs `label`, `project-status` and `require-pat` are deprecated no-ops: a caller passing them must not fail.
- Only issues closed in the run are synced; a dry run closes and syncs nothing.

## Tests

`bash tests/issues-workflow.test.sh`, `bash tests/project-needs.test.sh`, `bash tests/project-reopen-status.test.sh`, `bash tests/release-branch-workflow.test.sh`, `node --test "issues/conventions/*.test.mjs"`, `npm test` (the skill's scripts).
