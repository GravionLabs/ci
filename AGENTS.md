# AGENTS.md

## Repository Snapshot

`GravionLabs/ci` provides reusable GitHub Actions composite actions and reusable workflows for .NET, Python, and Docker CI/CD pipelines.

## Repo Map

```
versioning/
  determine-version/    — GitVersion-based semantic versioning (outputs: semver, nuget-version, python-version, docker-version, major, minor, patch, …)
  create-version-tag/   — Creates and pushes a git tag from a version string
  move-major-tag/       — Moves the major tag (v1) to the commit of a release tag (v1.4.0) and force-pushes it (input `token`: the CI app for a protected tag); skips pre-releases
  gh-release/           — Creates a GitHub Release with optional changelog extraction; input `recreate-branch` (e.g. `release/next`) pushes that branch from the released commit when it is missing, never moving an existing one (test `tests/recreate-branch.test.sh`); a re-run whose branch tip is already the changelog commit of the tag commits nothing and tags that commit (test `tests/version-command.test.sh`; `cliff.toml` skips these commits)
  release-pr/           — Keeps one PR from release/<x.y> to the default branch open and current (title, merged PRs, Closes lines); never merges
  close-release-issues/ — After a release/<x.y> branch merged into main, closes the delivered issues (Closes #n in the merged PRs, their sub-issues, fully delivered pbi/feature parents) and removes their `merged` label
  mark-merged-issues/   — On every push to release/* (incl. release/next), labels the open issues merged into it `merged` (Closes #n in merged PRs, Closes/Refs #n in commits, complete pbi/feature parents; optional project Status via `project-status`)
  close-merged-issues/  — On every push to release/*, closes the open issues merged into it as completed (already completed ones get milestone and comment too), sets the release milestone on closed PBIs and Bugs, with one comment `Merged into <branch> in #<pr>, ships with <milestone>` (Closes/Fixes/Resolves #n in merged PRs and commit footers, never Refs; complete pbi/feature parents, never epics; removes `merged`; outputs `closed`, `milestoned`)
  close-milestones/    — After the release tag `v<x.y.z>`, closes the open milestones that shipped with it (no open issue; a PR of the release or an issue it closes belongs to it) and renames `M<nnn> [<Topic>]` to `… (x.y.z)` (legacy `x.y.z` closed as is); pre-releases close nothing; run by `gh-release` (`close-milestones`) and `tauri-app.yml`; test `tests/close-milestones.test.sh`

