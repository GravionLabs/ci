# AGENTS.md

`GravionLabs/ci` holds the reusable GitHub Actions actions and workflows of GravionLabs. Every repository of GravionLabs calls it at `@v1`: what is released here runs in their CI.

## Commands

Run the tests in `tests/` for what you changed: `bash tests/<name>.test.sh`, `npx vitest run tests/project/<file>`, or `node --test "tests/pr-checks/*.test.mjs"` (the same for `tests/security/`). `.github/workflows/ci.yml` runs them all.

## Repo rules

- Target PRs at `release/next`; `main` takes only releases and hotfixes.
- Take the commit SHA that pins a third-party action from its release tag with `git ls-remote`, never from elsewhere.

## Read before

- Before changing a token, secret or the GitHub App wiring of a workflow or action, read the section "GitHub App" of `README.md`.
- Before a release or a hotfix, read the section "Releasing ci" of `README.md`.
