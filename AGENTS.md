# AGENTS.md

`GravionLabs/ci` holds the reusable GitHub Actions actions and workflows of GravionLabs. Every repository of GravionLabs calls it at `@v1`: what is released here runs in their CI.

## Commands

| What | Command |
|---|---|
| Shell tests | `bash tests/<name>.test.sh` (some need `yq`, `jq`) |
| Node tests | `node --test "issues/conventions/*.test.mjs"`, `node --test "tests/pr-checks/*.test.mjs"`, `node --test "tests/security/*.test.mjs"` (quote the glob) |
| Vitest (`tests/project/`, needs pwsh) | `npm ci && npm test` |
| README tables current | `python3 scripts/generate_docs.py --check` |

## Repo rules

- Target PRs at `release/next`; `main` takes only releases and hotfixes.
- `.agents/skills/github-project/` is installed from GravionLabs/skills (`skills-lock.json`): update it with `/skills-manage update`, never edit it here.
- A new action or behavior gets a test under `tests/`.
- To add a rule here, write it under "Suggested AGENTS.md additions" in the pull request description; a person decides.

## Read before

- Before changing an `action.yml`, a workflow or their inputs, read `docs/agents-md-refs/actions.md`.
- Before changing a token, secret or the GitHub App wiring of a workflow or action, read `docs/agents-md-refs/ci-token.md`.
- Before releasing or changing version bumps, tags, breaking changes, `GitVersion.yml` or the Renovate presets, read `docs/agents-md-refs/releasing.md`.
- Before changing `issues.yml`, `issue-events.yml`, `project-needs.yml`, `issues/`, `project/` or `release-branch.yml`, read `docs/agents-md-refs/issues-workflow.md`.
