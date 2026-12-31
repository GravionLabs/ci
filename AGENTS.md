# AGENTS.md

`GravionLabs/ci` holds the reusable GitHub Actions actions and workflows of GravionLabs. Every repository of GravionLabs calls it at `@v1`: what is released here runs in their CI.

## Commands

Run the tests in `tests/` for what you changed: `bash tests/<name>.test.sh`, `npx vitest run tests/project/<file>`, or `node --test "tests/pr-checks/*.test.mjs"` (the same for `tests/security/`). `.github/workflows/ci.yml` runs them all.

## Repo rules

- Target PRs at `release/next`; `main` takes only releases and hotfixes.

## Read before

- Before changing an `action.yml`, a workflow or their inputs, read `docs/agents-md-refs/actions.md`.
- Before changing a token, secret or the GitHub App wiring of a workflow or action, read the section "GitHub App" of `README.md`.
- Before releasing or changing version bumps, tags, breaking changes, or `GitVersion.yml`, read `docs/agents-md-refs/releasing.md`.
