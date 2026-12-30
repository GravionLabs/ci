# Project standard

One reproducible GitHub Project (v2) layout for all GravionLabs repositories. `pwsh scripts/Set-ProjectStandard.ps1` of the [github-project skill](../.agents/skills/github-project/SKILL.md) applies it (`/github-project apply|sync <nr>`); always run `-DryRun` first. A second run reports `No changes.`

## Status and fields

| Field | Values | Meaning |
|:--|:--|:--|
| Status | `Todo`, `In progress`, `Done` | Issues close when their pull request is merged into a release branch (`release-branch.yml` of GravionLabs/ci, `versioning/close-merged-issues`), so there is no Status between `In Progress` and `Done`; the built-in workflow "Item closed" sets `Done`. `-RemoveInReleaseStatus` drops the `In release` of the old standard (items: closed to `Done`, open to `Todo`; dry run first). |
| Level | Epic, Feature, PBI, Task, Bug | Hierarchy level. `-Sync` fills an empty Level from the labels, fallback the title prefix. |
| Current | `Yes` (GREEN) | Marks the items of the current milestone of their repository. Created when missing; `Sync-ProjectNeeds.ps1` sets it (view `Current milestone` filters `current:Yes`). |
| Needs | see below | What the item waits for. Created when missing; an existing field keeps its options and ids and only gets missing options appended. |

### Needs