pr-checks/
  readiness/            — Fails a PR that closes no issue (release and Renovate PRs exempt) or closes an issue with a not-ready label or an open blocker (inputs `not-ready-labels`, `require-issue`)
  adr/                  — Fails a PR that touches `governance.adrPaths` or closes a `needs-decision` issue without an added/changed ADR in `governance.adrDir`; new ADRs need a `Status:` line and a free number; config from the base branch, `governance.skipLabels` (default `skip-adr`) skips; `renovate/**` branches of the repository need no ADR for `adrPaths`
  spec/                 — Warns (`specMode: warn`, default) or fails (`require`) when a PR changes files under a `governance.specMap` glob without the mapped spec; tests and `.md` not counted; PR body line `no spec change needed` turns a failure into a warning
  workflows/            — actionlint and zizmor (offline, pinned) on `.github/` against a count baseline (`.github/workflows-baseline.json`, `<file>:<rule>`; a new finding or a fixed one still listed fails; `.github/zizmor.yml` honored: every exception with its reason, matched by file name, so `action.yml` covers all composite actions; the baseline of ci is empty since #318, test `tests/workflow-run-expressions.test.sh`: no `inputs.`/`github.event.` expression in a workflow `run:`); job `workflows` of `pr-checks.yml` (input `workflows`, default false) runs it only when the PR changes `.github/`; test `tests/pr-checks/workflows.test.mjs` (#316)
  persistence/          — Fails a PR whose added lines install background persistence (scheduled tasks, Run keys, autostart, services, LaunchAgents, systemd timers, cron) or whose NSIS/WiX scripts start a script host; `persistence-allowed: <accepted ADR>` in the file passes (#231)
  title/                — Fails a PR whose title is not a Conventional Commit or contradicts its commits (breaking → `!`, feat commit → feat title); hotfix PRs into the default branch need Conventional Commits; same-repository release and merge-back PRs exempt

issues/
  conventions/          — Sets the `[Level] ` title prefix from the level label (legacy `Epic:`/`Feature:`/`Bug:` prefixes replaced) and flags missing required sections with `needs-refinement`

project/
  reopen-status/        — On a reopened issue sets the project Status to Todo when it is Done (used by the `reopen-status` job of issues.yml; test `tests/project-reopen-status.test.sh`)
  needs/                — Keeps the project field Needs current: runs Sync-ProjectNeeds.ps1 of the skill `.agents/skills/github-project` of this repository (inputs `project-url`, `token`, `mode`, `issues`)

dotnet/
  setup/                — Installs .NET SDK, caches NuGet packages, optionally adds a private feed
  build/                — checkout + setup + restore + build (+ optional publish); default dotnet-project: **/*.{sln,slnx}
  test/                 — runs dotnet test with Coverlet coverage; default test-project: test/**/*.Test.csproj
  nuget/
    pack/               — dotnet pack → ./nupkgs/, uploads nupkgs artifact; default dotnet-project: **/*.{sln,slnx}
    publish/            — dotnet nuget push to any feed (optionally downloads artifact first)
    verify-package/     — inspects packed .nupkg for required file paths

python/
  setup/                — Installs Python + uv
  build/                — build Python package
  test/                 — runs Python tests
  pypi/publish/         — publishes to PyPI or private feed; credential input: api-key

docker/
  lint/                 — Lint Dockerfile with hadolint; includes checkout
  build/                — checkout + setup QEMU + buildx + build (no push); validates multi-arch build
  publish/              — setup QEMU + buildx + login + compute tags + build+push; NO checkout

rust/
  setup/                — Installs the Rust toolchain, caches cargo (`cache-save: 'false'` only restores; forwarded by `rust/ci`) and the Linux apt packages (cache action keyed by runner image and `apt-cache-version`, forwarded by `rust/ci`, `tauri/installers` and `tauri-app.yml`; optionally Tauri Linux libraries)
  ci/                   — cargo fmt --check, clippy -D warnings, test
  release-binary/       — Builds, packs (tar.gz/zip + SHA-256), smoke tests and uploads versioned binaries for one target

tauri/
  draft-release/        — Creates or finds the draft release of a version (shared by parallel installer jobs)
  installers/           — Versioned Tauri 2 installers for one runner; optional sidecars (`sidecar-package`, `sidecar-binary`, `sidecar-dir`) for `bundle.externalBin`; optional macOS signing and notarization (`sign-macos` and the six `apple-*` inputs, `apple-signing.sh`, test `tests/apple-signing.test.sh`)

node/
  setup/ build/ test/ ci/ publish/ — Node.js actions; `publish` takes `publish-directory` / `publish-directories`

.agents/skills/github-project/  — the skill `github-project`, installed from GravionLabs/skills with `/skills-manage` (`skills-lock.json`; update with `/skills-manage update`, never edit here): the user-invoked skill (`apply|sync|new`), `scripts/` (Set-ProjectStandard, Sync-ProjectNeeds, NeedsRules.psm1), `templates/` (callers `issue-events.yml`, `project-needs.yml`); the standard is described in `docs/project-standard.md`

scripts/
  Set-RepoRulesets.ps1  — Requires the check `PR checks` in the rulesets `main` and `release` of each repository and sets the merge methods of their `pull_request` rule (`main` merge only, `release` merge and squash) (`-Repo`/`-All`, `-Replace`, `-Context`, dry run without `-Apply`); tests `tests/project/set-repo-rulesets.test.ts`
  Set-RepoSecurity.ps1  — Sets and checks the security settings per repository (Dependabot alerts; public: secret scanning with push protection, private vulnerability reporting, fork PR approval, tag ruleset `version tags`; `-ImmutableReleases` per repository) (`-Repo`/`-All`, dry run without `-Apply`, idempotent); tests `tests/project/set-repo-security.test.ts`

.github/workflows/
  nuget-package.yml     — Full NuGet CI/CD: determine-version → build-test-pack (+ verify) → publish (main only)
  python-package.yml    — Full Python CI/CD: determine-version → build-test → publish (main only)
  docker-package.yml    — Full Docker CI/CD: determine-version ‖ lint → build-publish → release (main only)
  node-package.yml      — Full Node.js Package CI/CD: determine-version ‖ ci → publish → release
  angular-package.yml   — Full Angular Package CI/CD: same as node-package.yml with Angular defaults
  tauri-app.yml         — Full Rust CLI / Tauri 2 app CI/CD: determine-version → ci → draft → build ‖ installers → publish → changelog (inputs incl. `installer-sidecars` and `sign-macos` with the six `APPLE_*` secrets); the calling job must grant `contents: write`, `issues: write`, `pull-requests: read`, `id-token: write` and `attestations: write` (the `publish` job requests them; a caller granting less fails at startup, job permissions cannot be conditional; README example, `tests/tauri-app-workflow.test.sh`)
  pr-checks.yml         — Reusable PR checks: `readiness`, `adr`, `spec`, `title` and `persistence` jobs and the aggregate job `PR checks` (the only name a ruleset requires); inputs `readiness`, `adr`, `spec`, `title`, `persistence`, `not-ready-labels`, `require-issue`
  issues.yml            — Reusable issue workflow: add-to-project ‖ conventions ‖ needs (inputs `project-url`, `required-sections`, `levels`, `needs`, `mode`; secrets `GH_PAT` (fallback of `PROJECT_TOKEN`), `PROJECT_TOKEN`)
  issue-events.yml      — This repository's caller of issues.yml (workflow "Issue events"; replaced add-to-project.yml)
  project-needs.yml     — Central nightly Needs sync of every item of the project, all repositories (cron `17 3 * * *` + workflow_dispatch, issues.yml with `needs: true`, `mode: project`)
  release-branch.yml    — Reusable push-to-`release/**` workflow: release-pr → close-merged-issues (`closed` output) → project/needs for the closed issues (inputs incl. deprecated `project-status`, `project-url`, `require-pat`, `dry-run`; secrets `GH_PAT` (fallback of `PROJECT_TOKEN`), `PROJECT_TOKEN`)
  sync-wiki.yml         — Wiki sync: docs/**/*.md + README.md → GitHub Wiki
  vitepress-pages.yml   — Reusable VitePress → GitHub Pages (inputs `site-path`, `package-manager`, `pre-build`, `deploy`): PR/dispatch build only, push to main deploys; test `tests/vitepress-pages-workflow.test.sh`
  deploy-pages.yml      — Deprecated (use vitepress-pages.yml): MkDocs Material build → GitHub Pages
```

Migrating a repository with an inline workflow: see `docs/migration-guide.md`.

## Reusable Workflow: `nuget-package.yml`

Call with `uses: GravionLabs/ci/.github/workflows/nuget-package.yml@v1`.

### Inputs

| Input | Required | Default | Description |
|---|---|---|---|
| `dotnet-project` | No | `**/*.{sln,slnx}` | Path to .sln/.slnx or .csproj |
| `test-project` | No | `test/**/*.Test.csproj` | Glob for test projects |
| `dotnet-version` | No | `10.x` | .NET SDK version |
| `configuration` | No | `Release` | Build configuration |
| `gitversion-config-file` | No | `""` | Path to `GitVersion.yml` |
| `publish-feed-url` | **Yes** | — | Target NuGet feed URL |
| `feed-url` | No | `""` | Private restore feed URL |
| `feed-name` | No | `private-feed` | Private restore feed name |
| `feed-username` | No | `""` | Private feed username |
| `nuget-config` | No | `nuget.config` | NuGet config file path |
| `verbosity` | No | `minimal` | dotnet verbosity |
| `coverage-format` | No | `cobertura` | Coverage format |
| `force-publish` | No | `false` | Publish regardless of branch |
| `verify-package-files` | No | `""` | Newline-separated list of paths that must exist inside the .nupkg |

### Secrets

| Secret | Required | Description |
|---|---|---|
| `publish-api-key` | **Yes** | NuGet API key or PAT |
| `feed-token` | No | Token for private restore feed |
| `CI_APP_ID`, `CI_APP_PRIVATE_KEY` | No | GitHub App `GravionLabs CI`: its token (minted with the SHA-pinned `actions/create-github-app-token`) pushes the changelog commit; ruleset bypass actor |
| `GH_PAT` | No | Deprecated and ignored (fallback removed, #245) |

### Behavior

- **Versioning is internal**: the workflow runs `determine-version` itself. Do NOT pass a `version:` input.
- **Publish only on `main`** unless `force-publish: true`.
- **verify-package** runs immediately after `pack` in the same job — no artifact download needed. It acts as a pre-publish gate on PRs and a post-pack sanity check on `main`.
- The release job needs `contents: write`, `issues: write` and `pull-requests: read`; the calling job must grant them.
- The `environment: nuget-publish` is required on the publish job — configure this in the repository settings.

### Common Feed URLs

```
nuget.org:           https://api.nuget.org/v3/index.json
GitHub Packages:     https://nuget.pkg.github.com/{owner}/index.json
Azure Artifacts:     https://pkgs.dev.azure.com/{org}/_packaging/{feed}/nuget/v3/index.json
JFrog Artifactory:   https://{domain}/artifactory/api/nuget/v3/{repo}
```

### Minimal Example

```yaml
jobs:
  package:
    name: Package
    uses: GravionLabs/ci/.github/workflows/nuget-package.yml@v1
    with:
      publish-feed-url: https://api.nuget.org/v3/index.json
    secrets:
      publish-api-key: ${{ secrets.NUGET_API_KEY }}
```

## CI token: GitHub App `GravionLabs CI`

Release PR, changelog commit and Renovate use an installation token of the GitHub App (secrets `CI_APP_ID`, `CI_APP_PRIVATE_KEY`, minted with the SHA-pinned `actions/create-github-app-token`, required where a protected branch or the release PR needs it: a caller without them gets an error, not a silent `github.token`; the secret `GH_PAT` is ignored since #245). Project steps keep the classic PAT `PROJECT_TOKEN` (an app cannot access the user-owned project 17; GravionLabs/ci#128 moves it) and read and write through the REST `projectsV2` endpoints (Needs sync, `mark-merged-issues` Status: no GraphQL call); only `actions/add-to-project` (external action) and `Set-ProjectStandard.ps1` still use GraphQL. Setup and reasons: README, "GitHub App". Test: `bash tests/ci-app-token.test.sh`.

## Reusable Workflow: `docker-package.yml`

Call with `uses: GravionLabs/ci/.github/workflows/docker-package.yml@v1`.

### Inputs

| Input | Required | Default | Description |
|---|---|---|---|
| `image-name` | **Yes** | — | Image name without registry (e.g. `org/myapp`) |
| `registry` | No | `ghcr.io` | Container registry hostname |
| `dockerfile` | No | `Dockerfile` | Path to the Dockerfile |
| `context` | No | `.` | Docker build context |
| `platforms` | No | `linux/amd64,linux/arm64` | Target platforms |
| `build-args` | No | `""` | Newline-separated build arguments |
| `gitversion-config-file` | No | `""` | Path to `GitVersion.yml` |
| `main-branch` | No | `main` | Branch from which full version tags are published |
| `force-publish` | No | `false` | Publish regardless of branch |
| `changelog-file` | No | `CHANGELOG.md` | Path to changelog for release notes |
| `release-tag-prefix` | No | `v` | Git tag prefix |

### Secrets

| Secret | Required | Description |
|---|---|---|
| `registry-username` | **Yes** | Registry username |
| `registry-token` | **Yes** | Registry token (e.g. `GITHUB_TOKEN` for GHCR) |
| `CI_APP_ID`, `CI_APP_PRIVATE_KEY` | No | GitHub App `GravionLabs CI`: its token (minted with the SHA-pinned `actions/create-github-app-token`) pushes the changelog commit; ruleset bypass actor |
| `GH_PAT` | No | Deprecated and ignored (fallback removed, #245) |

### Tag Strategy

- **On `main`:** `latest`, `{major}`, `{major}.{minor}`, `{major}.{minor}.{patch}`, `{docker-version}`
- **On other branches:** `{docker-version}` only (e.g. `1.2.3-alpha.4-abc1234`)

### Minimal Example

```yaml
jobs:
  docker:
    uses: GravionLabs/ci/.github/workflows/docker-package.yml@v1
    with:
      image-name: ${{ github.repository }}
    secrets:
      registry-username: ${{ github.actor }}
      registry-token: ${{ secrets.GITHUB_TOKEN }}
    permissions:
      packages: write
      contents: write
```

## Reusable Workflow: `issues.yml`

Call with `uses: GravionLabs/ci/.github/workflows/issues.yml@v1` from a workflow on `issues` and `pull_request` (not `pull_request_target`: GitHub blocks it in public repositories by default since 2026-12-02; it is still accepted where a policy allows it).

### Inputs

| Input | Required | Default | Description |
|---|---|---|---|
| `project-url` | No | `""` | Project URL; empty disables `add-to-project` |
| `required-sections` | No | `{}` | JSON map of level label to required headings; `{}` disables the section check |
| `levels` | No | `epic,feature,pbi,task,bug` | Level labels in precedence order |
| `needs` | No | `false` | Run the `needs` job (requires `project-url`) |
| `mode` | No | `event` | `needs` job: `event`, `full` (every item of the calling repository) or `project` (every item of the project, any repository) |

### Secrets

| Secret | Required | Description |
|---|---|---|
| `GH_PAT` | No | Deprecated, fallback of `PROJECT_TOKEN` |
| `PROJECT_TOKEN` | No | Classic PAT with scope `project`, plus `repo` for a private repository (fine-grained tokens and GitHub Apps cannot access user-owned projects), for `add-to-project` and the `needs` job; `PROJECT_TOKEN \|\| GH_PAT` |

### Behavior

- Three independent jobs, no checkout, no job-level `needs:` key. Titles and bodies are untrusted: read through the API only, never through `${{ }}`.
- **add-to-project:** `issues` opened/reopened/transferred and `pull_request` (or `pull_request_target`) opened/reopened; SHA-pinned `actions/add-to-project`. Missing `GH_PAT` = one warning, job green.
- **conventions** (`issues/conventions`): on open issues (opened, edited, labeled, unlabeled, reopened) with the `GITHUB_TOKEN`, so its edits trigger no rerun.
  - Title rule: the first label of `levels` the issue carries gives exactly one `[Level] ` prefix (`pbi` becomes `[PBI]`); other leading `[...]` and legacy `Epic:`, `Feature:`, `Bug:` prefixes are replaced. No level label: nothing happens.
  - Section rule: for levels in `required-sections`, headings (`##` to `####`, case-insensitive) that are missing add the label `needs-refinement` and one comment carrying the marker `<!-- gravionlabs-ci:issue-conventions -->` (updated, not duplicated); complete sections remove the label.
- **reopen-status** (`issues: reopened`, needs `project-url`, `permissions: {}`): runs `project/reopen-status`, which sets the project field `Status` of the issue's item to `Todo` when it is `Done` (other values stay), so the project workflow "Auto-close issue" does not close the reopened issue again. GraphQL (item, field, option, `updateProjectV2ItemFieldValue`); token `PROJECT_TOKEN || GH_PAT`; no token, issue outside the project or API error = warning/notice, green. Test: `bash tests/project-reopen-status.test.sh`.
- **needs** (opt-in `needs: true`, runs `project/needs`, `permissions: {}`): `issues` labeled/unlabeled/closed/reopened/milestoned/demilestoned and `pull_request` (or `pull_request_target`) opened/closed/ready_for_review sync the issue of the event (PR: number from the head branch) plus parent; dependents too on closed/reopened and on the label `merged`. `mode: full` (every item of the calling repository), `schedule` and `workflow_dispatch` sync every item of the repository; `mode: project` syncs every item of the project regardless of repository (no `q=repo:` filter; sub-issue, blocker and PR lookups use the item's own repository). Runs `Sync-ProjectNeeds.ps1` of this repository's skill `github-project` (never checks out caller or PR code). `mode: full` with `-Repo` reads only the calling repository's items (`q=repo:`); the script reads through REST only (project items with their fields, `sub_issues`, `dependencies/*` and `pulls` only where the item summaries announce data), so it uses no GraphQL budget. It also keeps the single-select field `Current` (`Yes` on the items of the current milestone of their repository; milestones read once per repository via REST). Token `PROJECT_TOKEN || GH_PAT`, classic PAT with scope `project` (plus `repo` for a private repository); none = one warning, green. Concurrency per issue/PR with cancel-in-progress.
- The calling job must grant `issues: write`. `secrets: inherit` works; passing only `PROJECT_TOKEN: ${{ secrets.PROJECT_TOKEN }}` keeps the caller least-privileged; fork PRs on `pull_request` receive no secret. The secret keeps the name `GH_PAT` (not kebab-case) so it matches the repository secret under `secrets: inherit`.
- This repository's caller is `.github/workflows/issue-events.yml` (workflow "Issue events"): top-level `permissions: {}`, `issues: write` on the job, `PROJECT_TOKEN` passed, `needs: true`. The central nightly sync of the whole project (all repositories; other repositories need no `project-needs.yml`) is `.github/workflows/project-needs.yml` (`mode: project`; its job also grants `issues: write` because GitHub validates all jobs of `issues.yml` at startup).

```yaml
on:
  issues:
    types: [opened, edited, labeled, unlabeled, reopened, transferred, closed, milestoned, demilestoned]
  pull_request:
    types: [opened, reopened, closed, ready_for_review]
permissions:
  issues: write
jobs:
  issues:
    uses: GravionLabs/ci/.github/workflows/issues.yml@v1
    with:
      project-url: https://github.com/users/<owner>/projects/<n>
      needs: true
      required-sections: '{"pbi":["Acceptance criteria"],"task":["Files","Done when"]}'
    secrets: inherit
```

Tests: `node --test "issues/conventions/*.test.mjs"` (quote the glob, Node 21+; a bare directory fails on Node 24) and `bash tests/issues-workflow.test.sh` (needs `yq` and `jq`); `project/needs`: `bash tests/project-needs.test.sh`; the scripts of the skill: `npm ci && npm test` (Vitest, `tests/project/`, needs pwsh). The `actionlint` job of `ci.yml` lints `.github/workflows/` (actionlint via `go install`, shellcheck pass off); `release` needs it, `test-issue-conventions` and `test-project-needs`; `bash tests/release-branch-workflow.test.sh` (in the `actionlint` job) covers `release-branch.yml`.

## Reusable Workflow: `pr-checks.yml`

Call with `uses: GravionLabs/ci/.github/workflows/pr-checks.yml@v1` from a workflow on `pull_request` (types opened, edited, synchronize, reopened); the caller job id is `pr-checks` and it grants `contents: read`, `issues: read`, `pull-requests: read` (no job writes; the retarget job was removed with ci#260, its inputs `retarget` and `release-branch` are no-ops). Jobs: `readiness`, `adr` (`.agents/config.json` of the base branch via the API; keys `governance.adrPaths|adrDir|skipLabels`, skills#65 pending), `spec` (`pr-checks/spec`, `governance.specMap|specMode`: warn or fail when mapped files change without their spec; PR body line `no spec change needed` downgrades), `title` (`pr-checks/title`, Conventional Commit title and commits) and the aggregate `result`, named `PR checks`: needs every job, `if: always()`, fails on failure or cancelled, passes on skipped. No checkout. Tests: `node --test "tests/pr-checks/*.test.mjs"` and `bash tests/pr-checks-workflow.test.sh`. This repository's caller is `.github/workflows/pr-checks-caller.yml` (`title` and `readiness` on, `adr`/`spec` off). Details: README, "pr-checks.yml".

## Reusable Workflow: `release-branch.yml`

Call with `uses: GravionLabs/ci/.github/workflows/release-branch.yml@v1` from a workflow on `push` to `release/**` (the file has no triggers of its own).

### Inputs

| Input | Required | Default | Description |
|---|---|---|---|
| `release-branch` | No | `""` | Release branch; empty = the triggering ref |
| `base` | No | `""` | Base branch of the release PR; empty = repository default branch |
| `label` | No | `""` | Deprecated no-op (warning when set) |
| `project-status` | No | `""` | Deprecated no-op (warning when set) |
| `project-url` | No | `""` | Project URL for the Needs sync; empty disables the sync |
| `require-pat` | No | `false` | Deprecated no-op: the workflow always fails without the app secrets |
| `dry-run` | No | `false` | Print what would change |

### Secrets

| Secret | Required | Description |
|---|---|---|
| `CI_APP_ID`, `CI_APP_PRIVATE_KEY` | No | GitHub App `GravionLabs CI`: the release PR created with its token triggers its required checks (a `GITHUB_TOKEN` PR does not) |
| `GH_PAT` | No | Deprecated and ignored (fallback removed, #245) |
| `PROJECT_TOKEN` | No | Classic PAT, scope `project` (plus `repo` for a private repository; fine-grained tokens and the `GITHUB_TOKEN` cannot write user-owned projects), for Status and Needs |

### Behavior

- One job, no checkout, top-level `permissions: {}`; the calling job must grant `contents: read`, `issues: write`, `pull-requests: write`. `secrets: inherit` works.
- Steps: mint the app token, fail without the app secrets (`require-pat` is a no-op), `versioning/release-pr`, `versioning/close-merged-issues` (output `closed` = issues closed in this run; `label` and `project-status` are deprecated no-ops with a warning), then `project/needs` with `issues: <closed>` (the issues plus parents and dependents). The Needs sync is skipped without `project-url`, without closed issues and on `dry-run` (which only prints that it would sync, since a dry run closes nothing). Only newly closed issues are synced; a failed sync is not retried by a rerun. Runs of one release branch are serialized (`concurrency`, no cancel).
- A caller can add `workflow_dispatch` with `dry-run` for a one-time run (`gh workflow run release-branch.yml --ref release/next -f dry-run=true`, then without); a reverted PR: reopen its issues by hand.
- Actions are referenced at `@v1`, the moving major tag (see "Releasing ci").
- Test: `bash tests/release-branch-workflow.test.sh`; the `actionlint` job of `ci.yml` lints it.

## Composite Actions

### `project/needs`

Keeps the project field `Needs` current by running `Sync-ProjectNeeds.ps1` (with `NeedsRules.psm1`) from `.agents/skills/github-project/scripts`, resolved from the action path of the same ref. Inputs: `project-url` (required), `token` (classic PAT, scope `project`, plus `repo` for a private repository; empty = warning, green), `mode` (`event`|`full`|`project`), `issues` (space/comma/newline-separated issue numbers; with `mode: event` each is synced with parents and dependents, independent of the event; invalid number = error). Event data reaches `needs.sh` through `env:` only. Test: `bash tests/project-needs.test.sh`; the scripts of the skill: `npm ci && npm test` (Vitest, `tests/project/`, needs pwsh).

### `issues/conventions`

Run on `issues` events (opened, edited, labeled, unlabeled, reopened) of open issues; used by `issues.yml`. Re-reads the issue, then sets exactly one `[Level] ` title prefix from the first `levels` label it carries (case-insensitive; leading `[...]` and legacy `Epic:`/`Feature:`/`Bug:` replaced; no level label: title unchanged). For levels in `required-sections` it adds or removes `needs-refinement` and keeps one marker comment `<!-- gravionlabs-ci:issue-conventions -->` up to date; a label it set is removed when the level no longer requires sections.
Inputs: `levels` (default `epic,feature,pbi,task,bug`), `required-sections` (JSON map level → heading array, default `{}`; invalid JSON or a non-array value fails with `Invalid required-sections JSON`), `token` (default `GITHUB_TOKEN`). Needs `issues: write`. Code: `conventions.mjs` (pure rules), `run.mjs` (API calls), tests in `conventions.test.mjs`.

### `versioning/determine-version`

Runs GitVersion on the full git history (`fetch-depth: 0` required in caller). Input `conventional-commits` (default `true`) passes Conventional Commit bump rules as `overrideConfig` (fix/perf/revert patch, feat minor, `type!` or `BREAKING CHANGE`/`BREAKING-CHANGE` footer major, `+semver:` escape hatch; they replace the caller's bump messages); `false` keeps the GitVersion defaults. The `*-package.yml` workflows and `tauri-app.yml` pass it through. Test: `bash tests/conventional-commits.test.sh`.

**Key outputs:** `semver`, `nuget-version`, `npm-version`, `python-version`, `docker-version`, `major`, `minor`, `patch`, `major-minor-patch`.

### `versioning/release-pr`

Run it on every push to `release/**`. It creates the PR `release: <x.y>` (`release: next` for `release/next`) from the release branch to the default branch when none is open, and refreshes title and body otherwise: the PRs merged into the release branch since it left the base (a reused branch name does not pull in the PRs of its earlier life) and one `Closes #n` line per issue they reference. Also accepts the rolling `release/next` (title `release: next`). Does nothing for other branches or branches that are not ahead of the base. Never merges, never closes; idempotent (an unchanged PR is left alone).
Inputs: `release-branch` (default: the triggering ref), `base` (default: repository default branch), `token`, `dry-run`. Needs `contents: read`, `pull-requests: write`.

Pass a PAT as `token`: a PR created with the default `GITHUB_TOKEN` does not trigger `pull_request` workflows, so required checks on the release PR would never run and the PR stays blocked.

```yaml
on:
  push:
    branches: ['release/**']
permissions:
  contents: read
  pull-requests: write
jobs:
  release-pr:
    runs-on: ubuntu-latest
    steps:
      - uses: GravionLabs/ci/versioning/release-pr@v1
        with:
          token: ${{ secrets.GH_PAT || github.token }}
```

The reusable workflow `release-branch.yml` wraps it together with `mark-merged-issues`.

Test: `GITHUB_REPOSITORY=<owner/repo> RELEASE_BRANCH=release/<x.y> DRY_RUN=true bash versioning/release-pr/release-pr.sh` (`GH_TOKEN` set).

### `versioning/close-release-issues`

Run it in the release job of the push to `main`, after `gh-release`. When the pushed commit is the merge of a `release/*` PR it closes, as completed with a "Shipped in v…" comment, every open issue referenced by `Closes|Fixes|Resolves #n` in the PRs merged into that release branch and in the release PR, the open sub-issues of those issues, and parents labeled `pbi` or `feature` whose sub-issues are all closed (repeating upwards; `epic` is never closed, parents in other repositories are skipped). Any other commit: no-op. Idempotent.
It also removes the label set by `mark-merged-issues` from every issue it closes and from referenced issues that are already closed (errors ignored).
Inputs: `version` (for the comment), `label` (default `merged`), `token`, `dry-run`. Needs `issues: write`, `pull-requests: read`, `contents: read`.

`versioning/gh-release` calls it by default (input `close-issues`, `continue-on-error`), so every release job gets it. The token needs `issues: write` and `pull-requests: read`; without them the step only warns. The release jobs of the reusable `*-package.yml` workflows and the `publish` job of `tauri-app.yml` request `issues: write` and `pull-requests: read` (besides `contents: write`), so the calling job must grant them: a reusable workflow that requests more than its caller allows fails at startup. `tauri-app.yml` calls this action itself in `publish`.

```yaml
      - uses: GravionLabs/ci/versioning/close-release-issues@v1
        with:
          version: ${{ needs.determine-version.outputs.semver }}
```

Test against a finished release: `GITHUB_REPOSITORY=<owner/repo> GITHUB_SHA=<release merge commit> DRY_RUN=true ASSUME_OPEN=true bash versioning/close-release-issues/close.sh` (`GH_TOKEN` set).

### `versioning/mark-merged-issues`

`Closes #n` only fires on the default branch, so issues merged into a release branch stay open until the release lands. Run this on every push to `release/**` (any `release/*` branch, incl. `release/next`): it labels every open issue delivered to the branch with `merged` (created once with `gh label create --force`) and comments once `Merged into <branch>; closes when the release lands on <base>.`. Issues = `Closes|Fixes|Resolves #n` in the PRs merged into the branch since it left the base, plus `Closes…` and `Refs #n` footer lines in the commit messages of `base...branch`; pull requests and closed issues are skipped. Parents labeled `pbi` or `feature` (same repository) whose open sub-issues all carry the label get it too, repeating upwards; `epic` never. Already labelled issues are left alone (idempotent). Missing permissions or API failures only warn (exit 0). `close-release-issues` removes the label when the release lands.
Optional project status: with `project-status` set (e.g. `In release`), the project items of exactly the issues labelled in this run (the MARKED set, parents included) also get that Status. The status is applied to the whole labelled set of the run, including issues labelled earlier, so a manually set Status may be overwritten. Items already `Done` or already at that Status are skipped; a project without a Status option of that name gets one warning per project; dry-run prints `would set #n to <status> in <project>`. Projects need a token with project access: pass `project-token` as a classic PAT with scope `project` (fine-grained tokens cannot access user-owned projects); when the token lacks access the step warns once with that cause and never fails.
Inputs: `release-branch` (default: the triggering ref), `base` (default: repository default branch), `label` (default `merged`), `token`, `dry-run` (prints `would label #n`), `project-status` (default empty = off), `project-token` (default: `token`). Needs `contents: read`, `issues: write`, `pull-requests: read`; the project calls need the PAT scope above, not a job permission.

```yaml
on:
  push:
    branches: ['release/**']
permissions:
  contents: read
  issues: write
  pull-requests: read
jobs:
  mark-merged-issues:
    runs-on: ubuntu-latest
    steps:
      - uses: GravionLabs/ci/versioning/mark-merged-issues@v1
        with:
          project-status: In release
          project-token: ${{ secrets.GH_PAT }}
```

Output `labelled`: space-separated numbers of the issues newly labelled in the run. The reusable workflow `release-branch.yml` wraps this action with `release-pr` and a Needs sync.

Test: `GITHUB_REPOSITORY=<owner/repo> RELEASE_BRANCH=release/next DRY_RUN=true [PROJECT_STATUS='In release' PROJECT_TOKEN=<pat>] bash versioning/mark-merged-issues/mark.sh` (`GH_TOKEN` set). Unit tests for both scripts against a fake `gh`: `bash tests/versioning.test.sh`.

### `versioning/close-merged-issues`

Run it on every push to `release/**`: it closes (`--reason completed`) every open issue referenced by `Closes|Fixes|Resolves #n` in the PRs merged into the branch since it left the base and in the footer lines (not the subject) of the commit messages of `base...branch`; `Refs #n` never closes (partial deliveries use it with `## Not delivered`). Pull requests and issues closed as not planned are skipped. An issue already closed as completed gets the milestone (same rule), the comment (only when none starts with ``Merged into `<branch>` ``), the label removal and the parent check, unless it has a milestone and that comment (unreadable comments: warning, skipped); dry run `would comment on #n: …`; it is in `milestoned`, never in `closed`. Each closed issue gets one comment ``Merged into `<branch>` in #<pr>, ships with <milestone title>.`` (no milestone: `the next release`; a commit without `(#n)` in its subject is named by its short SHA). Parents labeled `pbi` or `feature` (same repository) whose sub-issues are all closed are closed too, repeating upwards; `epic` never; an open sub-issue in another repository blocks. The label `merged` is removed from the issues it closes. Release milestone = the open milestone with the lowest `M<nnn>` (`M007` < `M007.1` < `M008`), without one the lowest open `x.y.z`: every closed issue labelled `pbi` or `bug` (never `epic`, `feature`, `objective`, `release-test`) without an open milestone gets it before the comment; none open or a failed write only warns. The comment is posted only after the close succeeded and never twice, so a rerun closes and comments nothing. Missing permissions only warn (exit 0).
Inputs: `release-branch` (default: the triggering ref), `base` (default: repository default branch), `token`, `dry-run` (prints `would close #n: <comment>`). Output `closed`: space-separated issues closed in the run; `milestoned`: those that got the release milestone (both empty on a dry run, which prints `would set <milestone> on #<n>`). Needs `contents: read`, `issues: write`, `pull-requests: read`.

Test: `GITHUB_REPOSITORY=<owner/repo> RELEASE_BRANCH=release/next DRY_RUN=true bash versioning/close-merged-issues/close.sh` (`GH_TOKEN` set); unit tests in `bash tests/versioning.test.sh`.

### `versioning/create-version-tag`

Creates and pushes a `v{version}` tag. Idempotent — skips if tag already exists.
Requires `contents: write` permission.

### `dotnet/build`

Full checkout + SDK setup + restore + build. Optionally `publish: true` for apps.
Default `dotnet-project`: `**/*.{sln,slnx}`.

### `dotnet/test`

Runs `dotnet test` with Coverlet. Default `test-project`: `test/**/*.Test.csproj`.
Uploads test results and coverage as artifacts.

### `dotnet/nuget/pack`

`dotnet pack` → `./nupkgs/`. Uploads `nupkgs` artifact. Requires `version` input.
Default `dotnet-project`: `**/*.{sln,slnx}`.

### `dotnet/nuget/publish`

`dotnet nuget push` to any feed. Set `download-artifact: true` when running in a separate job.

### `dotnet/nuget/verify-package`

Inspects `./nupkgs/*.nupkg` for required paths. Must run in the same job as `pack`.

### `docker/lint`

Lints a Dockerfile with hadolint. Inputs: `dockerfile`, `hadolint-config`. Includes checkout.

### `docker/build`

Builds a multi-arch image (no push) to validate the build. Includes checkout.
Inputs: `image-name`, `dockerfile`, `context`, `platforms`, `build-args`.

### `docker/publish`

Builds and pushes a multi-arch image with version tags. **No checkout** — runs after `docker/build` in the same job.
Inputs: `image-name`, `registry`, `registry-username`, `registry-token`, `dockerfile`, `context`, `platforms`, `build-args`, `docker-version`, `major`, `minor`, `patch`, `main-branch`.

### `node/ci`

Lint → build → test with a single setup and dependency installation. Wraps `node/setup`, lint, build, and test. Used internally by `node-package.yml` and `angular-package.yml`.

### `pages/deploy`

Builds a MkDocs site (Material theme) and uploads it as a GitHub Pages artifact.
Inputs: `docs-path` (default: `docs`), `mkdocs-config-file` (default: `mkdocs.yml`), `python-version` (default: `3.12`).
Requires `pages: write`, `id-token: write` permissions on the calling job — use the `deploy-pages.yml` reusable workflow for a complete setup.

## Architecture and Conventions

- Versioning uses [GitVersion](https://gitversion.net/) — the repo needs a `GitVersion.yml`.
- All dotnet actions use `--no-build` where possible to avoid redundant builds.
- The `nupkgs` artifact is the handoff between `build-test-pack` and `publish` jobs.
- Python actions mirror the dotnet structure but use `uv` for package management.
- Docker multi-arch builds require QEMU (ARM emulation) — always set up via `docker/setup-qemu-action`.
- `docker/publish` has no checkout step; it relies on the checkout done by `docker/build` in the same job.
- **`dotnet-project` vs `test-project`**: these are intentionally separate. `dotnet-project` targets the solution/library (`.sln`/`.slnx`); `test-project` targets the test projects (`.csproj`).

## Parameter Naming Conventions

- Tool-specific identifiers get a tool prefix: `dotnet-version`, `dotnet-project`, `test-project`, `python-version`, `uv-version`, `gitversion-version-spec`, `gitversion-config-file`.
- Generic flags do not: `configuration`, `verbosity`, `coverage-format`, `upload-results`.
- Infrastructure params: `feed-url`, `feed-name`, `feed-token`, `api-key`.
- Credential secrets follow the pattern `publish-api-key` (not `api-token`).

## Releasing ci

- Work goes through PRs into the rolling `release/next` branch (CI checks run on those PRs). Hotfixes are the exception: `fix/<nr>-<slug>` from `main`, merged directly into `main`, then merge `main` back into `release/next`.
- `GitVersion.yml` sets only `branches: release: { regex: ^release/next$ }` (no `increment`): the version follows the Conventional Commits, on `release/next` and on `main` alike. `release/next` carries a pre-release version (GitVersion's default label, observed as `1.1.0-beta.1`, not configured here).
- Merging `release/next` into `main` releases the next version; the `release` job of `ci.yml` tags it (`v<x.y.z>`), publishes it and moves the major tag `v<major>` to it (`versioning/move-major-tag`). Every caller uses `@v1` (README "Pinning to a Specific Version", #287), never `@main` or a commit SHA. `v1` is protected by the ruleset `major tags`: only the CI app moves it, so the release job needs `CI_APP_ID` and `CI_APP_PRIVATE_KEY`.
- **Workflow checkouts set `persist-credentials`.** `false` unless a later step of the job pushes with the checkout token (`ci.yml` release, `tauri-app.yml` changelog: `true` with a comment); `tests/checkout-credentials.test.sh` fails on a checkout without it (#314).
- **Third-party actions are pinned to a commit SHA.** Every `uses:` of an action outside GravionLabs, in `.github/workflows/` and in every composite `action.yml`, is `owner/action@<40-character SHA> # v<x.y.z>`: the commit of that release tag, with the version as a comment. A tag (`@v4`) can be moved by the owner of the action, and the next run would execute the new code with the callers' signing keys and tokens. `tests/pinned-actions.test.sh` fails on a tag, a branch, a SHA without the full version comment; Renovate raises SHA and comment together (`helpers:pinGitHubActionDigests` in `renovate.json`). To add an action: take the commit of its release tag (`git ls-remote https://github.com/<owner>/<action> 'refs/tags/v<x.y.z>^{}'`, without `^{}` for a lightweight tag), never a SHA copied from elsewhere.
- **Renovate preset.** `default.json` at the root is the preset every repository extends (`github>GravionLabs/ci`): 7 days minimum release age, `strict`, digest pins (none for `GravionLabs/ci`), security fixes and `GravionLabs/ci` exempt; no schedule, labels or groups. `release-next.json` is the opt-in preset of a repository on `release/next` (`github>GravionLabs/ci:release-next`, #326): base branch `release/next`, one group for every non-major update and security fix. `renovate.json` of this repository extends it and turns Renovate off for the self-references. `.npmrc` has `min-release-age=7`. Tests: `bash tests/renovate-preset.test.sh`, job `Test: Renovate preset`. Rule and adoption: `docs/project-standard.md`, "Dependency updates and minimum release age".
- **Self-references follow the major tag.** Every `uses: GravionLabs/ci/...` inside this repository (reusable workflows, composite actions) is `@v<major>` of the next release, so a caller on `@v1` runs the actions of the same line. `tests/self-references.test.sh` fails on `@main`, a SHA or another major; a breaking change (`feat!:`) raises them to `@v2` in the same pull request. A caller pinned to an exact `@v1.x.y` still gets the nested actions of `@v1`.
- **The bump comes from Conventional Commits.** `ci.yml` runs `determine-version` with `conventional-commits: 'true'`: a `feat:` commit (squashed PR title) on `release/next` makes the merge into `main` a minor, `<type>!:` or a `BREAKING CHANGE:` footer a major, everything else a patch. No `+semver: minor` footer is needed; `+semver:` stays as an escape hatch. Without the rules a plain `--no-ff` merge is only a patch (GitVersion ignores the branch rule on `main`); `tests/determine-version.test.sh` asserts that, `tests/conventional-commits.test.sh` the Conventional Commit cases.
- **A breaking footer must be the last paragraph of the commit body**: `determine-version` does not match a `BREAKING CHANGE:` mid-body (a squash body with `## Verification` or `Closes` after it). The sprint-mode removal (#166) is deliberately released as a v1 minor (owner decision, #174): `CHANGELOG.md` states it and `cliff.toml` (`commit_preprocessors`) keeps the note when `update-changelog` regenerates the file from history. Do not add a footer or move self-references to `@v2` for it.
- Patch releases come only from hotfixes merged directly into `main` (for example `1.1.1`).

## Safe Change Checklist

- When adding a new input to an action, add a corresponding entry to the relevant reusable workflow if it should be surfaced there.
- Run `python3 scripts/generate_docs.py` after changing action inputs/outputs to regenerate README tables.
- Add `<!-- action-docs:inputs source="..." -->` markers if adding a new action section to README.md.
- For glob inputs in bash `run:` steps, always add `shopt -s globstar nullglob` before the command.
- Target PRs at `release/next`; see "Releasing ci".
