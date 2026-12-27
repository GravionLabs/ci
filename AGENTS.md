# AGENTS.md

## Repository

`GravionLabs/ci` provides reusable GitHub Actions composite actions (`<area>/<name>/action.yml`) and reusable workflows (`.github/workflows/`) for .NET, Python, Node, Docker, Rust and Tauri CI/CD, plus issue, pull request, release and security alert automation. There is no application code. Every repository of GravionLabs calls it at `@v1`.

Behavior, inputs and secrets: the action or workflow file and `README.md`. Project standard: `docs/project-standard.md`.

## Read before you change

| Condition | File |
|---|---|
| Releasing, version bumps, tags, breaking changes, `GitVersion.yml`, the Renovate presets | `docs/agents-md-refs/releasing.md` |
| Changing `issues.yml`, `issue-events.yml`, `project-needs.yml`, `issues/`, `project/` or `release-branch.yml` | `docs/agents-md-refs/issues-workflow.md` |

## Conventions

- Target PRs at `release/next`; `main` takes only releases and hotfixes.
- Third-party actions are pinned to the commit of a release tag: `owner/action@<40-character SHA> # v<x.y.z>`. Take the SHA from the tag (`git ls-remote https://github.com/<owner>/<action> 'refs/tags/v<x.y.z>^{}'`, without `^{}` for a lightweight tag), never from elsewhere.
- Self-references follow the major tag: every `uses: GravionLabs/ci/...` in this repository is `@v1`; a breaking change (`feat!:`) raises them to `@v2` in the same PR.
- `.agents/skills/github-project/` is installed from GravionLabs/skills (`skills-lock.json`): update it with `/skills-manage update`, never edit it here.
- PR checks: `pr-checks.yml` is one job with a step per check; its name `PR checks` is the only check the rulesets require, do not rename it.

### Parameter naming

- Tool-specific identifiers get a tool prefix: `dotnet-version`, `dotnet-project`, `test-project`, `python-version`, `uv-version`, `gitversion-version-spec`, `gitversion-config-file`.
- Generic flags do not: `configuration`, `verbosity`, `coverage-format`, `upload-results`.
- Infrastructure params: `feed-url`, `feed-name`, `feed-token`, `api-key`.
- Credential secrets: `publish-api-key` (not `api-token`).

### Actions

- `dotnet-project` (`**/*.{sln,slnx}`: solution or library) and `test-project` (`test/**/*.Test.csproj`) stay separate.
- .NET steps use `--no-build` after the build; the `nupkgs` artifact hands over from `build-test-pack` to `publish`; `verify-package` runs in the job of `pack`.
- `docker/publish` has no checkout: it relies on the one of `docker/build` in the same job. Multi-arch builds set up QEMU.
- Python actions mirror the dotnet ones and use `uv`.
- A glob input in a bash `run:` step needs `shopt -s globstar nullglob`.

## CI token

Release PR, changelog commit, major tag and Renovate use an installation token of the GitHub App `GravionLabs CI` (secrets `CI_APP_ID`, `CI_APP_PRIVATE_KEY`, minted with `actions/create-github-app-token`). Where a protected branch or the release PR needs it, a missing app is an error, never a silent `github.token`; `GH_PAT` is ignored there. Project steps need the classic PAT `PROJECT_TOKEN` (an app cannot access a user-owned project). Setup: README, "GitHub App".

## Safe change checklist

- A new action input that callers should reach is also added to and passed through the reusable workflow.
- After changing action inputs or outputs run `python3 scripts/generate_docs.py`.
- A new action gets a README section with `<!-- action-docs:inputs source="..." -->` markers.
- A new action or behavior gets a test under `tests/`.

## Commands

| What | Command |
|---|---|
| Shell tests | `bash tests/<name>.test.sh` (some need `yq`, `jq`) |
| Node tests | `node --test "issues/conventions/*.test.mjs"`, `node --test "tests/pr-checks/*.test.mjs"`, `node --test "tests/security/*.test.mjs"` (quote the glob) |
| Vitest (`tests/project/`, needs pwsh) | `npm ci && npm test` |
| README tables current | `python3 scripts/generate_docs.py --check` |

CI: `.github/workflows/ci.yml`; its `actionlint` job lints all workflows.
