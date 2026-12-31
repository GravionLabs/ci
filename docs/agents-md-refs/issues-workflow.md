# Changing the issue, project and release-branch workflows

Behavior and inputs: README, "issues.yml", "release-branch.yml", "issues/conventions", "project/needs", "project/reopen-status". Keep these invariants.

## `issues.yml` and its actions

- `conventions` writes with the `GITHUB_TOKEN`, so its own edits trigger no rerun.
- A missing project token or an issue outside the project is a warning or notice and a green job.
- The secret keeps the name `GH_PAT` (not kebab-case) so it matches the repository secret under `secrets: inherit`.
- Callers trigger on `pull_request`, not `pull_request_target` (blocked by default in public repositories).
- The Needs sync and the project Status use REST only (no GraphQL budget). The script is the one of the skill `.agents/skills/github-project`.
- `issue-events.yml` is this repository's caller (top-level `permissions: {}`). `project-needs.yml` is the central nightly sync of the whole project; its job grants `issues: write` because GitHub validates all jobs of `issues.yml` at startup.

## `release-branch.yml`

- Only issues closed in the run are synced; a dry run closes and syncs nothing.
