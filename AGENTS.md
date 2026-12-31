# AGENTS.md

`GravionLabs/ci` holds the reusable GitHub Actions actions and workflows of GravionLabs. Every repository of GravionLabs calls it at `@v1`: what is released here runs in their CI.

## Commands

Run the tests in `tests/` for what you changed; the head of each says how. `.github/workflows/ci.yml` runs them all.

## Repo rules

- Target PRs at `release/next`; `main` takes only releases and hotfixes.
- `.agents/skills/github-project/` is installed from GravionLabs/skills (`skills-lock.json`): update it with `/skills-manage update`, never edit it here.
- A new action or behavior gets a test under `tests/`.
- To add a rule here, write it under "Suggested AGENTS.md additions" in the pull request description; a person decides.

## Read before

- Before changing an `action.yml`, a workflow or their inputs, read `docs/agents-md-refs/actions.md`.
- Before changing a token, secret or the GitHub App wiring of a workflow or action, read `docs/agents-md-refs/ci-token.md`.
- Before releasing or changing version bumps, tags, breaking changes, or `GitVersion.yml`, read `docs/agents-md-refs/releasing.md`.
- Before changing `issues.yml`, `issue-events.yml`, `project-needs.yml`, `issues/`, `project/` or `release-branch.yml`, read `docs/agents-md-refs/issues-workflow.md`.