| Option | Colour | Means for the owner and the loop |
|:--|:--|:--|
| Planning | BLUE | The item has to be planned (`issue-planning`) before work starts. Owner action. |
| Decision | ORANGE | An owner decision is open (the planner marks such items with the label `needs-decision`, which `issue-planning` creates on publish; this script does not sync it). Owner action. |
| Review | YELLOW | A pull request or result waits for an owner review (label `needs-review`). Owner action. |
| Blocked | RED | Cannot proceed; the loop skips it. |
| Ready | GREEN | Planned and unblocked: the loop may pick it up. |
| In progress | PURPLE | A runner or person is working on it. |
| Release review | PINK | The release content waits for an owner review. Owner action. No rule sets it any more (#182); kept so existing fields and the view `Needs me` stay valid. |

`-Sync` also runs `Sync-ProjectNeeds.ps1`, which sets Needs of every open item. Rule order, first match wins:

1. Closed: Needs is cleared.
2. Label `needs-decision`: Decision.
3. Label `needs-review`: Review.
4. Blocked-by link to an open blocker: Blocked (a closed blocker is resolved; during the migration an open blocker that still carries the label `merged` counts as resolved too).
5. Open pull request for the issue or Status `In Progress`: In progress.
6. Epic without Feature, Feature without PBI, PBI without Task and without label `planned`: Planning.
7. Otherwise Ready (Epics and Features: cleared).

The sync also resets a stale Status `In Progress` (open issue without open pull request head `(^|/)<nr>-`: Todo; closed issue: Done), reports open issues without Level per repository and warns about repositories with open issues that are not in the project; none of these fails the run.

The project comes from `-Owner`/`-Number`, else `.agents/project.json` (`{"owner": "...", "number": 17}`), else `project-url:` in `.github/workflows/add-to-project.yml`, else in the first other `.github/workflows/*.yml|yaml` (name order) that has one, e.g. `issue-events.yml`. A failing Needs sync prints one warning; the run still exits 0.

`issue-events.yml` (reusable `issues.yml` of GravionLabs/ci) adds new issues to the project and syncs Needs and Current on label, close, milestoned, demilestoned and pull request events and `release-branch.yml` (reusable `release-branch.yml`) syncs the issues it closes; `project-needs.yml` of GravionLabs/ci is the central nightly sync of every item of the project, across all repositories (reusable `issues.yml`, mode `project`, 03:17 UTC).

### Needs sync in other repositories

Other repositories of the project keep Needs current with the caller `issue-events.yml` of the reusable `issues.yml` of GravionLabs/ci in `.agents/skills/github-project/templates/`. They need no `project-needs.yml`: the nightly sync of GravionLabs/ci covers their items too (one `project-needs.yml` per project is enough; a second one only repeats the work).

1. Copy `issue-events.yml` (label, close and pull request events, `needs: true`) to `.github/workflows/`.
2. Replace `<owner>` and `<n>` in `project-url` (`https://github.com/users/<owner>/projects/<n>`).
3. Store a classic PAT with scopes `repo` and `project` as the secret `PROJECT_TOKEN` (`GH_PAT` is the deprecated fallback); a fine-grained token, a GitHub App or the `GITHUB_TOKEN` cannot write a user-owned project. Release PRs, changelog commits and Renovate use the GitHub App `GravionLabs CI` (secrets `CI_APP_ID`, `CI_APP_PRIVATE_KEY`, see the ci README). Inputs and tokens: GravionLabs/ci README (`issues.yml`).

## Views

Views are matched by name. Missing ones are created, existing ones are never touched. Sorting cannot be set through the API.

| View | Layout | Filter | Group | Purpose |
|:--|:--|:--|:--|:--|
| Hierarchy | table | `is:open` | none | Epic to Task tree of everything open. |
| Board | board | `-label:epic,feature -status:Done` | columns: Status | Day-to-day board. |
| Backlog | table | `is:open -label:epic,feature` | rows: Parent issue | Open work not yet merged. |
| Recently closed | table | `is:closed` | none | Audit trail. |
| Milestones | table | `has:milestone -level:Epic,Task` | rows: Milestone | Items per milestone, open and closed. |
| Current milestone | board | `current:Yes -level:Epic,Task` | columns: Status, rows: Repository | Done versus all items of the current milestone per repository. |
| Needs me | board | `is:open needs:Planning,Decision,Review,"Release review"` | columns: Needs | Everything that waits for the owner. |
| Ready for loop | table | `is:open needs:Ready -level:Epic,Feature,Task` | rows: Parent issue | PBIs and Bugs the loop may take. |
| Blocked | table | `is:open needs:Blocked` | none | Blocked items. |

The sprint mode was removed. With `-RemoveDefaultViews` the script deletes `View <n>` and `Probe` (only when all standard views exist) and `Release next` (left the standard) and the old views `Sprint`, `Sprint next` and `Sprint planning` (whenever they exist). `-RemoveSprintField` deletes the iteration field `Sprint`; without it the field stays.

### Manual steps

The script prints them; the API cannot do them:

- Hierarchy: enable "Show hierarchy".
- Recently closed: sort by Closed, descending.
- Milestones: sort by Milestone, ascending.
- Project Workflows: enable "Auto-archive items" with `is:closed updated:<@today-14d` (keeps the project small; Milestones shows closed items until archived).
- Archived items cannot be edited: `Set-ProjectStandard.ps1` does not plan them, and one archived between read and write is skipped with a warning (no retry); `Sync-ProjectNeeds.ps1` skips it the same way. Both end with `skipped (archived): <n>`.
- Project Workflows: enable "Item closed" to Status `Done`.

## Labels

| Label | Colour | Description | Set by |
|:--|:--|:--|:--|
| `planned` | `0E8A16` | Task breakdown published or single-task plan approved | `issue-planning` (`references/publish.md` § 5) on the PBI when Tasks are published or a single-task plan is approved. Nothing removes it. |
| `needs-review` | `FBCA04` | Waiting for an owner review | Set by hand or by a skill when an item waits for review. |

With `-Sync` the script ensures `planned` and `needs-review` (colour and description as above) in every repository linked to the project via `gh label create --force`. The label `merged` left the standard (#182): issues close on merge into a release branch. Until no open issue carries it any more, an open blocker with `merged` counts as resolved.

## Versioning and merge methods

`versioning/determine-version` derives the version from Conventional Commits (`fix:`/`perf:`/`revert:` patch, `feat:` minor, `<type>!:` or `BREAKING CHANGE:` major; `+semver:` is the escape hatch). This only works with these merge methods, set per ruleset:

| Target | Merge method | Why |
|:--|:--|:--|
| `release/**` | merge and squash (squash for feature PRs, merge for the merge-back of `main`) | PR title = squash commit = bump; the title is the one checked place, discarded intermediate commits do not count |
| default branch | merge commit only | `release/next` into `main` keeps the `feat:`/`fix:` commits visible to GitVersion and git-cliff |
| hotfix into `main` | merge commit | same reason |

Limit in 0.x: a breaking change jumps to 1.0.0; avoid `!` there or use `+semver: minor` deliberately.

## Repository security settings

Set by `scripts/Set-RepoSecurity.ps1` (dry run without `-Apply`, idempotent; GravionLabs/ci#239, #244). They were applied by hand on 2026-11-17; the script sets them on a new repository and shows a changed one as `PLAN`.

| Where | Setting | Why |
|:--|:--|:--|
| all repositories | Dependabot alerts | A known vulnerability in a dependency is reported even where Renovate is not configured |
| all repositories | Squash commit: title = PR title (`squash_merge_commit_title: PR_TITLE`), message = PR body (`squash_merge_commit_message: PR_BODY`) | GitVersion and git-cliff read the version bump from the commit subject, so it must be the Conventional Commit title of the pull request. With the GitHub default (`COMMIT_OR_PR_TITLE` / `COMMIT_MESSAGES`) the subject can be `Merge pull request #38 from …` with the `feat(…)` line only in the body, and the release gets the wrong bump |
| public repositories | Secret scanning and push protection | A token or key in a push is blocked before it is public |
| public repositories | Private vulnerability reporting | A finding reaches the owner without a public issue |
| public repositories | Approval of fork pull requests: `all_external_contributors` | A workflow of an outside contributor runs only after the owner approved it, so it cannot reach secrets |
| public repositories | Tag ruleset `version tags` on `refs/tags/v*.*.*`: `deletion`, `update`, `non_fast_forward`, no bypass actor | A release tag cannot be moved or deleted, not even with a stolen token; callers that pin a commit SHA of a tag rely on it |
| per repository, `-ImmutableReleases` | Immutable releases | A published release, its assets and its tag can no longer be changed |

Settings that need a public repository are skipped for a private one with a line that says so. **Immutable releases are a switch per repository and off by default** (the script never switches them off): a release workflow that uploads assets after it published the release breaks with it. `tauri-app.yml` uploads everything first and publishes last, so its callers can turn them on; poimen and nixe have their own `release.yml` and get the same order first. Not set: "require actions to be pinned to a full-length commit SHA" (open decision of GravionLabs/ci#239; it stays off where `@v1` is used).

## Moving major tag

A repository whose callers use a moving major tag (`GravionLabs/ci/...@v1`) protects that tag with the ruleset `major tags` (GravionLabs/ci#249):

| Setting | Value |
|:--|:--|
| Target | tag |
| Include / exclude | `refs/tags/v*` / `refs/tags/v*.*.*` (the exact release tags belong to the ruleset `version tags`, which nobody bypasses) |
| Rules | creation, update, deletion, non-fast-forward |
| Bypass actors | only the GitHub App `GravionLabs CI` (always); no repository role |

The release job creates the app token before it tags and moves `v<major>` with `versioning/move-major-tag` and `token: <app token>`; without the app secrets the job fails at the step `Require CI app`, not with a rejected push. Create the ruleset only after the release job moves the tag with the app token (the other order blocks the next release). It protects against a leaked token with `contents: write` (workflow token, fine-grained PAT, app token of another repository); the owner of the repository can still edit or disable it, so it does not protect against a taken-over owner account.

## Dependency updates and minimum release age

A release of a dependency that is younger than 7 days reaches neither a lockfile nor a build (owner decision 2026-11-17, GravionLabs/ci#239). A compromised release of a package, crate or action is usually withdrawn within days; the lockfile already protects installs in CI, the age protects the moment the lockfile changes (Renovate, lockfile maintenance, a local install). Three settings, one per place:

| Where | Setting |
|:--|:--|
| Renovate (npm, cargo, NuGet, GitHub Actions, Docker) | `extends: ['config:recommended', 'github>GravionLabs/ci']` in `renovate.json` or `.github/renovate.json5`; no `minimumReleaseAge` of its own |
| pnpm | `minimumReleaseAge: 10080` in `pnpm-workspace.yaml` (minutes) |
| npm | `min-release-age=7` in `.npmrc`, next to every `package-lock.json` (days) |

The preset is [`default.json`](../default.json) of this repository: `minimumReleaseAge: '7 days'`, `internalChecksFilter: 'strict'` (a version that is too young is not proposed at all) and `helpers:pinGitHubActionDigests` (every action outside GravionLabs is a commit SHA with the version as a comment). It sets no schedule, labels, groups or automerge: those stay with the repository.

The preset also keeps `typescript` below 6.1 (`allowedVersions`): Angular supports 6.0 only. Raise the limit with the Angular update that allows more.

Renovate keeps at most two pull requests open at a time (`prConcurrentLimit: 2` in the preset). Which branch they target depends on the repository (owner decisions 2026-11-18, GravionLabs/ci#261, and 2026-12-05, GravionLabs/ci#325):

- **Without a release branch:** against the default branch; the repository sets no `baseBranchPatterns`.
- **With the rolling release branch `release/next`:** the repository also extends [`release-next.json`](../release-next.json): `extends: ['config:recommended', 'github>GravionLabs/ci', 'github>GravionLabs/ci:release-next']`. Its pull requests target `release/next` (`baseBranchPatterns`), so a dependency update reaches `main` with the release and `main` never needs a back-merge into `release/next`; every minor, patch, pin and digest update and every security fix (`vulnerabilityAlerts.groupName`) comes in one pull request, `all non-major dependencies`, and every major in a second one, `all major dependencies` (#365). Below 1.0 a minor step may break the build, so a minor update of a dependency whose current version is below 1.0 is in `all major dependencies` too, for every package manager (#406): the last rule matches `matchCurrentVersion` and sets the branch of the majors, `major-all-major`. Its patch, pin and digest updates and its security fixes stay in the non-major group. A security fix that needs a major gets the branch `major-all-non-major`, and the monthly lock file maintenance has its own pull request: Renovate groups neither by update type. A version the repository must not take stays out with `allowedVersions`. The repository removes its own `groupName` rules (a later rule would split the group again) and keeps its holds (`allowedVersions`, `enabled: false`). Between a release merge and the recreated `release/next` (`gh-release`, `recreate-branch`) Renovate finds no base branch and skips that run.

Exemptions:

- **Security fixes:** a pull request for a known vulnerability is not held back by Renovate (`vulnerabilityAlerts.minimumReleaseAge: null`). The age of the package manager still applies on install; exempt the fixed version there when it is younger.
- **GravionLabs/ci:** exempt in the preset (own code) and kept away from the digest pin (`pinDigests: false`, #287): every repository follows `@v1`, so it needs no rule of its own and a new major is proposed at once.
- **The helix packages (`@gravionlabs/helix-*`):** exempt in the preset (own code, owner decision 2026-11-18, GravionLabs/ci#253): a package rule for the npm datasource sets `minimumReleaseAge: null`, so an app gets a new helix release at once. No other `@gravionlabs/*` package and no third-party package is exempt. The age of the package manager still applies on install, so an app that follows helix closely exempts the packages there permanently, not with an exact version that is removed again: `minimumReleaseAgeExclude: ['@gravionlabs/helix-*']` in `pnpm-workspace.yaml`. pnpm takes the pattern (verified with pnpm 12.9.1: an excluded name matched by `m*` installs, without the entry the install fails). npm has the same setting for `.npmrc` (`min-release-age-exclude`, present in npm 11.20; the pattern syntax is not verified here).
- **agent-scripts (`GravionLabs/agent-scripts`):** exempt in the preset (own code, owner decision 2026-12-20, GravionLabs/ci#374). It is a Cargo git dependency with a tag (`agent-scripts = { git = "https://github.com/GravionLabs/agent-scripts", tag = "v0.2.0" }`), which Renovate looks up as `github-tags` of the repository; a package rule for that datasource and that name sets `minimumReleaseAge: null`. Cargo has no release age on install, so a consumer needs no setting of its own.

Check: `bash tests/renovate-preset.test.sh`; the job `Test: Renovate preset` of `ci.yml` also runs `renovate-config-validator --strict` on `default.json`, `release-next.json` and `renovate.json`.
