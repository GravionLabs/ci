# Gravion CI

A collection of reusable GitHub Actions (composite actions) and reusable workflows for use across Gravion repositories.

## Repository Structure

```
dotnet/
├── build/                  # Checkout, build, and optionally publish a .NET project
├── test/                   # Run unit tests with Coverlet code coverage
├── setup/                  # Set up .NET SDK, NuGet cache, optional private feed
└── nuget/
    ├── pack/               # Pack a .NET project as a NuGet package
    ├── publish/            # Publish .nupkg files to a NuGet feed
    └── verify-package/     # Verify that expected files are present in a packed .nupkg
python/
├── build/                  # Checkout, set version, sync deps, and build a Python package
├── test/                   # Run pytest with code coverage
├── setup/                  # Set up uv and Python with dependency cache
└── pypi/
    └── publish/            # Publish to PyPI (Trusted Publishing) or a private feed
docker/
├── lint/                   # Lint a Dockerfile using hadolint
├── build/                  # Build a multi-arch Docker image (no push — validates build)
└── publish/                # Build and push a multi-arch Docker image with version tags
versioning/
├── determine-version/      # Determine SemVer from git history (GitVersion)
├── create-version-tag/     # Create and push a git tag
├── gh-release/             # Create the GitHub Release; optionally recreate release/next afterwards
├── move-major-tag/         # Move the major tag (v1) to a release tag (v1.4.0)
├── mark-merged-issues/     # Label issues merged into a release/* branch (removed again by close-release-issues)
├── close-merged-issues/    # Close the issues merged into a release/* branch and comment where they ship
└── close-milestones/       # Close the milestones shipped with a release tag and add the version to their title
sbom/
└── generate/               # SBOM (SPDX JSON) of a path or an image, attested when the permissions are granted
renovate/
└── check-result/           # Fail a Renovate run that ends with another result than "done"
issues/
└── conventions/            # Set the "[Level] " title prefix and flag missing required sections of issues
project/
└── needs/                  # Keep the project field Needs current (Sync-ProjectNeeds.ps1)
security/
└── dependabot-issues/      # One open issue per package with an open Dependabot alert
wiki/
└── sync/                   # Sync docs/**/*.md and README.md to the GitHub Wiki
rust/
├── setup/                  # Set up the Rust toolchain and cargo cache (optionally Tauri system libraries)
├── ci/                     # cargo fmt --check, clippy -D warnings and tests with a single setup
├── release-binary/         # Build, pack (tar.gz/zip + SHA-256), smoke test and upload a versioned binary for one target
tauri/
├── draft-release/          # Create or find the draft release of a version, so parallel installer jobs share it
├── installers/             # Versioned Tauri 2 installers for one runner, attached to the draft release
node/
├── setup/                  # Set up Node.js and npm cache
├── build/                  # Install deps and build a Node.js project
├── test/                   # Run Node.js unit tests with coverage collection and result publishing
├── ci/                     # Lint → build → test with a single setup and dependency installation
└── publish/                # Configure npm registry auth and publish a package
.github/workflows/
├── nuget-package.yml       # Reusable NuGet CI/CD workflow (version → build → test → pack → verify → publish)
├── python-package.yml      # Reusable Python CI/CD workflow (version → build → test → publish)
├── docker-package.yml      # Reusable Docker CI/CD workflow (version → lint → build → publish → release)
├── node-package.yml        # Reusable Node.js Package CI/CD workflow
├── angular-package.yml     # Reusable Angular Package CI/CD workflow (Angular CLI defaults)
├── tauri-app.yml           # Reusable Rust CLI and Tauri 2 app workflow (version → checks → binaries ‖ installers → publish → changelog)
├── pr-checks.yml           # Reusable PR checks workflow (all checks in one job "PR checks")
├── issues.yml              # Reusable issue workflow (add to project, title/section conventions, project Needs)
├── issue-events.yml        # This repository's caller of issues.yml (workflow "Issue events")
├── project-needs.yml       # Central nightly Needs sync of the whole project (workflow "Project needs")
├── release-branch.yml      # Reusable release-branch workflow (release PR, closes merged issues, Needs sync)
├── dependabot-alert-issues.yml # Reusable workflow: open Dependabot alerts become issues
└── sync-wiki.yml           # Reusable Wiki sync workflow (docs → GitHub Wiki)
```

---

## Composite Actions

### `dotnet/setup`

Sets up the .NET SDK, NuGet package cache, and an optional private NuGet feed.
Supports GitHub Packages, Azure Artifacts, and JFrog Artifactory.

> Used internally by `dotnet/build`. Use directly when you need SDK setup without a full build.

**Usage:**

```yaml
- uses: GravionLabs/ci/dotnet/setup@v1
  with:
    dotnet-version: '10.x'
    feed-url: https://pkgs.dev.azure.com/myorg/_packaging/myfeed/nuget/v3/index.json
    feed-username: myuser
    feed-token: ${{ secrets.AZURE_DEVOPS_PAT }}
```

**Inputs**

<!-- action-docs:inputs source="dotnet/setup/action.yml" -->
| Name             | Description                                                                                 | Required | Default      |
|------------------|---------------------------------------------------------------------------------------------|----------|--------------|
| `dotnet-version` | Version of .NET SDK to use (e.g. 8.x, 9.x, 10.x)                                            | No       | 10.x         |
| `feed-url`       | URL of the private NuGet feed (GitHub Packages, Azure Artifacts, JFrog Artifactory)         | No       |              |
| `feed-name`      | Name to register the private feed as                                                        | No       | private-feed |
| `feed-username`  | Username for the private feed (e.g. GitHub username, Azure DevOps username, JFrog username) | No       |              |
| `feed-token`     | Access token or PAT for the private feed (e.g. GitHub PAT, Azure DevOps PAT, JFrog API key) | No       |              |
<!-- /action-docs:inputs -->

---

### `dotnet/build`

Checks out the repository, sets up .NET, restores, builds, and optionally publishes a .NET project or solution.

**Usage:**

```yaml
- uses: GravionLabs/ci/dotnet/build@v1
  with:
    dotnet-project: 'MyApp.sln'
    configuration: Release
    publish: 'true'                        # only for deployable apps
    feed-url: ${{ vars.NUGET_FEED_URL }}
    feed-token: ${{ secrets.NUGET_TOKEN }}
```

**Inputs**

<!-- action-docs:inputs source="dotnet/build/action.yml" -->
| Name             | Description                                                                         | Required | Default         |
|------------------|-------------------------------------------------------------------------------------|----------|-----------------|
| `dotnet-version` | Version of .NET SDK to use (e.g. 8.x, 9.x, 10.x)                                    | No       | 10.x            |
| `configuration`  | Build configuration (e.g. Debug or Release)                                         | No       | Release         |
| `dotnet-project` | Path to a .NET project (.csproj) or solution (.sln/.slnx) file to build             | No       | **/*.{sln,slnx} |
| `publish`        | Whether to publish the app after building (only for deployable apps, not libraries) | No       | false           |
| `nuget-config`   | Path to a NuGet configuration file (optional, e.g. nuget.config)                    | No       | nuget.config    |
| `verbosity`      | Verbosity level (quiet, minimal, normal, detailed, diagnostic)                      | No       | minimal         |
| `feed-url`       | URL of the private NuGet feed (GitHub Packages, Azure Artifacts, JFrog Artifactory) | No       |                 |
| `feed-name`      | Name to register the private feed as                                                | No       | private-feed    |
| `feed-username`  | Username for the private feed                                                       | No       |                 |
| `feed-token`     | Access token or PAT for the private feed                                            | No       |                 |
<!-- /action-docs:inputs -->

---

### `dotnet/test`

Runs unit tests with Coverlet code coverage via the XPlat collector (`--collect:"XPlat Code Coverage"`). Uploads test results and coverage reports as artifacts.

> **Prerequisite:** `dotnet/build` must have run in the same job (`--no-build` is set).

**Usage:**

```yaml
- uses: GravionLabs/ci/dotnet/test@v1
  with:
    test-project: 'test/**/*.Test.csproj'
    coverage-format: cobertura
```

**Inputs**

<!-- action-docs:inputs source="dotnet/test/action.yml" -->
| Name              | Description                                                                         | Required | Default               |
|-------------------|-------------------------------------------------------------------------------------|----------|-----------------------|
| `test-project`    | Path or glob for the .NET test projects to run (e.g. test/**/*.Test.csproj)         | No       | test/**/*.Test.csproj |
| `configuration`   | Build configuration (e.g. Debug or Release)                                         | No       | Release               |
| `coverage-format` | Coverage report format (cobertura, opencover, lcov, json)                           | No       | cobertura             |
| `upload-results`  | Whether to upload test results and coverage report as artifacts                     | No       | true                  |
| `publish-results` | Whether to publish test results as a GitHub Check Run and coverage as a job summary | No       | true                  |
| `verbosity`       | Verbosity level (quiet, minimal, normal, detailed, diagnostic)                      | No       | minimal               |
<!-- /action-docs:inputs -->

> The test project must have `coverlet.collector` as a NuGet dependency.

---

### `dotnet/nuget/pack`

Packs a .NET project as a NuGet package and uploads the `.nupkg` files as the `nupkgs` artifact.

> **Prerequisite:** `dotnet/build` must have run in the same job (`--no-build` is set).

**Usage:**

```yaml
- uses: GravionLabs/ci/dotnet/nuget/pack@v1
  with:
    dotnet-project: 'MyLib.sln'
    version: ${{ steps.version.outputs.nuget-version }}
```

**Inputs**

<!-- action-docs:inputs source="dotnet/nuget/pack/action.yml" -->
| Name             | Description                                                            | Required | Default         |
|------------------|------------------------------------------------------------------------|----------|-----------------|
| `dotnet-project` | Path to a .NET project (.csproj) or solution (.sln/.slnx) file to pack | No       | **/*.{sln,slnx} |
| `configuration`  | Build configuration (e.g. Debug or Release)                            | No       | Release         |
| `version`        | Version to use for the NuGet package (e.g. 1.2.3)                      | **Yes**  | —               |
<!-- /action-docs:inputs -->

---

### `dotnet/nuget/publish`

Publishes `.nupkg` files to a NuGet feed. Supports GitHub Packages, Azure Artifacts, and JFrog Artifactory.

**Usage:**

```yaml
# Same job as pack:
- uses: GravionLabs/ci/dotnet/nuget/publish@v1
  with:
    feed-url: https://nuget.pkg.github.com/GravionLabs/index.json
    api-key: ${{ secrets.GITHUB_TOKEN }}

# Separate job (downloads artifact first):
- uses: GravionLabs/ci/dotnet/nuget/publish@v1
  with:
    feed-url: https://pkgs.dev.azure.com/myorg/_packaging/myfeed/nuget/v3/index.json
    api-key: ${{ secrets.AZURE_DEVOPS_PAT }}
    download-artifact: 'true'
```

**Inputs**

<!-- action-docs:inputs source="dotnet/nuget/publish/action.yml" -->
| Name                | Description                                                                                                                                                                                                                                                          | Required | Default          |
|---------------------|----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------|----------|------------------|
| `feed-url`          | URL of the target NuGet feed:   GitHub Packages:   https://nuget.pkg.github.com/{owner}/index.json   Azure Artifacts:   https://pkgs.dev.azure.com/{org}/_packaging/{feed}/nuget/v3/index.json   JFrog Artifactory: https://{domain}/artifactory/api/nuget/v3/{repo} | **Yes**  | —                |
| `api-key`           | API key or PAT for the target feed (GitHub PAT, Azure DevOps PAT, JFrog API key)                                                                                                                                                                                     | **Yes**  | —                |
| `nupkgs-path`       | Path to the .nupkg files to publish                                                                                                                                                                                                                                  | No       | ./nupkgs/*.nupkg |
| `download-artifact` | Whether to download the nupkgs artifact before publishing (set to true when running in a separate job)                                                                                                                                                               | No       | false            |
| `artifact-name`     | Name of the artifact to download (only used when download-artifact is true)                                                                                                                                                                                          | No       | nupkgs           |
| `skip-duplicate`    | Skip pushing packages that already exist in the feed instead of failing                                                                                                                                                                                              | No       | true             |
<!-- /action-docs:inputs -->

---

### `dotnet/nuget/verify-package`

Verifies that a set of expected file paths are present inside a packed `.nupkg`.
Must be called **in the same job as `dotnet/nuget/pack`** — the `./nupkgs/` directory
must already be populated.

> Used automatically by `nuget-package.yml` when `verify-package-files` is set.

**Usage:**

```yaml
- uses: GravionLabs/ci/dotnet/nuget/pack@v1
  with:
    dotnet-project: 'MyLib.sln'
    version: ${{ steps.version.outputs.nuget-version }}

- uses: GravionLabs/ci/dotnet/nuget/verify-package@v1
  with:
    files: |
      lib/net8.0/MyLib.dll
      lib/net10.0/MyLib.dll
      lib/net8.0/MyLib.xml
      README.md
```

**Inputs**

<!-- action-docs:inputs source="dotnet/nuget/verify-package/action.yml" -->
| Name    | Description                                                                                                                                 | Required | Default |
|---------|---------------------------------------------------------------------------------------------------------------------------------------------|----------|---------|
| `files` | Newline-separated list of file paths that must exist inside the .nupkg. Example:   lib/net8.0/MyLib.dll   lib/net10.0/MyLib.xml   README.md | **Yes**  | —       |
<!-- /action-docs:inputs -->

---

---

## Python Actions

### `python/setup`

Installs [uv](https://docs.astral.sh/uv/) and the specified Python version with automatic dependency caching keyed on `uv.lock`.

> Used internally by `python/build`. Use directly when you need the environment without a full build.

**Usage:**

```yaml
- uses: GravionLabs/ci/python/setup@v1
  with:
    python-version: '3.14'
```

**Inputs**

<!-- action-docs:inputs source="python/setup/action.yml" -->
| Name             | Description                                         | Required | Default |
|------------------|-----------------------------------------------------|----------|---------|
| `python-version` | Python version to use (e.g. 3.12, 3.13)             | No       | 3.14    |
| `uv-version`     | uv version to install (e.g. 0.6.0); omit for latest | No       |         |
<!-- /action-docs:inputs -->

---

### `python/build`

Checks out the repository, sets the package version in `pyproject.toml`, installs dependencies via `uv sync --locked`, builds the package, and uploads the `dist/` directory as the `dist` artifact.

**Usage:**

```yaml
- uses: GravionLabs/ci/python/build@v1
  with:
    version: ${{ steps.version.outputs.python-version }}
    working-directory: 'src/mypackage'
```

**Inputs**

<!-- action-docs:inputs source="python/build/action.yml" -->
| Name                | Description                                                            | Required | Default |
|---------------------|------------------------------------------------------------------------|----------|---------|
| `python-version`    | Python version to use (e.g. 3.12, 3.13)                                | No       | 3.14    |
| `uv-version`        | uv version to install (e.g. 0.6.0); omit for latest                    | No       |         |
| `version`           | Version to set on the package (e.g. 1.2.3 or 1.2.3a4 for pre-releases) | **Yes**  | —       |
| `working-directory` | Directory containing pyproject.toml                                    | No       | .       |
| `upload-artifact`   | Whether to upload the built dist/ directory as an artifact             | No       | true    |
| `artifact-name`     | Name of the artifact to upload                                         | No       | dist    |
<!-- /action-docs:inputs -->

> `uv sync --locked` fails the build if `uv.lock` is out of date, ensuring reproducible CI builds.

---

### `python/test`

Runs pytest with optional code coverage and uploads test results and coverage reports as artifacts.

> **Prerequisite:** `python/build` must have run in the same job (environment is already set up).

**Usage:**

```yaml
- uses: GravionLabs/ci/python/test@v1
  with:
    pytest-args: 'tests/ -k "not slow"'
    coverage-report: xml
```

**Inputs**

<!-- action-docs:inputs source="python/test/action.yml" -->
| Name                | Description                                                                              | Required | Default |
|---------------------|------------------------------------------------------------------------------------------|----------|---------|
| `working-directory` | Directory containing pyproject.toml                                                      | No       | .       |
| `pytest-args`       | Additional arguments to pass to pytest (e.g. tests/ -k "not slow")                       | No       |         |
| `coverage-report`   | Coverage report format (xml, html, term, term-missing); set to empty to disable coverage | No       | xml     |
| `upload-results`    | Whether to upload test results and coverage report as artifacts                          | No       | true    |
<!-- /action-docs:inputs -->

> The test project must have `pytest-cov` as a dev dependency for coverage to work.

---

### `python/pypi/publish`

Publishes Python packages from the `dist/` directory to PyPI or a private feed.
Supports [PyPI Trusted Publishing](https://docs.pypi.org/trusted-publishers/) (no token needed) as well as GitHub Packages, Azure Artifacts, and JFrog Artifactory.

**Usage:**

```yaml
# PyPI via Trusted Publishing (requires id-token: write permission):
- uses: GravionLabs/ci/python/pypi/publish@v1
  with:
    download-artifact: 'true'

# Private feed:
- uses: GravionLabs/ci/python/pypi/publish@v1
  with:
    feed-url: https://pkgs.dev.azure.com/myorg/_packaging/myfeed/pypi/upload/
    api-key: ${{ secrets.AZURE_DEVOPS_PAT }}
    download-artifact: 'true'
```

**Inputs**

<!-- action-docs:inputs source="python/pypi/publish/action.yml" -->
| Name                | Description                                                                                                                                                                                                                                                                                               | Required | Default |
|---------------------|-----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------|----------|---------|
| `feed-url`          | URL of the target package index. Leave empty to publish to PyPI via Trusted Publishing.   GitHub Packages:   https://nuget.pkg.github.com/{owner}/   Azure Artifacts:   https://pkgs.dev.azure.com/{org}/_packaging/{feed}/pypi/upload/   JFrog Artifactory: https://{domain}/artifactory/api/pypi/{repo} | No       |         |
| `api-key`           | API token or PAT for the target feed (not required when using PyPI Trusted Publishing)                                                                                                                                                                                                                    | No       |         |
| `download-artifact` | Whether to download the dist artifact before publishing (set to true when running in a separate job)                                                                                                                                                                                                      | No       | false   |
| `artifact-name`     | Name of the artifact to download (only used when download-artifact is true)                                                                                                                                                                                                                               | No       | dist    |
| `skip-existing`     | Skip publishing packages that already exist in the feed instead of failing (checks feed-url via --check-url; no-op for PyPI Trusted Publishing)                                                                                                                                                           | No       | true    |
<!-- /action-docs:inputs -->

---

### `versioning/determine-version`

Determines semantic versions from the git history using [GitVersion](https://gitversion.net/). Outputs version strings for all major ecosystems and prints a summary to the log.

> **Prerequisite:** The calling job must check out with `fetch-depth: 0`.

**Usage:**

```yaml
jobs:
  version:
    runs-on: ubuntu-latest
    outputs:
      semver: ${{ steps.version.outputs.semver }}
      nuget-version: ${{ steps.version.outputs.nuget-version }}
    steps:
      - uses: actions/checkout@v4
        with:
          fetch-depth: 0

      - name: Determine version
        id: version
        uses: GravionLabs/ci/versioning/determine-version@v1
```

**Inputs**

<!-- action-docs:inputs source="versioning/determine-version/action.yml" -->
| Name                      | Description                                                                                                                                                                                                                                                                      | Required | Default |
|---------------------------|----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------|----------|---------|
| `gitversion-version-spec` | GitVersion tool version to install (semver range)                                                                                                                                                                                                                                | No       | 6.x     |
| `gitversion-config-file`  | Path to the GitVersion.yml configuration file (optional, uses GitVersion defaults if not set)                                                                                                                                                                                    | No       |         |
| `conventional-commits`    | Bump the version from Conventional Commits (fix/perf/revert = patch, feat = minor, type! or BREAKING CHANGE = major; +semver: stays as escape hatch). 'false' keeps the plain GitVersion defaults.                                                                               | No       | true    |
| `channel`                 | Release channel: 'auto' derives it from the branch (main = stable, release/* = rc, every other branch = beta; tags = stable); 'stable', 'rc' or 'beta' override it. rc and beta give <next stable>-rc<nnn> / -beta<nnn> (n = commits since the last version source, at least 1). | No       | auto    |
<!-- /action-docs:inputs -->

**Versioning model (Conventional Commits).** With `conventional-commits: true` (default) the bump comes from the commit messages that reach the branch: `fix:`, `perf:`, `revert:` (and any other type, e.g. `docs:`) give a patch, `feat:` a minor, `<type>!:` or a `BREAKING CHANGE:` footer a major. `+semver: major|minor|patch` stays as an escape hatch (for example the jump to 1.0.0). `conventional-commits: false` keeps the plain GitVersion defaults. The caller's `GitVersion.yml` needs only `mode`, `next-version` and an optional `label`.

- The PR title is the squash commit and carries the bump: feature PRs into `release/**` are squash merged by convention (the ruleset also allows merge, so it does not enforce this), so the title is the one checked place and discarded intermediate commits do not count (a `feat!:` line in the squash body is no major). A feature PR merged with a merge commit brings its intermediate commits to GitVersion and git-cliff; `pr-checks/title` checks the title against the commits.
- `release/next` into the default branch stays a merge commit (no squash), otherwise the `feat:`/`fix:` commits are invisible to GitVersion and git-cliff. Merge methods per ruleset: `release/**`: merge and squash (squash is the convention for feature PRs, merge for the merge-back of `main` after a hotfix, which keeps the merge ancestry); default branch: merge only; hotfixes into `main` with a merge commit.
- Limit in 0.x: a breaking change jumps to 1.0.0 (GitVersion has no "bump minor pre major"). Avoid `!` in 0.x repositories or use `+semver: minor` deliberately.
- The reusable `*-package.yml` workflows and `tauri-app.yml` pass the input `conventional-commits` through. Test: `bash tests/conventional-commits.test.sh`.

**Release channel.** The branch decides the channel, callers need no `prerelease` input: `main` (and tag builds) is `stable` and keeps the GitVersion version; `release/*` is `rc` (`<next stable>-rc<nnn>`, e.g. `1.2.0-rc010`); every other branch is `beta` (`<next stable>-beta<nnn>`). `n` is the number of commits since the last version source (at least 1), zero-padded to 3 digits and without a dot: GitHub sorts releases by comparing the pre-release part as text, so `rc.9` would list above `rc.10`, and SemVer forbids a leading zero in a numeric identifier (`rc.010`). The alphanumeric `rc010` sorts correctly as text and as SemVer up to 999. The input `channel` (`stable`, `rc`, `beta`; default `auto`) overrides the rule. The outputs `channel` and `is-prerelease` come next to the existing ones; `semver`, `nuget-version`, `npm-version`, `python-version` (`1.2.0rc3`, `1.2.0b3`) and `docker-version` follow the channel. Existing callers on `@v1` see no change on `main`. Test: `bash tests/release-channel.test.sh`.

- **Beta builds create no tag and no release.** A caller gates tag, release and publish steps on `needs.determine-version.outputs.channel != 'beta'`; `rc` creates a pre-release tag `v<version>` (`is-prerelease` marks the release as pre-release). To keep the beta installers, upload them as workflow artifacts instead of attaching them to a release (for example `actions/upload-artifact` on the bundle directory `src-tauri/target/<target>/release/bundle/`, `retention-days: 7`).
- **Tauri installers and MSI.** WiX needs a numeric version, so `tauri/installers` skips the MSI on Windows when `version` has a suffix (`1.2.0-rc003`, `1.2.0-beta001`) and builds the NSIS installer only; a `--bundles` in `args` takes precedence.

**Outputs**

<!-- action-docs:outputs source="versioning/determine-version/action.yml" -->
| Name                    | Description                                                                            |
|-------------------------|----------------------------------------------------------------------------------------|
| `channel`               | Release channel: stable, rc or beta                                                    |
| `is-prerelease`         | 'true' on rc and beta, 'false' on stable                                               |
| `semver`                | Full SemVer (e.g. 1.2.3-alpha.4) — use for npm, Angular, NuGet, Docker                 |
| `major-minor-patch`     | Stable version without pre-release (e.g. 1.2.3)                                        |
| `major`                 | Major version number (e.g. 1)                                                          |
| `minor`                 | Minor version number (e.g. 2)                                                          |
| `patch`                 | Patch version number (e.g. 3)                                                          |
| `pre-release-tag`       | Full pre-release tag (e.g. alpha.4); empty on stable releases                          |
| `pre-release-label`     | Pre-release label (e.g. alpha, beta, rc); empty on stable releases                     |
| `pre-release-number`    | Pre-release number (e.g. 4)                                                            |
| `informational-version` | Long version with branch and SHA — use for .NET AssemblyInformationalVersion           |
| `assembly-sem-ver`      | Assembly-compatible version (e.g. 1.2.0.0) — use for .NET AssemblyVersion              |
| `assembly-sem-file-ver` | Assembly file version (e.g. 1.2.3.0) — use for .NET AssemblyFileVersion                |
| `nuget-version`         | NuGet-compatible version (e.g. 1.2.3-alpha.4)                                          |
| `npm-version`           | npm-compatible SemVer (e.g. 1.2.3-alpha.4)                                             |
| `python-version`        | PEP 440-compatible version (e.g. 1.2.3a4) — use for Python / uv packages               |
| `docker-version`        | SemVer with short commit hash (e.g. 1.2.3-alpha.4-abc1234) — use for Docker image tags |
<!-- /action-docs:outputs -->

---

### `versioning/create-version-tag`

Creates and pushes a git tag. Idempotent — skips silently if the tag already exists.

A push that the remote rejects with `missing necessary objects` (it does not see the commit pushed just before yet) is tried again after 5, 15 and 45 seconds, four tries in total; the log names every try and why. When all of them fail, the step fails and says how often it tried. Any other rejection (a ruleset, a missing permission, the tag exists on the remote) fails at once with the message of git.

> **Prerequisite:** The calling workflow must grant `permissions: contents: write`.

**Usage:**

```yaml
permissions:
  contents: write

steps:
  - uses: actions/checkout@v4
    with:
      fetch-depth: 0

  - name: Determine version
    id: version
    uses: GravionLabs/ci/versioning/determine-version@v1

  - name: Tag release
    uses: GravionLabs/ci/versioning/create-version-tag@v1
    with:
      version: ${{ steps.version.outputs.semver }}
```

**Inputs**

<!-- action-docs:inputs source="versioning/create-version-tag/action.yml" -->
| Name         | Description                                                                      | Required | Default |
|--------------|----------------------------------------------------------------------------------|----------|---------|
| `version`    | Version to tag (e.g. the semver output of determine-version, e.g. 1.2.3-alpha.4) | **Yes**  | —       |
| `tag-prefix` | Prefix to prepend to the version when creating the tag (e.g. "v" → v1.2.3)       | No       | v       |
<!-- /action-docs:inputs -->

### `versioning/gh-release`

Creates the version tag and the GitHub Release (notes from git-cliff, a CHANGELOG.md section or GitHub), or completes the draft of the version, runs `close-release-issues` (`close-issues`) as a safety net for the issues delivered by a merged release PR that are still open (`close-merged-issues` closes them at merge), and optionally recreates the rolling release branch.

**Atomic write:** the changelog commit (`update-changelog`, `version-command`) and the tag go to the remote in one `git push --atomic`: the remote gets both, or neither and the action fails. A release that is a draft stays one. The draft is published only after its tag is on the remote.

**Re-runs:** run the action again after any failure. With the tag on the remote nothing is committed (also when the branch has moved on): the tagged commit is released, and a draft or missing release is completed. When the tip of the branch is already the `docs: update <changelog-file> for <tag> [skip ci]` commit of this release without a tag (left by an earlier version of the action), no further commit is made and the tag goes on that commit. A published release is never changed. Your `cliff.toml` should skip these commits, before the `^doc` parser: `{ message = "^docs: update CHANGELOG\\.md for ", skip = true }` (adjust it for another `changelog-file`).

**Build first, release last (draft, builds, checks, `gh-release`):** so that nothing is public before everything is built and checked,

1. `tauri/draft-release` creates the draft of the version, without a git tag.
2. The builds upload into it (`tauri/installers` with `release-id` and `tag-name`).
3. The checks of the caller run.
4. `gh-release` runs as the last step, with `expected-commit: ${{ github.sha }}`: it writes the changelog commit and the tag, then completes the draft and publishes it.

A draft is visible only to people with write access to the repository. `latest.json` in a draft already has the URLs of the tag; they work once the release is published. A draft without notes gets the title, notes and pre-release mark of a release the action creates itself; a draft with notes keeps its title and notes. Its files are kept.

```yaml
  - uses: GravionLabs/ci/versioning/gh-release@v1
    with:
      version: ${{ needs.determine-version.outputs.semver }}
      cliff-config: cliff.toml
      update-changelog: 'true'
      expected-commit: ${{ github.sha }}
```

**`expected-commit`** (default empty = the tip of the branch is released): the commit that was built. When the action has something to commit, the tip of the branch must be this commit, or the release commit of the same tag directly on top of it; else the action fails before its first write and names both commits. With nothing to commit it tags this commit and takes the notes from its history, also when the branch has moved on. A tag that already exists must be on this commit or on its release commit. Test: `bash tests/version-command.test.sh`.

**`recreate-branch`** (default empty = off): set it to `release/next` and, after the release, the branch is pushed from the released commit when it does not exist on origin. An existing branch is never moved or force-pushed. **Callers whose repository has `delete_branch_on_merge` should set it**: merging the release PR then deletes `release/next`, and without this input the next cycle starts only after a manual `github-release cut`. The recreated branch has no commits ahead of the default branch, so `versioning/release-pr` opens no (empty) release PR for it; GitVersion gives it the next minor from the caller's branch config. The step needs only `contents: write`. A push made with the default `GITHUB_TOKEN` triggers no workflows: pass a PAT as `token` (it is also what the changelog commit needs on a protected default branch) when the new branch must trigger them, e.g. `release-branch.yml`. The `*-package.yml` workflows pass the input through (`recreate-branch`).

```yaml
  - uses: GravionLabs/ci/versioning/gh-release@v1
    with:
      version: ${{ needs.determine-version.outputs.semver }}
      recreate-branch: release/next
```

**`version-command`** (default empty = off, behaviour unchanged): a shell command run right after the checkout with `VERSION` set (version without tag prefix, prerelease included, e.g. `1.0.0-rc.1`), before the changelog commit. Use it to write the version into project files, e.g. `sed -i "s/^version = .*/version = \"$VERSION\"/" Cargo.toml`. Every file it changes is committed together with `CHANGELOG.md` in the one `[skip ci]` commit that is then tagged (`git add -A`, so the command should leave no stray files). The command comes from the caller and runs through `bash -c`, never through `${{ }}` in a script. Writing versions for specific file formats is up to the command. Test: `bash tests/version-command.test.sh`.

**`publish`** (default `"true"`, behaviour unchanged): `"false"` leaves the release a draft for a caller that attaches more assets in later jobs and publishes the release itself (`gh release edit <tag> --draft=false`). A new release is created as a draft (with the SBOM when there is one); an existing draft is completed (notes, SBOM) but not published; an already published release is left alone. `close-issues` and `close-milestones` are skipped with a notice, so nothing closes before the release is public: run `versioning/close-release-issues` and `versioning/close-milestones` after publishing. Test: `bash tests/gh-release-rate-limit.test.sh`.

```yaml
  - uses: GravionLabs/ci/versioning/gh-release@v1
    with:
      version: ${{ needs.determine-version.outputs.semver }}
      publish: 'false'
```

**Inputs**

<!-- action-docs:inputs source="versioning/gh-release/action.yml" -->
| Name                     | Description                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                              | Required | Default             |
|--------------------------|--------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------|----------|---------------------|
| `version`                | Version to release (e.g. 1.2.3 or 1.2.3-alpha.4)                                                                                                                                                                                                                                                                                                                                                                                                                                                                         | **Yes**  | —                   |
| `tag-prefix`             | Prefix for the git tag (e.g. "v" → v1.2.3)                                                                                                                                                                                                                                                                                                                                                                                                                                                                               | No       | v                   |
| `changelog-file`         | Path to a CHANGELOG.md file to extract release notes from                                                                                                                                                                                                                                                                                                                                                                                                                                                                | No       | CHANGELOG.md        |
| `generate-release-notes` | Fall back to GitHub auto-generated release notes if no changelog section is found                                                                                                                                                                                                                                                                                                                                                                                                                                        | No       | true                |
| `cliff-config`           | Path to a cliff.toml configuration file for git-cliff. When set, git-cliff generates release notes from Conventional Commits instead of extracting from CHANGELOG.md. Requires git history (fetch-depth: 0).                                                                                                                                                                                                                                                                                                             | No       |                     |
| `update-changelog`       | When cliff-config is set, regenerate CHANGELOG.md from the full git history and commit it (with [skip ci]); the commit and the release tag are pushed together.                                                                                                                                                                                                                                                                                                                                                          | No       | false               |
| `version-command`        | Shell command run after the checkout with VERSION set (the version without tag prefix, e.g. 1.0.0-rc.1), before the changelog commit, to write the version into project files. Every file it changes is committed together with the changelog in the one [skip ci] commit that gets tagged. Empty = off.                                                                                                                                                                                                                 | No       |                     |
| `expected-commit`        | The commit that was built (usually github.sha). When the action has something to commit (version-command or update-changelog), the tip of the branch must be this commit, or the release commit of the same tag directly on top of it; else the action fails before its first write. With nothing to commit, this commit is tagged and the notes come from its history, also when the branch has moved on. A tag that exists must be on this commit or on its release commit. Empty = the tip of the branch is released. | No       |                     |
| `close-issues`           | After the release, close the issues delivered by a merged release/<x.y> PR still open (versioning/close-release-issues, a safety net: close-merged-issues closes them at merge). Needs issues: write and pull-requests: read; without them the step only prints a warning. A no-op for commits that are not a merged release PR.                                                                                                                                                                                         | No       | true                |
| `close-milestones`       | After the release, close the milestones that shipped with it and add the version to their title (versioning/close-milestones). Needs issues: write; without it the step only prints a warning. A pre-release version closes nothing.                                                                                                                                                                                                                                                                                     | No       | true                |
| `recreate-branch`        | Branch to recreate after the release, normally release/next. When set and the branch does not exist on origin, it is pushed from the released commit; an existing branch is never moved or force-pushed. Empty = off. Needs contents: write; a push made with the default GITHUB_TOKEN triggers no workflows, pass a PAT as token when the new branch must (e.g. release-branch.yml).                                                                                                                                    | No       |                     |
| `sbom`                   | Generate an SBOM (sbom/generate, SPDX JSON) of the release commit, attach it to the release as sbom.spdx.json and attest it when the job grants id-token: write and attestations: write. The release is created as a draft with the SBOM and published afterwards (an immutable release accepts no upload once published).                                                                                                                                                                                               | No       | true                |
| `publish`                | "false" leaves the release a draft (also a draft that existed before) for a caller that attaches more assets in later jobs and publishes it itself. close-issues and close-milestones are then skipped, so nothing closes before the release is public: the caller runs them after publishing.                                                                                                                                                                                                                           | No       | true                |
| `sbom-path`              | Directory the SBOM catalogs (lockfiles at their resolved versions)                                                                                                                                                                                                                                                                                                                                                                                                                                                       | No       | .                   |
| `sbom-file`              | An SBOM file already written (e.g. of a container image) to attach instead of generating one; it is attested like a generated one                                                                                                                                                                                                                                                                                                                                                                                        | No       |                     |
| `token`                  | GitHub token used for checkout and git push operations. Override with a PAT when the default GITHUB_TOKEN cannot push to protected branches.                                                                                                                                                                                                                                                                                                                                                                             | No       | ${{ github.token }} |
<!-- /action-docs:inputs -->

Test: `bash tests/recreate-branch.test.sh` (local bare origin).

### `versioning/move-major-tag`

Moves the major tag (`v1`) to the commit of a release tag (`v1.4.0`) and force-pushes it, so callers on `@v1` get
every 1.x release. A pre-release (`1.5.0-beta.1`) is skipped; a new major creates `v2` and leaves `v1` where it is.
Idempotent. Run it after `create-version-tag`; the `release` job of this repository's `ci.yml` does.

> **Prerequisite:** The calling workflow must grant `permissions: contents: write`, and no tag ruleset may block
> force-pushing `v*` tags for the token used. With a ruleset on the major tag (this repository: `major tags`, only
> the GitHub App `GravionLabs CI` may create, move or delete `v*`; see `docs/project-standard.md`) pass the installation
> token of the app as `token`.

**Usage:**

```yaml
  - name: Tag release
    uses: GravionLabs/ci/versioning/create-version-tag@v1
    with:
      version: ${{ steps.version.outputs.semver }}

  - name: Move major tag
    uses: GravionLabs/ci/versioning/move-major-tag@v1
    with:
      version: ${{ steps.version.outputs.semver }}
      token: ${{ steps.app-token.outputs.token }}   # optional; default: the workflow token
```

**Inputs**

<!-- action-docs:inputs source="versioning/move-major-tag/action.yml" -->
| Name         | Description                                                                                                                                                                                   | Required | Default             |
|--------------|-----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------|----------|---------------------|
| `version`    | Released version (e.g. the semver output of determine-version, e.g. 1.4.0); a pre-release (1.4.0-beta.1) is skipped                                                                           | **Yes**  | —                   |
| `tag-prefix` | Prefix of the release tag and the major tag (e.g. "v" → v1.4.0 and v1)                                                                                                                        | No       | v                   |
| `token`      | Token used to push the major tag. The default is the workflow token. A repository with a ruleset on the major tag (only the GitHub App may move it) passes the installation token of the app. | No       | ${{ github.token }} |
<!-- /action-docs:inputs -->

Test: `bash tests/move-major-tag.test.sh`.

### `versioning/release-pr`

Keeps the pull request `release: <x.y>` (`release: next` for `release/next`) from a `release/<x.y>` or `release/next` branch to the default branch open and current; run it on every push to `release/**` (`release-branch.yml` does). It creates the PR when none is open and otherwise refreshes title and body: the PRs merged into the branch since it left the base (a reused branch name does not pull in the PRs of its earlier life) and one `Closes #n` line per issue they reference. Other branches, and branches not ahead of the base, are left alone. While the branch changes no file against the base (for example only the merge that carried a release tag back), no PR is opened, and an open one is not closed, not edited and gets no auto-merge; the log says so. It never closes, merges only as auto-merge asks, and an unchanged PR stays untouched.

> **Prerequisite:** `permissions: contents: read`, `pull-requests: write`. Pass a PAT or the CI app token as `token`: a PR created with the `GITHUB_TOKEN` triggers no `pull_request` workflows, so its required checks never run.

```yaml
steps:
  - uses: GravionLabs/ci/versioning/release-pr@v1
    with:
      token: ${{ steps.app-token.outputs.token }}
```

**Inputs**

<!-- action-docs:inputs source="versioning/release-pr/action.yml" -->
| Name             | Description                                                                                     | Required | Default             |
|------------------|-------------------------------------------------------------------------------------------------|----------|---------------------|
| `release-branch` | Release branch (release/<x.y> or release/next); defaults to the ref that triggered the workflow | No       |                     |
| `base`           | Base branch of the release PR; defaults to the repository default branch                        | No       |                     |
| `token`          | GitHub token used for the gh CLI (a PAT, see the description)                                   | No       | ${{ github.token }} |
| `dry-run`        | Print the title, body and the action that would be taken without changing anything              | No       | false               |
| `auto-merge`     | Enable auto-merge (merge commit) on the release PR; a failure is a warning                      | No       | false               |
<!-- /action-docs:inputs -->

Test: `GITHUB_REPOSITORY=<owner/repo> RELEASE_BRANCH=release/<x.y> DRY_RUN=true bash versioning/release-pr/release-pr.sh` (`GH_TOKEN` set); unit tests: `bash tests/versioning.test.sh`.

### `versioning/close-release-issues`

Run it in the release job of the push to the default branch, after `gh-release` (which calls it by default, input `close-issues`, `continue-on-error`). When the pushed commit is the merge of a `release/*` PR, it closes as completed, with a "Shipped in v…" comment, every open issue referenced by `Closes|Fixes|Resolves #n` in the PRs merged into that release branch and in the release PR, the open sub-issues of those issues, and parents labeled `pbi` or `feature` whose sub-issues are all closed (repeating upwards; `epic` never, parents in other repositories are skipped). Any other commit is a no-op; a second run changes nothing. It removes the label `merged` from every issue it closes and from referenced issues that are already closed (errors ignored).

> **Prerequisite:** `permissions: contents: read`, `issues: write`, `pull-requests: read`; without them the call from `gh-release` only warns.

```yaml
steps:
  - uses: GravionLabs/ci/versioning/close-release-issues@v1
    with:
      version: ${{ needs.determine-version.outputs.semver }}
```

**Inputs**

<!-- action-docs:inputs source="versioning/close-release-issues/action.yml" -->
| Name      | Description                                                               | Required | Default             |
|-----------|---------------------------------------------------------------------------|----------|---------------------|
| `version` | Released version without prefix (e.g. 1.2.0); used in the closing comment | No       |                     |
| `label`   | Label set by mark-merged-issues; removed from the closed issues           | No       | merged              |
| `token`   | GitHub token used for the gh CLI                                          | No       | ${{ github.token }} |
| `dry-run` | Print what would be closed without closing anything                       | No       | false               |
<!-- /action-docs:inputs -->

Test against a finished release: `GITHUB_REPOSITORY=<owner/repo> GITHUB_SHA=<release merge commit> DRY_RUN=true ASSUME_OPEN=true bash versioning/close-release-issues/close.sh` (`GH_TOKEN` set).

### `versioning/mark-merged-issues`

> **Deprecated:** replaced by [`versioning/close-merged-issues`](#versioningclose-merged-issues), which closes the issues at merge instead of labelling them. It prints a `::warning::` when used and will be removed in the next major.

On every push to a `release/*` branch (incl. `release/next`), labels the open issues delivered to it with `merged` and comments once. `close-release-issues` removes the label when the release lands.

With `project-status` set (e.g. `In release`), the project items of the labelled issues also get that Status. The status is applied to the whole labelled set of the run, including issues labelled earlier, so a manually chosen Status may be overwritten; items already `Done` or already at that Status are skipped. A project without a Status option of that name gets one warning. Project failures only warn and never fail the job.

- **Delivered issues:** `Closes|Fixes|Resolves #n` in the PRs merged into the branch since it left the base, plus `Closes…` and `Refs #n` footer lines in the commit messages of `base...branch`; pull requests and closed issues are skipped. Parents labeled `pbi` or `feature` (same repository) whose open sub-issues all carry the label get it too, repeating upwards; an `epic` never.
- The label is created with `gh label create --force`; the comment reads `Merged into <branch>; closes when the release lands on <base>.` Already labelled issues are left alone. Missing permissions or API failures only warn (exit 0).
- `dry-run` prints `would label #n` and `would set #n to <status> in <project>`. The output `labelled` holds the issues newly labelled in the run.
- Test: `GITHUB_REPOSITORY=<owner/repo> RELEASE_BRANCH=release/next DRY_RUN=true [PROJECT_STATUS='In release' PROJECT_TOKEN=<pat>] bash versioning/mark-merged-issues/mark.sh` (`GH_TOKEN` set); unit tests: `bash tests/versioning.test.sh`.

> **Prerequisite:** `permissions: contents: read`, `issues: write`, `pull-requests: read`. The project API needs `project-token`: a classic PAT with scope `project` (fine-grained tokens cannot access user-owned projects). Without project access the step warns once and does not fail.

**Usage:**

```yaml
on:
  push:
    branches: ['release/**']
permissions:
  contents: read
  issues: write
  pull-requests: read

steps:
  - uses: GravionLabs/ci/versioning/mark-merged-issues@v1
    with:
      project-status: In release
      project-token: ${{ secrets.GH_PAT }}
```

**Inputs**

<!-- action-docs:inputs source="versioning/mark-merged-issues/action.yml" -->
| Name             | Description                                                                                | Required | Default             |
|------------------|--------------------------------------------------------------------------------------------|----------|---------------------|
| `release-branch` | Release branch (release/*); defaults to the ref that triggered the workflow                | No       |                     |
| `base`           | Base branch the release lands on; defaults to the repository default branch                | No       |                     |
| `label`          | Label for issues merged into the release branch                                            | No       | merged              |
| `token`          | GitHub token used for the gh CLI                                                           | No       | ${{ github.token }} |
| `dry-run`        | Print the issues that would be labelled without changing anything                          | No       | false               |
| `project-status` | Status to set on the project items of the labelled issues (e.g. "In release"); empty = off | No       |                     |
| `project-token`  | Token for the project API (classic PAT with scope project); defaults to token              | No       |                     |
<!-- /action-docs:inputs -->

**Outputs**

<!-- action-docs:outputs source="versioning/mark-merged-issues/action.yml" -->
| Name       | Description                                                                                           |
|------------|-------------------------------------------------------------------------------------------------------|
| `labelled` | Space-separated numbers of the issues newly labelled in this run (empty when none, also on a dry run) |
<!-- /action-docs:outputs -->

### `versioning/close-merged-issues`

On every push to a `release/*` branch (incl. `release/next`), closes the open issues delivered to it as completed, sets the release milestone and comments once on each (an issue already closed as completed gets milestone and comment too): ``Merged into `<branch>` in #<pr>, ships with <milestone title>.`` (without a milestone: `ships with the next release`; a commit without PR number is named by its short SHA).

- **Closing references:** `Closes`, `Fixes` and `Resolves #n` in the bodies of the PRs merged into the branch since it left the base, and in the footer lines of the commit messages of `base...branch` (not the subject line). `Refs #n` never closes: partial deliveries use it with `## Not delivered`. Pull requests and issues closed as not planned (or as duplicate) are skipped.
- **Already closed as completed** (for example by the delivery scripts right after the merge): a PBI or Bug without a milestone gets the release milestone, by the rule below; the comment is posted when the issue has none starting with ``Merged into `<branch>` ``; `merged` is removed; parents are checked and closed. An issue that already has a milestone (open or closed) and that comment is left alone. When its comments cannot be read, it is skipped with a warning. A dry run prints `would set …`, `would comment on #<n>: …` and `would remove merged from #<n>`. Such issues appear in `milestoned` (when set), never in `closed`.
- **Parents** labeled `pbi` or `feature` (same repository) whose sub-issues are all closed are closed too, repeating upwards; an `epic` never. An open sub-issue in another repository blocks.
- **Release milestone:** the open milestone with the lowest `M<nnn>` number (`M007` < `M007.1` < `M008`); when no `M<nnn>` milestone is open, the lowest open legacy `x.y.z` version. Each closed issue labeled `pbi` or `bug` gets it before the comment, so the comment names it. An issue with an open milestone keeps it (a closed one is replaced); epics, features, objectives and `release-test` issues are never changed. None open: warning `no open milestone, #<n> left without`, the issue is still closed. A dry run prints `would set <milestone> on #<n>`.
- The label `merged` (set by `mark-merged-issues`) is removed from every issue it closes, so issues labelled before are closed on the first run through the same references.
- Idempotent: the comment is written only after the close succeeded and never when the issue already has one, so a rerun closes and comments nothing. Missing permissions only warn (exit 0).

> **Prerequisite:** `permissions: contents: read`, `issues: write`, `pull-requests: read`.

**Usage:**

```yaml
on:
  push:
    branches: ['release/**']
permissions:
  contents: read
  issues: write
  pull-requests: read

steps:
  - uses: GravionLabs/ci/versioning/close-merged-issues@v1
```

**Inputs**

<!-- action-docs:inputs source="versioning/close-merged-issues/action.yml" -->
| Name             | Description                                                                 | Required | Default             |
|------------------|-----------------------------------------------------------------------------|----------|---------------------|
| `release-branch` | Release branch (release/*); defaults to the ref that triggered the workflow | No       |                     |
| `base`           | Base branch the release lands on; defaults to the repository default branch | No       |                     |
| `token`          | GitHub token used for the gh CLI                                            | No       | ${{ github.token }} |
| `dry-run`        | Print the issues that would be closed without changing anything             | No       | false               |
<!-- /action-docs:inputs -->

**Outputs**

<!-- action-docs:outputs source="versioning/close-merged-issues/action.yml" -->
| Name         | Description                                                                                                                                          |
|--------------|------------------------------------------------------------------------------------------------------------------------------------------------------|
| `closed`     | Space-separated numbers of the issues closed in this run (empty when none, also on a dry run)                                                        |
| `milestoned` | Space-separated numbers of the issues that got the release milestone in this run, including already closed ones (empty when none, also on a dry run) |
<!-- /action-docs:outputs -->

Test: `GITHUB_REPOSITORY=<owner/repo> RELEASE_BRANCH=release/next DRY_RUN=true bash versioning/close-merged-issues/close.sh` (`GH_TOKEN` set); unit tests against a fake `gh`: `bash tests/versioning.test.sh`.

---

### `sbom/generate`

Writes a Software Bill of Materials for a path or a container image and attests it. Every release of the reusable workflows carries one (`gh-release` input `sbom`, default `true`; `tauri-app.yml` and `docker-package.yml` do it in their own release path): "which releases contain package X in version Y" is answered without rebuilding. GitHub's own SBOM (dependency graph export) describes the manifests of the default branch; this one describes the lockfiles of the released commit or the image that was pushed.

- **Format: SPDX JSON (2.3)**, one format for every release. SPDX is the format GitHub's dependency graph export and `gh attestation` tooling use, so a consumer reads release SBOMs and the repository SBOM the same way, and `actions/attest-sbom` attests it with the predicate type `https://spdx.dev/Document/v2.3`.
- **Generator:** Syft (`anchore/sbom-action`, pinned to a commit SHA, raised by Renovate). It reads the lockfiles (`package-lock.json`, `Cargo.lock`, `uv.lock`, `poetry.lock`, `packages.lock.json`, …), so the SBOM lists the resolved versions, not the ranges of the manifest; `tests/sbom.test.sh` checks this on a fixture (`tests/fixtures/sbom/node`). A project without a lockfile yields only what Syft finds in the manifests.
- **Release asset:** `gh-release` creates the release as a draft with `sbom.spdx.json`, then publishes it (an immutable release (#243) accepts no upload once published). For an image, `docker-package.yml` generates the SBOM of the pushed image by digest and hands it to the release job.
- **Attestation:** `actions/attest-sbom` runs when the job grants `id-token: write` and `attestations: write`. Without `id-token` the action only generates and logs that it did not attest; a failing attestation (private repository without a plan that supports them) is a warning, never a failure. For an image (`subject-name`, `subject-digest`) the attestation is pushed to the registry and so attached to the image.
- **Reusable workflows:** `tauri-app.yml` already grants both permissions in its `publish` job, so its SBOM is attested. The job permissions of `node-package.yml`, `angular-package.yml`, `nuget-package.yml`, `python-package.yml` and `docker-package.yml` do not include them (adding them would fail callers that do not grant them, a breaking change in v1): their SBOM is generated and attached, attested only when a caller's own job calls `sbom/generate` with the permissions. Input `sbom: false` turns it off in every workflow.

> **Prerequisite for the attestation:** `permissions: id-token: write`, `attestations: write` (and `packages: write` for an image).

```yaml
steps:
  - uses: actions/checkout@v4
  - uses: GravionLabs/ci/sbom/generate@v1
    with:
      output-file: sbom.spdx.json
```

**Verify** a downloaded asset against the attestation:

```bash
gh release download v1.2.3 --repo <owner>/<repo> --pattern sbom.spdx.json
gh attestation verify sbom.spdx.json --repo <owner>/<repo> --predicate-type https://spdx.dev/Document/v2.3
# an image
gh attestation verify oci://ghcr.io/<owner>/<image>:1.2.3 --repo <owner>/<repo> --predicate-type https://spdx.dev/Document/v2.3
```

**Inputs**

<!-- action-docs:inputs source="sbom/generate/action.yml" -->
| Name               | Description                                                                                                          | Required | Default             |
|--------------------|----------------------------------------------------------------------------------------------------------------------|----------|---------------------|
| `path`             | Directory to catalog (lockfiles are read, not the manifest ranges). Ignored when image is set                        | No       | .                   |
| `image`            | Container image to catalog (e.g. ghcr.io/org/app:1.2.3) instead of a path; the runner must be able to pull it        | No       |                     |
| `output-file`      | File the SBOM is written to                                                                                          | No       | sbom.spdx.json      |
| `generate`         | Set to false to skip the generation and only attest the file already at output-file                                  | No       | true                |
| `attest`           | Attest the SBOM (actions/attest-sbom) when the permissions are granted                                               | No       | true                |
| `subject-path`     | File the attestation is about (e.g. the package); default: the SBOM file itself. Ignored when subject-name is set    | No       |                     |
| `subject-name`     | Image name without tag for the attestation of an image (e.g. ghcr.io/org/app); needs subject-digest                  | No       |                     |
| `subject-digest`   | Image digest (sha256:...) for the attestation of an image                                                            | No       |                     |
| `push-to-registry` | Push the attestation to the registry of the image, attaching it to the image (needs subject-name and subject-digest) | No       | true                |
| `github-token`     | Token for the attestation                                                                                            | No       | ${{ github.token }} |
<!-- /action-docs:inputs -->

Test: `bash tests/sbom.test.sh` (the lockfile check needs `syft`; the CI job installs it).

---

### `renovate/check-result`

Fails the job unless every repository of a Renovate run ended with `"result": "done"`. Renovate exits 0 when it aborts a
repository (`repository-changed`, `external-host-error`, …), so the run is green although no pull request was opened and
the Dependency Dashboard was not updated (#358). It reads the JSON log that Renovate writes to `LOG_FILE`, writes the
result per repository to the step summary and, on a failure, lists the warnings and errors of the run as hints. Needs
`jq` (preinstalled on GitHub-hosted runners).

`renovatebot/github-action` passes only some variables into its container: add `LOG_FILE` with `additional-env-list`
and keep the file under `/tmp` (mounted by default). A `log-level` input of `workflow_dispatch` makes a debug run one click.

**Usage:**

```yaml
on:
  workflow_dispatch:
    inputs:
      log-level:
        type: choice
        options: [info, debug]
        default: info

    steps:
      - uses: renovatebot/github-action@<sha> # v46.3.12
        with:
          token: ${{ steps.app-token.outputs.token }}
          additional-env-list: |
            LOG_FILE
            LOG_FILE_LEVEL
        env:
          RENOVATE_REPOSITORIES: ${{ github.repository }}
          LOG_LEVEL: ${{ inputs.log-level || 'info' }}
          LOG_FILE: /tmp/renovate-log.ndjson
          LOG_FILE_LEVEL: info
      - name: Check Renovate result
        if: ${{ !cancelled() }}
        uses: GravionLabs/ci/renovate/check-result@v1
```

**Inputs**

<!-- action-docs:inputs source="renovate/check-result/action.yml" -->
| Name       | Description                                                                                                                              | Required | Default                  |
|------------|------------------------------------------------------------------------------------------------------------------------------------------|----------|--------------------------|
| `log-file` | Path of the JSON log file of Renovate (the LOG_FILE given to renovatebot/github-action; it must be under a mounted volume, default /tmp) | No       | /tmp/renovate-log.ndjson |
<!-- /action-docs:inputs -->

Test: `bash tests/renovate-check-result.test.sh`.

---

### `versioning/close-milestones`

After the release tag `v<x.y.z>` exists, closes the open milestones that shipped with it and renames them to `M<nnn> [<Topic>] (x.y.z)` (`M016 Topic` becomes `M016 Topic (5.0.0)`; a legacy `x.y.z` title is closed without renaming). `gh-release` runs it by default (input `close-milestones`), `tauri-app.yml` runs it in `publish`; callers change nothing but the version of the reusable workflow (`issues: write` is already granted for `close-release-issues`).

- **Shipped with the release** is decided from the release, not from the number: the pull requests named in the commit subjects of the previous stable tag to this tag (`(#n)`, `Merge pull request #n`) count, and so do the issues they close (`Closes`, `Fixes`, `Resolves #n`; `Refs` never). A milestone is shipped when one of those pull requests or issues belongs to it. Several milestones in one release all get the same version. A first release reads the whole history of the tag.
- **Open issues keep it open:** a shipped milestone with open issues is never closed; the run prints a notice with the milestone and the open issues.
- **Pre-release** versions (`1.2.0-rc.1`) close nothing. Titles that are neither `M<nnn>` nor `x.y.z` are left open with a notice.
- Idempotent: a closed milestone is not listed again, so a second run changes nothing. `dry-run` prints `would close milestone '<title>' as '<new title>'`. API problems only warn (exit 0).

> **Prerequisite:** `permissions: contents: read`, `issues: write`.

```yaml
steps:
  - uses: GravionLabs/ci/versioning/close-milestones@v1
    with:
      version: ${{ needs.determine-version.outputs.semver }}
```

**Inputs**

<!-- action-docs:inputs source="versioning/close-milestones/action.yml" -->
| Name         | Description                                                                                     | Required | Default             |
|--------------|-------------------------------------------------------------------------------------------------|----------|---------------------|
| `version`    | Released version without prefix (e.g. 1.2.0); a pre-release version (1.2.0-rc.1) closes nothing | **Yes**  | —                   |
| `tag-prefix` | Prefix of the release tag                                                                       | No       | v                   |
| `token`      | GitHub token used for the gh CLI                                                                | No       | ${{ github.token }} |
| `dry-run`    | Print what would change without closing or renaming anything                                    | No       | false               |
<!-- /action-docs:inputs -->

Test: `bash tests/close-milestones.test.sh` (fake `gh`).

---

### `pr-checks.yml`

Reusable workflow with the pull request checks of a repository. Call it from a workflow on `pull_request`; it runs all checks as steps of **one job, `PR checks`**, so a pull request takes one runner and waits in the queue once. It runs with `permissions: {}` at the top; the job has `contents: read`, `issues: read` and `pull-requests: read`. Only the `workflows` check checks out the repository.

Every check is a step of its own. A failed check does not keep the later ones from running, and the job fails when one of them failed; a check that is switched off is skipped and does not fail the job. **`PR checks` is the only check a ruleset requires**; this name must not change.

The steps, in this order:

- **`readiness`** (input `readiness`): runs [`pr-checks/readiness`](#pr-checksreadiness). The PR body must close at least one issue (`Closes|Fixes|Resolves #n`; PRs from `release/**`, and `renovate/**`, `dependabot/**`, `partition/sync-*` and `partition/release-*` branches of this repository are exempt, input `require-issue`), and each closed issue must have none of the `not-ready-labels` and no open "blocked by" issue. The job summary lists every problem.
- **`adr`** (input `adr`): runs [`pr-checks/adr`](#pr-checksadr). It reads `.agents/config.json` of the **base** branch; without `governance.adrPaths` it is skipped green with a notice. A PR whose changed files match `governance.adrPaths` (globs), or that closes an issue labelled `needs-decision`, must add or change a `<governance.adrDir>/*.md`; a new ADR needs a `Status:` line (`Proposed`, `Accepted`, `Superseded`, `Deprecated`) and a number not used in `adrDir` of the base branch. A label of `governance.skipLabels` (default `skip-adr`) skips the check and the summary says so. A PR from a `renovate/**` or `dependabot/**` branch of this repository is a dependency update: its matched paths need no ADR and the summary names the branch (the `needs-decision` rule still applies). The same holds for a merge or release pull request of partition (`partition/sync-*` or `partition/release-*` branch of this repository). Needs `contents: read`, `issues: read`, `pull-requests: read`.
- **`spec`** (input `spec`): runs [`pr-checks/spec`](#pr-checksspec). It reads `governance.specMap` and `governance.specMode` from `.agents/config.json` of the **base** branch; without a map it is skipped green with a notice. For each map entry (glob to spec path or list of spec paths) with a changed file under the glob but none of its specs changed, `specMode: warn` (default) writes a warning annotation and the summary and passes, `require` fails. A line `no spec change needed` in the PR body turns the failure into a warning, named in the summary. Tests and `.md` files under the globs are not counted. Needs `contents: read`, `pull-requests: read`.
- **`title`** (input `title`): runs [`pr-checks/title`](#pr-checkstitle). The PR title, read through the API (so also after an `edited` event), must match `^(build|chore|ci|docs|feat|fix|perf|refactor|revert|style|test)(\([^)]+\))?!?: .+`. It must agree with the commits (`pulls/<nr>/commits`): if a commit has `!` after its type or a `BREAKING CHANGE:` or `BREAKING-CHANGE:` footer the title needs `!`, and if a commit is `feat:` the title must be `feat`. A PR into the default branch from a branch that is not exempt (hotfix) also needs every commit to be a Conventional Commit (merge commits are ignored; the API lists at most 250 commits). Release PRs from `release/**` and merge-back PRs (head is the default branch) of the same repository are exempt, and so are the merge and release PRs of partition (`partition/sync-*` or `partition/release-*` branch of this repository); a fork branch with such a name is checked. Needs `pull-requests: read`.
- **`persistence`** (input `persistence`): runs [`pr-checks/persistence`](#pr-checkspersistence). Fails a PR whose added lines install background persistence (scheduled tasks, Run keys, autostart, services, LaunchAgents, systemd timers, cron) or whose installer scripts start a script host; a file that references an accepted ADR with `persistence-allowed: <path>` passes. Needs `contents: read`, `pull-requests: read`.
- **`workflows`** (input `workflows`, default `false`; last): a step reads the changed files through the API; only when one is under `.github/` the repository is checked out and [`pr-checks/workflows`](#pr-checksworkflows) runs, otherwise both are skipped.

| Input | Default | Description |
|---|---|---|
| `readiness` | `true` | Run the readiness check |
| `adr` | `true` | Run the adr check |
| `spec` | `true` | Run the spec check |
| `title` | `true` | Run the title check |
| `persistence` | `true` | Run the persistence check |
| `not-ready-labels` | `needs-refinement,needs-decision` | Labels that make a closed issue not ready |
| `require-issue` | `true` | Fail a PR that closes no issue (release, Renovate, Dependabot and partition merge or release PRs exempt) |
| `workflows` | `false` | Run the workflows check |
| `workflows-baseline` | `.github/workflows-baseline.json` | Baseline file of the workflows check |
| `retarget`, `release-branch` | | Deprecated no-ops, kept for one major. The retarget job is gone: a pull request may target the default branch; `release/next` is for the work of a milestone |

The `governance` keys of `.agents/config.json` (names fixed here; GravionLabs/skills#65 that documents them in the skills is pending):

```json
{ "governance": { "adrPaths": ["src/**", "**/*.proto"], "adrDir": "docs/adr", "skipLabels": ["skip-adr"], "specMap": { "src/api/**": "docs/spec/api.md" }, "specMode": "warn" } }
```

```yaml
name: PR checks
on:
  pull_request:
    branches: [main, 'release/**']
    types: [opened, edited, synchronize, reopened]
permissions: {}
jobs:
  pr-checks:
    permissions:
      contents: read
      issues: read
      pull-requests: read
    uses: GravionLabs/ci/.github/workflows/pr-checks.yml@v1
```

A repository that wants only the title check turns the others off:

```yaml
jobs:
  pr-checks:
    permissions:
      pull-requests: read
    uses: GravionLabs/ci/.github/workflows/pr-checks.yml@v1
    with:
      readiness: false
      adr: false
      spec: false
```

> The check name that reaches the ruleset is `<caller job id or name> / PR checks`; keep the caller job id `pr-checks` in every repository so the name is the same everywhere.

This repository's own caller is `.github/workflows/pr-checks-caller.yml`: `title` and `readiness` run, `adr`, `spec`, `persistence` and `workflows` are off (`workflows` follows with the release that carries `pr-checks/workflows`; the baseline is `.github/workflows-baseline.json`).

Tests: `node --test "tests/pr-checks/*.test.mjs"` and `bash tests/pr-checks-workflow.test.sh` (needs `yq` and `jq`); the `test-pr-checks` job of `ci.yml` runs both and runs the action against the pull request.

### `pr-checks/readiness`

Fails when a pull request closes no issue (release, Renovate and Dependabot PRs exempt, as are the `partition/sync-*` and `partition/release-*` branches of this repository) or closes an issue that is not ready: it carries a not-ready label or is blocked by an issue that is still open. Run it on `pull_request`; needs `issues: read` and `pull-requests: read`. The PR body is read through the API, so an edit after the event is seen.

<!-- action-docs:inputs source="pr-checks/readiness/action.yml" -->
| Name               | Description                                                                                                                                                                                        | Required | Default                         |
|--------------------|----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------|----------|---------------------------------|
| `not-ready-labels` | Comma-separated labels that make an issue not ready                                                                                                                                                | No       | needs-refinement,needs-decision |
| `require-issue`    | Fail when the PR body closes no issue; PRs from release/** branches and renovate/**, dependabot/**, partition/sync-* or partition/release-* branches of this repository are exempt (true or false) | No       | true                            |
| `token`            | Token with issues and pull-requests read access                                                                                                                                                    | No       | ${{ github.token }}             |
<!-- /action-docs:inputs -->

### `pr-checks/title`

Fails when the pull request title is not a Conventional Commit, contradicts the commits (breaking commit without `!`, `feat:` commit under another type) or, for a hotfix PR into the default branch, when a commit is not a Conventional Commit. Release and merge-back PRs and the merge and release PRs of partition (`partition/sync-*` and `partition/release-*` branches of this repository) are exempt. Needs `pull-requests: read`.

<!-- action-docs:inputs source="pr-checks/title/action.yml" -->
| Name    | Description                          | Required | Default             |
|---------|--------------------------------------|----------|---------------------|
| `token` | Token with pull-requests read access | No       | ${{ github.token }} |
<!-- /action-docs:inputs -->

### `pr-checks/adr`

Fails when a pull request touches `governance.adrPaths` (or closes an issue labelled `needs-decision`) without an added or changed ADR in `governance.adrDir`, or adds an ADR without a valid `Status:` line or with a number already used on the base branch. A renamed file counts by its new name; a deleted ADR does not count. A pull request from a `renovate/**` or `dependabot/**` branch of this repository (never a fork) is a dependency update: it needs no ADR for an `adrPaths` match and the summary names the head branch; the `needs-decision` rule and the checks of new ADRs still apply. The same holds for a merge or release pull request of partition (`partition/sync-*` or `partition/release-*` branch of this repository). Config is read from the base branch through the API; without `governance.adrPaths` the action is skipped green. Needs `contents: read`, `issues: read`, `pull-requests: read`.

Limits: glob patterns support `**`, `*` and `?` but not `{a,b}` or `[...]` (such a pattern never matches). `governance.adrDir` is required once `governance.adrPaths` is set. The Status rule needs a `Status:` line; a `## Status` heading does not count.

<!-- action-docs:inputs source="pr-checks/adr/action.yml" -->
| Name    | Description                                               | Required | Default             |
|---------|-----------------------------------------------------------|----------|---------------------|
| `token` | Token with contents, issues and pull-requests read access | No       | ${{ github.token }} |
<!-- /action-docs:inputs -->

### `pr-checks/spec`

Warns (`governance.specMode: warn`, default) or fails (`require`) when a pull request changes files under a glob of `governance.specMap` (glob to spec path, or to a list of spec paths) without changing any mapped spec. A line `no spec change needed` in the PR body (plain, as list item or ticked checkbox) turns a failure into a warning and the summary names it. Tests (`tests/`, `*.test.*`, `*_test.*`, `*.Tests/`) and `.md` files are not counted. Config is read from the base branch through the API; without `governance.specMap` the action is skipped green. Needs `contents: read`, `pull-requests: read`. Same glob limits as `pr-checks/adr`.

<!-- action-docs:inputs source="pr-checks/spec/action.yml" -->
| Name    | Description                                       | Required | Default             |
|---------|---------------------------------------------------|----------|---------------------|
| `token` | Token with contents and pull-requests read access | No       | ${{ github.token }} |
<!-- /action-docs:inputs -->

### `pr-checks/persistence`

GravionLabs apps never install background persistence: a scheduled task of an app got a machine flagged by Microsoft Defender and cut off the network (#231). The action fails a pull request whose **added lines** contain one of these mechanisms; each hit is an error annotation with file, line, pattern and the rule, and the job summary lists them.

| Rule | Found by |
|---|---|
| Windows scheduled task | `schtasks`, `Register-`/`New-`/`Set-ScheduledTask*`, `ITaskService`, `Schedule.Service`, the task XML namespace `…/2004/02/mit/task` |
| Run key | `CurrentVersion\Run`, `CurrentVersion\RunOnce` |
| Autostart | `tauri-plugin-autostart`, `@tauri-apps/plugin-autostart`, `auto-launch`/`auto_launch`, `setLoginItemSettings`, `SMAppService`, `SMLoginItemSetEnabled` |
| Windows service | `New-Service`, `sc create`, `CreateService(` |
| LaunchAgent/LaunchDaemon | `LaunchAgents`, `LaunchDaemons`, `launchctl load\|bootstrap\|enable\|submit`, an added file under `LaunchAgents/` or `LaunchDaemons/` |
| systemd user unit or timer | `systemctl --user enable\|start\|link`, `OnCalendar=`, `OnUnitActiveSec=`, `OnBootSec=`, an added `*.timer` file |
| cron | `crontab` |
| Script host in an installer | in `*.nsh`, `*.nsi`, `*.wxs`, `*.wxi`: `powershell`, `pwsh`, `nsExec::`, `ExecWait` of `cmd`/`wscript`/`cscript`/`mshta` |

Lock files count (a dependency on an autostart library is a hit). Markdown files (`.md`, `.mdx`) and removed lines are not scanned. A file without a diff from the API (binary or too large) is not scanned and gets a warning.

**Exception:** only with an accepted ADR. The file with the hits contains a line `persistence-allowed: <path of the ADR>` (any comment style); the file is read from the head of the PR, the ADR from the **base** branch, where it must already have `Status: Accepted` (a PR cannot accept its own exception: merge the ADR first). A missing or not accepted ADR keeps the hits as failures. The persistence must then be opt-in and removed by the uninstaller.

Needs `contents: read`, `pull-requests: read`. This repository's own caller keeps the job off, because the action ships the patterns and their fixtures.

<!-- action-docs:inputs source="pr-checks/persistence/action.yml" -->
| Name    | Description                                       | Required | Default             |
|---------|---------------------------------------------------|----------|---------------------|
| `token` | Token with contents and pull-requests read access | No       | ${{ github.token }} |
<!-- /action-docs:inputs -->

### `pr-checks/workflows`

Lints the workflows and actions of a repository with `actionlint` (shellcheck off, as in the `actionlint` job of `ci.yml`) and `zizmor` (offline, so the result depends on the files only) and compares the findings with a **baseline** (a ratchet, skill `ratchet`). Findings are counted per `<file>:<rule>` (zizmor: its rule name, actionlint: `actionlint:<kind>`), never per line, so unrelated edits do not make the baseline stale.

- **New finding or higher count:** the check fails. Fix it; an entry added to the baseline needs the sign-off of the owner.
- **Fixed finding that is still in the baseline:** the check fails too; remove it from the baseline in the same change.
- **A tool that fails** (rather than reporting findings): the step `Lint the workflows` fails and names the tool and its status. Findings are zizmor's exit code 0 (`--no-exit-codes`) and actionlint's 0 or 1.
- **Missing baseline:** the check fails and says how to create it: run the action once with `init: true` (writes `.github/workflows-baseline.json`) and commit the file (`{}` when the workflows are clean).
- **Intended findings** (for example the `GravionLabs/ci@v1` self-references of ci) belong in `.github/zizmor.yml` of the repository with a reason, not in the baseline; the file is honored.
- The tools run in pinned versions (`zizmor-version`, `actionlint-version` with the SHA-256 of the release archive). The job of the repository needs a checkout before the action, with `persist-credentials: false`.

In `pr-checks.yml` the `workflows` check (input `workflows`, **default `false`**: a repository switches it on once it has its baseline; input `workflows-baseline` names another file) is the last part of the job `PR checks`: the action runs only when the pull request changes a file under `.github/` (a step before it reads the file list through the API); otherwise the checkout and the lint are skipped. This is the only part of `pr-checks.yml` that checks out the repository; it runs on `pull_request`, so a fork PR gets a read-only token and no secret.

Tests: `node --test "tests/pr-checks/workflows.test.mjs"` (rules, entry point and the lint step `lint.sh` with stand-in tools) and `bash tests/pr-checks-workflow.test.sh` (steps, permissions, checkout).

<!-- action-docs:inputs source="pr-checks/workflows/action.yml" -->
| Name                 | Description                                                                    | Required | Default                                                          |
|----------------------|--------------------------------------------------------------------------------|----------|------------------------------------------------------------------|
| `baseline`           | Baseline file (JSON, `<file>:<rule>` -> count) relative to the repository root | No       | .github/workflows-baseline.json                                  |
| `zizmor-version`     | Version of zizmor installed with pipx                                          | No       | 1.32.0                                                           |
| `actionlint-version` | Version of actionlint (the checksum below belongs to the default)              | No       | 1.7.12                                                           |
| `actionlint-sha256`  | SHA-256 of actionlint_<version>_linux_amd64.tar.gz                             | No       | 8aca8db96f1b94770f1b0d72b6dddcb1ebb8123cb3712530b08cc387b349a3d8 |
| `init`               | Write the baseline from the current findings instead of checking (first setup) | No       | false                                                            |
<!-- /action-docs:inputs -->

### `issues/conventions`

Sets the `[Level] ` title prefix from the level label of an issue and flags issues that miss required sections. Run it on `issues` events; used by `issues.yml`.

- **Title:** the first label of `levels` that the issue carries decides the prefix (`epic` becomes `[Epic]`, `pbi` `[PBI]`, others capitalized). Existing leading `[...]` prefixes and the legacy `Epic:`, `Feature:`, `Bug:` prefixes are replaced by exactly one `[Level] `. Issues without a level label are left alone.
- **Sections:** for levels listed in `required-sections`, a missing heading (`##` to `####`, case-insensitive) adds the label `needs-refinement` and one comment (marked with `<!-- gravionlabs-ci:issue-conventions -->`, updated in place, never duplicated). Once all sections exist the label is removed; when the level label changes to one without required sections, the label is removed only if the action set it (its comment says so).
- **Milestone rule** (on `milestoned`/`demilestoned`): an Epic never has a milestone, so it is removed with the comment `An Epic never has a milestone (milestone rule), removed <title>.`. A Feature with a milestone gets one comment (marker `<!-- gravionlabs-ci:milestone-rule -->`, updated in place, set to "resolved" once fixed) listing its open sub-issues outside that milestone (other milestone, none, or another repository) as `<owner>/<repo>#<n> (<milestone|none>)`. A PBI or Bug milestoned or demilestoned re-checks its parent Feature (same repository) the same way. Issues without a level label are left alone.

> **Prerequisite:** `permissions: issues: write`. The default `token` is the `GITHUB_TOKEN`, so the edits it makes trigger no further workflow run.

**Usage:**

```yaml
on:
  issues:
    types: [opened, edited, labeled, unlabeled, reopened]
permissions:
  issues: write

steps:
  - uses: GravionLabs/ci/issues/conventions@v1
    with:
      required-sections: '{"task":["Files","Done when"]}'
```

**Inputs**

<!-- action-docs:inputs source="issues/conventions/action.yml" -->
| Name                | Description                                                                                                                                            | Required | Default                   |
|---------------------|--------------------------------------------------------------------------------------------------------------------------------------------------------|----------|---------------------------|
| `levels`            | Comma-separated level labels in precedence order; the label becomes the title prefix (known ones as Epic, Feature, PBI, Task, Bug, others capitalized) | No       | epic,feature,pbi,task,bug |
| `required-sections` | JSON map of level label to required headings, e.g. {"task":["Files","Done when"]}; empty or {} disables the section check                              | No       | {}                        |
| `token`             | Token with issues write access                                                                                                                         | No       | ${{ github.token }}       |
<!-- /action-docs:inputs -->

Invalid JSON or a non-array value in `required-sections` fails with `Invalid required-sections JSON`. Code: `issues/conventions/conventions.mjs` (pure rules) and `run.mjs` (API calls).

Test: `node --test "issues/conventions/*.test.mjs"` (quote the glob: Node 24 treats a bare directory as a file); Node 21+).

### `project/needs`

Keeps the project field `Needs` current by running its `Sync-ProjectNeeds.ps1` (see [Project standard](docs/project-standard.md)). Used by the `needs` job of `issues.yml`; run it on `issues`, `pull_request` (or `pull_request_target`), `schedule` or `workflow_dispatch`.

- **Event mode (`mode: event`):** syncs the issue of the event plus its parent. Issue events: `labeled`, `unlabeled`, `closed`, `reopened`, `milestoned`, `demilestoned` (the field `Current`); dependents are synced too on `closed`, `reopened` and when the label `merged` is added or removed. Pull requests (`pull_request`, or `pull_request_target`): the issue number is the leading number of the head branch after an optional `<prefix>/` (`feat/63-x`, `63-x`); a branch without one logs a notice and does nothing.
- **Full mode (`mode: full`):** syncs every item of the calling repository; `schedule` and `workflow_dispatch` events without a mode do this too.
- **Project mode (`mode: project`):** syncs every item of the project regardless of repository (items are read without the `q=repo:` filter; sub-issue, blocker and pull request lookups use each item's own repository). Wins over `issues`.
- **Reads and `Current`:** REST only (project items with their fields; `sub_issues`, `dependencies/*` and `pulls` only where the item summaries announce data), so no GraphQL budget is used; `mode: full` reads only the calling repository's items (`q=repo:`). The sync also keeps the single-select field `Current` (`Yes` on the items of the current milestone of their repository; milestones are read once per repository).
- **Security:** nothing is checked out; the script is read from the action's own repository ref, the calling repository and PR code are never checked out, and event data (head ref, label) reaches the script through the environment only.
- **Token:** classic PAT with the scope `project`, plus `repo` for a private repository; a user-owned project is not writable with the `GITHUB_TOKEN`. The step works in a job with `permissions: {}`. No token: one warning, green step.

**Usage:**

```yaml
on:
  schedule:
    - cron: '17 3 * * *'
permissions: {}

steps:
  - uses: GravionLabs/ci/project/needs@v1
    with:
      project-url: https://github.com/users/<owner>/projects/<n>
      mode: project
      token: ${{ secrets.PROJECT_TOKEN }}
```

**Inputs**

<!-- action-docs:inputs source="project/needs/action.yml" -->
| Name          | Description                                                                                                                                                                                                                           | Required | Default |
|---------------|---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------|----------|---------|
| `project-url` | Project URL, https://github.com/users/<owner>/projects/<n> or https://github.com/orgs/<owner>/projects/<n>                                                                                                                            | **Yes**  | —       |
| `token`       | Classic PAT with the scope project, plus repo for a private repository (a user-owned project is not writable with the GITHUB_TOKEN); empty skips the sync with a warning                                                              | No       |         |
| `mode`        | event: sync the issue of the event (and its parent, plus dependents on blocker events); full: sync every item of the calling repository; project: sync every item of the project, regardless of repository (the central nightly sync) | No       | event   |
| `issues`      | Issue numbers (space, comma or newline separated) to sync with their parents and dependents; overrides the event (mode full and project still win)                                                                                    | No       |         |
<!-- /action-docs:inputs -->

Test: `bash tests/project-needs.test.sh` (stub `pwsh`, no network).

### `project/reopen-status`

Sets the project field `Status` of the item of a reopened issue to `Todo` when it is `Done` (other values stay). Used by the `reopen-status` job of `issues.yml`; run it on `issues: reopened`. Without it the built-in project workflow "Auto-close issue" closes the reopened issue again. Nothing is checked out; the issue number reaches the script through the environment only. It works through GraphQL (item, field, option, `updateProjectV2ItemFieldValue`). Token: classic PAT with the scope `project` (plus `repo` for a private repository); no token, an issue outside the project or an API error gives a warning or notice and a green step.

```yaml
on:
  issues:
    types: [reopened]
permissions: {}

steps:
  - uses: GravionLabs/ci/project/reopen-status@v1
    with:
      project-url: https://github.com/users/<owner>/projects/<n>
      token: ${{ secrets.PROJECT_TOKEN }}
```

**Inputs**

<!-- action-docs:inputs source="project/reopen-status/action.yml" -->
| Name          | Description                                                                                                  | Required | Default |
|---------------|--------------------------------------------------------------------------------------------------------------|----------|---------|
| `project-url` | Project URL, https://github.com/users/<owner>/projects/<n> or https://github.com/orgs/<owner>/projects/<n>   | **Yes**  | —       |
| `token`       | Classic PAT with the scope project, plus repo for a private repository; empty skips the reset with a warning | No       |         |
<!-- /action-docs:inputs -->

Test: `bash tests/project-reopen-status.test.sh` (stub `gh` with a GraphQL fixture, no network).

---

## Rust Actions

### `rust/setup`

Installs the Rust toolchain (the repository's `rust-toolchain.toml`, or an explicit `toolchain`, or stable), adds components and targets, and caches cargo builds with `Swatinem/rust-cache`. With `cache-save: 'false'` (for example `${{ github.event_name != 'pull_request' }}`) the cache is only restored: a pull request reads the caches of its base branch, and its own copies would push those out of the repository's 10 GB. With `tauri-linux-deps: 'true'` it installs the Linux system libraries that Tauri 2 needs (webkit2gtk 4.1). The Linux packages (Tauri libraries plus `linux-packages`) are installed directly with `apt-get install --no-install-recommends`, without a package cache: a cache hit restored the files without registering them with dpkg, so everything was installed again. The apt index is refreshed first, with one retry (a stale index of the runner image makes the mirror answer 404 for replaced package versions); a failed install fails the step. `apt-cache-version` has no effect and remains only so that callers do not break. Other runners skip the step.

**Usage:**

```yaml
- uses: GravionLabs/ci/rust/setup@v1
  with:
    tauri-linux-deps: 'true'
```

**Inputs**

<!-- action-docs:inputs source="rust/setup/action.yml" -->
| Name                | Description                                                                                                                                                         | Required | Default        |
|---------------------|---------------------------------------------------------------------------------------------------------------------------------------------------------------------|----------|----------------|
| `toolchain`         | Toolchain to install (stable, 1.94.1, ...). Leave empty to use rust-toolchain.toml of the repository, or stable when there is none.                                 | No       |                |
| `components`        | Comma-separated components (for example rustfmt,clippy). Added to those of rust-toolchain.toml.                                                                     | No       | rustfmt,clippy |
| `targets`           | Comma-separated extra targets (for example aarch64-unknown-linux-gnu)                                                                                               | No       |                |
| `cache`             | Cache cargo builds with Swatinem/rust-cache                                                                                                                         | No       | true           |
| `cache-save`        | Save the cargo cache at the end of the job. 'false' only restores it, for example on pull requests, so that they do not fill the 10 GB of caches of the repository. | No       | true           |
| `cache-key`         | Extra cache key, for example the matrix target when several jobs share a runner OS                                                                                  | No       |                |
| `workspaces`        | Cargo workspaces for the cache (rust-cache syntax, e.g. ". -> target"). Empty uses the repository root.                                                             | No       |                |
| `tauri-linux-deps`  | Install the system libraries Tauri 2 needs on Linux runners (webkit2gtk 4.1 and friends). Ignored on other runners.                                                 | No       | false          |
| `linux-packages`    | Space-separated extra apt packages to install on Linux runners (for example libgtk-layer-shell-dev), besides the Tauri libraries. Ignored on other runners.         | No       |                |
| `apt-cache-version` | Without effect: the Linux apt packages are installed directly, without a cache. Kept so that callers do not break.                                                  | No       | v1             |
<!-- /action-docs:inputs -->

---

### `rust/ci`

Runs `cargo fmt --all --check`, `cargo clippy --all-targets -- -D warnings` and `cargo test` after one `rust/setup`. `exclude` leaves crates out of clippy and test (a Tauri crate that needs system libraries), `packages` limits the run to some crates. With `tauri-linux-deps` or `linux-packages` `rust/setup` installs the apt packages directly, without a cache; `apt-cache-version` has no effect.

**Usage:**

```yaml
- uses: GravionLabs/ci/rust/ci@v1
  with:
    exclude: 'myapp-tauri'
```

**Inputs**

<!-- action-docs:inputs source="rust/ci/action.yml" -->
| Name                | Description                                                                                                                                                         | Required | Default |
|---------------------|---------------------------------------------------------------------------------------------------------------------------------------------------------------------|----------|---------|
| `toolchain`         | Toolchain (empty: rust-toolchain.toml, else stable)                                                                                                                 | No       |         |
| `working-directory` | Directory of the Cargo workspace                                                                                                                                    | No       | .       |
| `exclude`           | Space-separated crates to leave out of clippy and test (for example a Tauri crate that needs system libraries)                                                      | No       |         |
| `packages`          | Space-separated crates to check instead of the whole workspace. Takes precedence over exclude.                                                                      | No       |         |
| `run-fmt`           | Run cargo fmt --check                                                                                                                                               | No       | true    |
| `run-clippy`        | Run cargo clippy with -D warnings                                                                                                                                   | No       | true    |
| `run-tests`         | Run cargo test                                                                                                                                                      | No       | true    |
| `all-features`      | Pass --all-features to clippy and test                                                                                                                              | No       | false   |
| `locked`            | Pass --locked to clippy and test (fail when Cargo.lock needs an update)                                                                                             | No       | true    |
| `cache-save`        | Save the cargo cache at the end of the job. 'false' only restores it, for example on pull requests, so that they do not fill the 10 GB of caches of the repository. | No       | true    |
| `tauri-linux-deps`  | Install the Tauri system libraries on Linux (needed when a Tauri crate is checked)                                                                                  | No       | false   |
| `linux-packages`    | Space-separated extra apt packages to install on Linux runners, besides the Tauri libraries                                                                         | No       |         |
| `apt-cache-version` | Without effect: the Linux apt packages are installed directly, without a cache. Kept so that callers do not break.                                                  | No       | v1      |
<!-- /action-docs:inputs -->

---

### `rust/release-binary`

Builds one binary for one target with a given version: writes the version into the workspace `Cargo.toml` for this build only, runs `cargo build --release`, packs the binary with the extra files (`tar.gz`, or `zip` on Windows) and a SHA-256 file, runs a smoke test and uploads the artifact named after the target. Use it in a matrix of targets after `determine-version`; builds that are not releases should pass `0.0.<run number>`.

**Usage:**

```yaml
- uses: GravionLabs/ci/rust/release-binary@v1
  with:
    version: ${{ needs.determine-version.outputs.semver }}
    package: myapp-cli
    binary: myapp
    target: ${{ matrix.target }}
```

**Inputs**

<!-- action-docs:inputs source="rust/release-binary/action.yml" -->
| Name              | Description                                                                                                                                            | Required | Default   |
|-------------------|--------------------------------------------------------------------------------------------------------------------------------------------------------|----------|-----------|
| `version`         | Version to build (SemVer). Written into the workspace Cargo.toml for this build only. Non-release builds should pass 0.0.<run number>.                 | **Yes**  | —         |
| `package`         | Crate to build (cargo -p). Several crates are separated by spaces.                                                                                     | **Yes**  | —         |
| `binary`          | Name of the binary the crate produces (without .exe). With several crates, the names of all binaries separated by spaces; the first names the archive. | **Yes**  | —         |
| `target`          | Rust target triple (for example x86_64-unknown-linux-gnu)                                                                                              | **Yes**  | —         |
| `archive-name`    | Base name of the archive. Default: <first binary>-<target>                                                                                             | No       |           |
| `extra-files`     | Space-separated files to pack next to the binary (for example README.md)                                                                               | No       | README.md |
| `smoke-test-args` | Arguments to run the packed binary with as a smoke test (empty to skip)                                                                                | No       | --version |
| `checkout`        | Check out the repository first                                                                                                                         | No       | true      |
| `upload`          | Upload the archive and its checksum as the artifact <target>                                                                                           | No       | true      |
<!-- /action-docs:inputs -->

**Outputs:** `archive` (file name of the archive).

## Tauri Actions

Release the installers of a Tauri 2 application in two steps. A matrix of installer jobs must not each create the release: parallel jobs then end up with two drafts and the assets split between them. `tauri/draft-release` creates the draft once (or finds it), and every `tauri/installers` job uploads into that draft by its id.

```yaml
jobs:
  draft:
    needs: determine-version
    runs-on: ubuntu-latest
    permissions: { contents: write }
    outputs:
      release-id: ${{ steps.draft.outputs.release-id }}
    steps:
      - id: draft
        uses: GravionLabs/ci/tauri/draft-release@v1
        with:
          version: ${{ needs.determine-version.outputs.semver }}

  installers:
    needs: [determine-version, draft]
    strategy:
      fail-fast: false
      matrix:
        include:
          - { os: ubuntu-24.04, target: x86_64-unknown-linux-gnu }
          - { os: macos-latest, target: aarch64-apple-darwin }
          - { os: windows-latest, target: x86_64-pc-windows-msvc }
    runs-on: ${{ matrix.os }}
    permissions: { contents: write }
    steps:
      - uses: GravionLabs/ci/tauri/installers@v1
        with:
          version: ${{ needs.determine-version.outputs.semver }}
          target: ${{ matrix.target }}
          release-id: ${{ needs.draft.outputs.release-id }}
          signing-private-key: ${{ secrets.TAURI_SIGNING_PRIVATE_KEY }}
          signing-private-key-password: ${{ secrets.TAURI_SIGNING_PRIVATE_KEY_PASSWORD }}
```

The publish job then publishes the draft, for example with `versioning/gh-release` as its last step (see there for the order draft, builds, checks, `gh-release`). A draft is visible only to people with write access to the repository, and its `latest.json` already has the URLs of the tag, which work once the release is published. Only builds from `main` should create the draft; other builds pass no `release-id` and only build.

`latest.json` of the updater is written by every installer job. If concurrent writes still lose a platform (check the published `latest.json`), set `strategy.max-parallel: 1` on the installers job.

### `tauri/draft-release`

**Inputs:** `version` (required), `token` (default `github.token`), `tag-prefix` (default `v`). **Outputs:** `release-id`, `tag`.

There is one release entry per version. A rerun for the same commit uses the draft again with its files. A draft made for another commit is used again too, but its files are deleted first and it then names the commit of this run. When the version is published already, the action fails and creates nothing. No git tag is created. Two runs that start at the same moment can still both create a draft: give the release workflow a `concurrency` group. Test: `bash tests/gh-release-rate-limit.test.sh`.

### `tauri/installers`

Sets the version in `package.json`, `src-tauri/tauri.conf.json` and `Cargo.toml`, installs Node, Rust (with the Tauri Linux libraries) and the dependencies, and runs `tauri-apps/tauri-action` for the matrix target. The update URLs of `latest.json` point at the release's own tag (`releases/download/v<version>/`; set `tag-name` when the draft has another `tag-prefix`), and the job fails when one follows `releases/latest/download/`.

**Inputs**

<!-- action-docs:inputs source="tauri/installers/action.yml" -->
| Name                           | Description                                                                                                                                                                                                                                              | Required | Default                                |
|--------------------------------|----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------|----------|----------------------------------------|
| `version`                      | Version to build (SemVer; WiX/MSI needs a numeric one: with a suffix such as 1.2.0-rc003 the MSI is skipped on Windows and only the NSIS installer is built)                                                                                             | **Yes**  | —                                      |
| `target`                       | Rust target triple of this matrix entry                                                                                                                                                                                                                  | **Yes**  | —                                      |
| `release-id`                   | Id of the draft release to attach the installers to (output of tauri/draft-release). Empty: build only, upload nothing.                                                                                                                                  | No       |                                        |
| `tag-name`                     | Tag of the draft release, used in the update URLs of latest.json (output tag of tauri/draft-release; needed when its tag-prefix is not v). Empty: v<version>.                                                                                            | No       |                                        |
| `args`                         | Extra arguments for tauri build (for example --config src-tauri/tauri.bundle.conf.json)                                                                                                                                                                  | No       |                                        |
| `version-files`                | Space-separated JSON files whose version field is set                                                                                                                                                                                                    | No       | package.json src-tauri/tauri.conf.json |
| `cargo-toml`                   | Cargo.toml whose first package/workspace version line is set                                                                                                                                                                                             | No       | Cargo.toml                             |
| `node-version-file`            | File with the Node.js version (for example .nvmrc)                                                                                                                                                                                                       | No       | .nvmrc                                 |
| `package-manager`              | pnpm or npm                                                                                                                                                                                                                                              | No       | pnpm                                   |
| `linux-packages`               | Space-separated extra apt packages to install on a Linux runner, besides the Tauri libraries (for example libgtk-layer-shell-dev)                                                                                                                        | No       |                                        |
| `apt-cache-version`            | Without effect: the Linux apt packages are installed directly, without a cache. Kept so that callers do not break.                                                                                                                                       | No       | v1                                     |
| `token`                        | GITHUB_TOKEN with contents: write                                                                                                                                                                                                                        | No       | ${{ github.token }}                    |
| `signing-private-key`          | Private key that signs the update packages (secret TAURI_SIGNING_PRIVATE_KEY). Empty: unsigned updater artifacts are not created.                                                                                                                        | No       |                                        |
| `signing-private-key-password` | Password of the signing key                                                                                                                                                                                                                              | No       |                                        |
| `sign-macos`                   | 'true' signs and notarizes the macOS bundle (only on a macOS runner; ignored elsewhere). Fails before the build when an Apple secret is missing. The caller decides when: sign only on the default branch and release branches, never on a pull request. | No       | false                                  |
| `apple-certificate`            | Base64 of the Developer ID Application certificate (.p12), secret APPLE_CERTIFICATE                                                                                                                                                                      | No       |                                        |
| `apple-certificate-password`   | Password of the certificate, secret APPLE_CERTIFICATE_PASSWORD                                                                                                                                                                                           | No       |                                        |
| `apple-signing-identity`       | Signing identity, for example "Developer ID Application: Name (TEAMID)", secret APPLE_SIGNING_IDENTITY                                                                                                                                                   | No       |                                        |
| `apple-api-issuer`             | Issuer id of the App Store Connect API key used for notarization, secret APPLE_API_ISSUER                                                                                                                                                                | No       |                                        |
| `apple-api-key`                | Key id of the App Store Connect API key, secret APPLE_API_KEY                                                                                                                                                                                            | No       |                                        |
| `apple-api-key-content`        | Content of the App Store Connect API key file (.p8), secret APPLE_API_KEY_CONTENT                                                                                                                                                                        | No       |                                        |
| `sidecar-package`              | Crates to build as sidecar binaries (cargo build --release -p …), several separated by spaces. Empty: no sidecars. The binaries are listed in bundle.externalBin of tauri.conf.json.                                                                     | No       |                                        |
| `sidecar-binary`               | Names of the binaries the sidecar crates produce (without .exe), several separated by spaces. Each is copied to <sidecar-dir>/<name>-<target>[.exe], the name Tauri expects for externalBin.                                                             | No       |                                        |
| `sidecar-dir`                  | Directory for the sidecar files (must match the externalBin paths)                                                                                                                                                                                       | No       | src-tauri/binaries                     |
| `checkout`                     | Check out the repository first                                                                                                                                                                                                                           | No       | true                                   |
<!-- /action-docs:inputs -->

**macOS signing and notarization.** With `sign-macos: 'true'` on a macOS runner the action signs the `.app` and its `bundle.externalBin` sidecars with the Developer ID Application certificate (hardened runtime), notarizes with an App Store Connect API key and staples the ticket. Pass the six Apple values as `apple-certificate`, `apple-certificate-password`, `apple-signing-identity`, `apple-api-issuer`, `apple-api-key` and `apple-api-key-content` (the secrets `APPLE_CERTIFICATE`, `APPLE_CERTIFICATE_PASSWORD`, `APPLE_SIGNING_IDENTITY`, `APPLE_API_ISSUER`, `APPLE_API_KEY`, `APPLE_API_KEY_CONTENT`). A signing run fails before the build, naming the missing one, so an unsigned macOS bundle is never published. The variables are exported only after the dependencies are installed and only on a signing run (Tauri checks that they exist, not that they are non-empty), the API key is written to `$RUNNER_TEMP/AuthKey.p8` and removed at the end, and afterwards `codesign --verify --deep --strict`, the hardened runtime, `stapler validate` and `spctl -a -vv` must accept every `.app`. The caller decides when to sign: only on the default branch and `release/**`, never on a pull request. Script and test: `tauri/installers/apple-signing.sh`, `bash tests/apple-signing.test.sh`. One team-wide certificate and key serve every app (GravionLabs/poimen#791).

**Sidecar binaries (`bundle.externalBin`).** Tauri ships extra binaries (a CLI, an MCP server) with the installers when they are listed in `bundle.externalBin` of `tauri.conf.json`. Every entry `<path>/<name>` needs a file `<path>/<name>-<target-triple>[.exe]` before `tauri build`, and ends up as `<name>[.exe]` next to the application executable (Windows install directory, `Contents/MacOS` on macOS) or in `/usr/bin` (`.deb`, `.rpm`). Set `sidecar-package` and `sidecar-binary` and the action builds the crates for `target` after the version was set, copies each binary to `<sidecar-dir>/<name>-<target>[.exe]` and runs `<binary> --version` as a smoke test. `sidecar-dir` must match the `externalBin` path (default `src-tauri/binaries`). Without the inputs nothing changes.

```yaml
- uses: GravionLabs/ci/tauri/installers@v1
  with:
    version: ${{ needs.determine-version.outputs.build-version }}
    target: x86_64-unknown-linux-gnu
    sidecar-package: myapp-cli myapp-mcp
    sidecar-binary: myapp myapp-mcp
# tauri.conf.json: "bundle": { "externalBin": ["binaries/myapp", "binaries/myapp-mcp"] }
```

---

## Reusable Workflow: `tauri-app.yml`

For a Rust CLI, a Tauri 2 application, or both. `determine-version` runs first and every other job reads the version from its outputs. A push to the default branch is a release; every other run builds with `0.0.<run number>` and publishes nothing.

```
determine-version → ci → draft ─→ installers ─┐
                        └──────→ build (CLI) ─┴→ publish → update-changelog
```

The release stays a draft until the CLI archives, the installers, the pinned `latest.json` and `SHA256SUMS` are uploaded; publishing is the last write to it. Callers can therefore turn on immutable releases (a published release, its assets and its tag can no longer be changed). A rerun of a failed run works while the release is a draft; a rerun after publishing fails with a clear message (already in the `draft release` job) instead of changing assets.

**Usage:**

```yaml
name: release
on:
  push:
    branches: [main]
  workflow_dispatch:
concurrency:
  group: release-${{ github.ref }}
  cancel-in-progress: false
jobs:
  release:
    uses: GravionLabs/ci/.github/workflows/tauri-app.yml@v1
    permissions:
      contents: write
      issues: write
      pull-requests: read
      id-token: write
      attestations: write
    with:
      ci-exclude: myapp-tauri
      cli-package: myapp-cli
      cli-binary: myapp
      tauri: true
      installer-args: --config src-tauri/tauri.bundle.conf.json
    secrets: inherit
```

The caller decides when it runs (the matrix of macOS and Windows runners is expensive: run it on pushes to the default branch and on demand, not on every pull request). Without `cli-package` no CLI binaries are built, without `tauri` no installers.

**Inputs:** `gitversion-config-file` (`GitVersion.yml`), `ci-exclude`, `cli-package` and `cli-binary` (several, separated by spaces, go into one archive per target), `cli-matrix`, `tauri`, `installer-matrix`, `installer-args`, `installer-linux-packages`, `apt-cache-version` (without effect, the apt packages are installed without a cache), `installer-sidecars` (JSON `{"package":"…","binary":"…","dir":"…"}`, see `tauri/installers`), `sign-macos` (default `false`; signs and notarizes the macOS installer, see `tauri/installers`; only a run on the default branch or a `release/**` branch signs and passes the Apple secrets on, never a pull request), `cliff-config` (`cliff.toml`), `recreate-branch` (default empty = off; e.g. `release/next`: after the release the `publish` job pushes the branch from the released commit when it is missing on origin, through `versioning/gh-release/recreate-branch.sh`, never forcing or moving an existing one; set it when the repository deletes merged branches; the push uses the CI app token or `GH_PAT` when set, so the new branch starts `release-branch.yml`, else `github.token`, which starts no workflow). Test: `bash tests/tauri-app-workflow.test.sh`. **Secrets:** `TAURI_SIGNING_PRIVATE_KEY`, `TAURI_SIGNING_PRIVATE_KEY_PASSWORD`, `APPLE_CERTIFICATE`, `APPLE_CERTIFICATE_PASSWORD`, `APPLE_SIGNING_IDENTITY`, `APPLE_API_ISSUER`, `APPLE_API_KEY`, `APPLE_API_KEY_CONTENT` (with `sign-macos`), `CI_APP_ID`, `CI_APP_PRIVATE_KEY` (GitHub App `GravionLabs CI`, see "GitHub App") and `GH_PAT` (deprecated fallback), all optional.

**Release assets and provenance:** after all uploads the `publish` job downloads the release's assets into a temporary directory under `RUNNER_TEMP` (never into the caller's checkout, so a repository `assets/` directory is not hashed) and writes `SHA256SUMS` over every binary (CLI archives, `.exe`, `.msi`, `.dmg`, `.deb`, `.rpm`, `.AppImage`, `.app.tar.gz`; not `*.sig`, `latest.json` or the earlier `SHA256SUMS`), checks it with `sha256sum -c` and uploads it with `--clobber`. When the calling repository is public (`github.event.repository.private == false`) the SHA-pinned `actions/attest-build-provenance` attests the listed files (`subject-checksums` points to `SHA256SUMS`); a private repository keeps `SHA256SUMS` and skips the attestation without failing. The calling job must grant `id-token: write` and `attestations: write` (besides `contents: write`, `issues: write`, `pull-requests: read`), or the reusable workflow fails at startup. Verify a download:

```bash
sha256sum -c --ignore-missing SHA256SUMS
gh attestation verify <asset> --repo <owner>/<repo>
```

**Keys in environments:** a repository secret reaches a workflow of every branch. Put the keys into GitHub environments of the calling repository that admit only the branches that release, and name them: `signing-environment: signing` (`TAURI_SIGNING_*`, `APPLE_*`) and `app-environment: ci-app` (`CI_APP_ID`, `CI_APP_PRIVATE_KEY`; `release-branch.yml` has the same input). The caller keeps `secrets: inherit`; a secret of the environment wins over a repository secret of the same name, so delete the repository secrets after one signed run. The installers job names the signing environment only on the default branch and `release/**`, never for a pull request; any other run gets no key, so its Tauri config must not set `createUpdaterArtifacts`. A required reviewer of the environment holds every signed run, a release too, until it is approved. Both inputs are empty by default: nothing changes for a caller that does not set them.

**GitVersion pitfall:** do not pin `next-version` in `GitVersion.yml` to an old minor, or the release is numbered as a patch of that minor (a release of 0.5 was published as 0.4.3). Ask for a minor or major bump with `+semver: minor` or `+semver: major` in a commit message of the release.

---

## Reusable Workflow: `codeql.yml`

CodeQL for the release pull request and once a week. Of the pull requests only those of `release/*` and `partition/release-*` of the repository itself are analyzed. It replaces the default setup of code scanning, which has to be off. Without a run on `main` for each push, the base of the comparison is up to a week old.

```yaml
name: CodeQL
on:
  pull_request:
    branches: [main]
  schedule:
    - cron: '23 4 * * 1'
permissions: {}
jobs:
  codeql:
    uses: GravionLabs/ci/.github/workflows/codeql.yml@v1
    permissions:
      actions: read
      contents: read
      packages: read
      security-events: write
    with:
      languages: '[{"language":"actions"},{"language":"javascript-typescript"},{"language":"go","build-mode":"autobuild"}]'
```

**Inputs:** `languages` (required), `config-file`, `build-command` (for `build-mode: manual`), `dotnet-version`, `runner`, `timeout-minutes`. The checks are named `codeql / Analyze (<language>)`: a ruleset that requires the old names has to be changed. Test: `bash tests/codeql-workflow.test.sh`.

---

## Node.js Actions

### `node/setup`

Sets up Node.js with `actions/setup-node`, enables the package manager globally (pnpm via `npm install -g`), and configures caching for the package manager.

**Usage:**

```yaml
- uses: GravionLabs/ci/node/setup@v1
  with:
    node-version: '26'
    package-manager: 'pnpm'
```

**Inputs**

<!-- action-docs:inputs source="node/setup/action.yml" -->
| Name                      | Description                                                                                                                             | Required | Default |
|---------------------------|-----------------------------------------------------------------------------------------------------------------------------------------|----------|---------|
| `node-version`            | Version of Node.js to use (e.g. 26)                                                                                                     | No       | 26      |
| `package-manager`         | Package manager to use (npm, pnpm, yarn)                                                                                                | No       | npm     |
| `package-manager-version` | Version of the package manager to install (e.g. pnpm 11.6.0). Leave empty to auto-detect from the packageManager field in package.json. | No       |         |
<!-- /action-docs:inputs -->

---

### `node/build`

Installs dependencies and builds a Node.js project. Calls `node/setup` internally, then runs the package manager's install command and the configured build command.

**Usage:**

```yaml
- uses: GravionLabs/ci/node/build@v1
  with:
    package-manager: 'pnpm'
```

**Inputs**

<!-- action-docs:inputs source="node/build/action.yml" -->
| Name                      | Description                                                                                                                                        | Required | Default |
|---------------------------|----------------------------------------------------------------------------------------------------------------------------------------------------|----------|---------|
| `node-version`            | Version of Node.js to use (e.g. 26)                                                                                                                | No       | 26      |
| `package-manager`         | Package manager to use (npm, pnpm, yarn)                                                                                                           | No       | npm     |
| `package-manager-version` | Version of the package manager to install (e.g. pnpm 11.6.0). Leave empty to auto-detect from the packageManager field in package.json.            | No       |         |
| `working-directory`       | Working directory containing the Node.js project                                                                                                   | No       | .       |
| `build-command`           | Override the build command. If empty, automatically determined from the package-manager input (e.g. npm run build, pnpm run build, yarn run build) | No       |         |
<!-- /action-docs:inputs -->

---

### `node/ci`

Runs lint, build, and test with a single setup and dependency installation. Wraps `node/setup`, lint, `node/build`, and `node/test` in a single action to avoid redundant installs. Lint runs before build for fast failure.

**Usage:**

```yaml
- uses: GravionLabs/ci/node/ci@v1
  with:
    package-manager: 'pnpm'
    run-lint: true
```

**Inputs**

<!-- action-docs:inputs source="node/ci/action.yml" -->
| Name                      | Description                                                                                                                             | Required | Default   |
|---------------------------|-----------------------------------------------------------------------------------------------------------------------------------------|----------|-----------|
| `node-version`            | Version of Node.js to use (e.g. 26)                                                                                                     | No       | 26        |
| `package-manager`         | Package manager to use (npm, pnpm, yarn)                                                                                                | No       | npm       |
| `package-manager-version` | Version of the package manager to install (e.g. pnpm 11.6.0). Leave empty to auto-detect from the packageManager field in package.json. | No       |           |
| `working-directory`       | Working directory containing the Node.js project                                                                                        | No       | .         |
| `run-lint`                | Whether to run the lint step                                                                                                            | No       | true      |
| `lint-command`            | Override the lint command. If empty, auto-detected from package-manager.                                                                | No       |           |
| `build-command`           | Override the build command. If empty, auto-detected from package-manager.                                                               | No       |           |
| `run-tests`               | Whether to run the test suite                                                                                                           | No       | true      |
| `test-command`            | Override the test command. If empty, auto-detected from package-manager.                                                                | No       |           |
| `coverage-format`         | Coverage report format for the summary (cobertura, lcov)                                                                                | No       | cobertura |
| `upload-results`          | Whether to upload test results and coverage report as artifacts                                                                         | No       | true      |
| `publish-results`         | Whether to publish test results as a GitHub Check Run and coverage as a job summary                                                     | No       | true      |
<!-- /action-docs:inputs -->

---

### `node/test`

Runs Node.js unit tests with code coverage collection and result publishing. Calls `node/setup` internally, installs dependencies, runs tests, then uploads results and publishes a coverage summary.

**Usage:**

```yaml
- uses: GravionLabs/ci/node/test@v1
  with:
    package-manager: 'pnpm'
```

**Inputs**

<!-- action-docs:inputs source="node/test/action.yml" -->
| Name                      | Description                                                                                                                                                                                                                         | Required | Default   |
|---------------------------|-------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------|----------|-----------|
| `node-version`            | Version of Node.js to use (e.g. 26)                                                                                                                                                                                                 | No       | 26        |
| `package-manager`         | Package manager to use (npm, pnpm, yarn)                                                                                                                                                                                            | No       | npm       |
| `package-manager-version` | Version of the package manager to install (e.g. pnpm 11.6.0). Leave empty to auto-detect from the packageManager field in package.json.                                                                                             | No       |           |
| `working-directory`       | Working directory containing the Node.js project                                                                                                                                                                                    | No       | .         |
| `test-command`            | Override the test command. If empty, automatically determined from the package-manager input (e.g. npm run test:ci, pnpm run test:ci, yarn run test:ci). Must produce JUnit XML at test-results/junit.xml and coverage at coverage/ | No       |           |
| `coverage-format`         | Coverage report format for the summary (cobertura, lcov)                                                                                                                                                                            | No       | cobertura |
| `upload-results`          | Whether to upload test results and coverage report as artifacts                                                                                                                                                                     | No       | true      |
| `publish-results`         | Whether to publish test results as a GitHub Check Run and coverage as a job summary                                                                                                                                                 | No       | true      |
<!-- /action-docs:inputs -->

---

### `node/publish`

Configures npm registry authentication and publishes a Node.js package to the target registry. Supports npm, pnpm, and yarn. For pnpm 11+, sets `npm-auth-type=legacy` to skip unsupported OIDC token exchange.

Supports both same-job and cross-job publish patterns:
- **Same job** (after `setup/build/test`): leave `download-artifact: false`
- **Separate job**: set `download-artifact: true` and specify the `artifact-name`

**Usage:**

```yaml
- uses: GravionLabs/ci/node/publish@v1
  with:
    package-manager: 'pnpm'
    registry-url: 'https://npm.pkg.github.com/'
    npm-token: ${{ secrets.GH_PAT }}
```

**Inputs**

<!-- action-docs:inputs source="node/publish/action.yml" -->
| Name                      | Description                                                                                                                                                                                                                                                       | Required | Default                     |
|---------------------------|-------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------|----------|-----------------------------|
| `package-manager`         | Package manager to use (npm, pnpm, yarn)                                                                                                                                                                                                                          | No       | npm                         |
| `package-manager-version` | Version of the package manager to install (e.g. pnpm 11.6.0). Leave empty to auto-detect from the packageManager field in package.json.                                                                                                                           | No       |                             |
| `registry-url`            | URL of the npm registry (e.g. https://npm.pkg.github.com/)                                                                                                                                                                                                        | No       | https://npm.pkg.github.com/ |
| `npm-token`               | NPM token or GitHub PAT for registry authentication                                                                                                                                                                                                               | **Yes**  | —                           |
| `publish-command`         | Override the publish command. If empty, automatically determined from package-manager and publish-directory.                                                                                                                                                      | No       |                             |
| `publish-directory`       | Directory to publish from (e.g. dist/my-lib). Appended to the default publish command when no publish-command override is given.                                                                                                                                  | No       |                             |
| `publish-directories`     | Newline-separated directories to publish, one package each (for example several libraries of one workspace). Added to publish-directory; each directory gets the version and its own publish. publish-command runs once per directory with PUBLISH_DIRECTORY set. | No       |                             |
| `working-directory`       | Working directory containing the Node.js project                                                                                                                                                                                                                  | No       | .                           |
| `download-artifact`       | Whether to download the package artifact before publishing (set to true when running in a separate job)                                                                                                                                                           | No       | false                       |
| `artifact-name`           | Name of the artifact to download (only used when download-artifact is true)                                                                                                                                                                                       | No       | npm-package                 |
| `artifact-path`           | Subdirectory (relative to working-directory) the artifact was uploaded from. upload-artifact stores files relative to that directory, so the download restores them under the same prefix. Leave empty when the whole working directory was uploaded.             | No       |                             |
| `version`                 | Version to set in package.json before publishing (e.g. from GitVersion). Applied after artifact download so it works with both local and artifact-based publishing.                                                                                               | No       |                             |
<!-- /action-docs:inputs -->

---

## Docker Actions

### `docker/lint`

Lints a Dockerfile using [hadolint](https://github.com/hadolint/hadolint). Includes checkout.

**Usage:**

```yaml
- uses: GravionLabs/ci/docker/lint@v1
  with:
    dockerfile: Dockerfile
```

<!-- action-docs:inputs source="docker/lint/action.yml" -->
| Name              | Description                                                 | Required | Default    |
|-------------------|-------------------------------------------------------------|----------|------------|
| `dockerfile`      | Path to the Dockerfile to lint                              | No       | Dockerfile |
| `hadolint-config` | Path to a hadolint configuration file (e.g. .hadolint.yaml) | No       |            |
<!-- /action-docs:inputs -->

---

### `docker/build`

Builds a multi-architecture Docker image (ARM64 + AMD64) without pushing. Validates the build succeeds. Includes checkout.

**Usage:**

```yaml
- uses: GravionLabs/ci/docker/build@v1
  with:
    image-name: ghcr.io/org/myapp
```

<!-- action-docs:inputs source="docker/build/action.yml" -->
| Name         | Description                                                         | Required | Default                 |
|--------------|---------------------------------------------------------------------|----------|-------------------------|
| `image-name` | Image name used for labelling (e.g. ghcr.io/org/myapp or org/myapp) | **Yes**  | —                       |
| `dockerfile` | Path to the Dockerfile                                              | No       | Dockerfile              |
| `context`    | Docker build context path                                           | No       | .                       |
| `platforms`  | Comma-separated target platforms (e.g. linux/amd64,linux/arm64)     | No       | linux/amd64,linux/arm64 |
| `build-args` | Newline-separated list of build arguments (KEY=VALUE)               | No       |                         |
<!-- /action-docs:inputs -->

---

### `docker/publish`

Builds and pushes a multi-arch Docker image to a container registry with version tags.
**Does not perform a checkout** — run `docker/build` (or `actions/checkout`) in the same job first.

**Tag strategy:**
- **Always:** `{registry}/{image-name}:{docker-version}` (e.g. `ghcr.io/org/app:1.2.3-abc1234`)
- **On main branch only:** `latest`, `{major}`, `{major}.{minor}`, `{major}.{minor}.{patch}`

**Usage:**

```yaml
- uses: GravionLabs/ci/docker/publish@v1
  with:
    image-name: org/myapp
    registry-username: ${{ github.actor }}
    registry-token: ${{ secrets.GITHUB_TOKEN }}
    docker-version: ${{ steps.version.outputs.docker-version }}
    major: ${{ steps.version.outputs.major }}
    minor: ${{ steps.version.outputs.minor }}
    patch: ${{ steps.version.outputs.patch }}
```

<!-- action-docs:inputs source="docker/publish/action.yml" -->
| Name                | Description                                                                                                               | Required | Default                 |
|---------------------|---------------------------------------------------------------------------------------------------------------------------|----------|-------------------------|
| `image-name`        | Image name without registry prefix (e.g. org/myapp or myapp)                                                              | **Yes**  | —                       |
| `registry`          | Container registry hostname (e.g. ghcr.io, docker.io)                                                                     | No       | ghcr.io                 |
| `registry-username` | Username for authenticating to the registry                                                                               | **Yes**  | —                       |
| `registry-token`    | Token or password for authenticating to the registry                                                                      | **Yes**  | —                       |
| `dockerfile`        | Path to the Dockerfile                                                                                                    | No       | Dockerfile              |
| `context`           | Docker build context path                                                                                                 | No       | .                       |
| `platforms`         | Comma-separated target platforms (e.g. linux/amd64,linux/arm64)                                                           | No       | linux/amd64,linux/arm64 |
| `build-args`        | Newline-separated list of build arguments (KEY=VALUE)                                                                     | No       |                         |
| `docker-version`    | Full Docker version tag including commit hash (e.g. 1.2.3-alpha.4-abc1234) — from determine-version docker-version output | **Yes**  | —                       |
| `major`             | Major version number (e.g. 1) — from determine-version major output                                                       | **Yes**  | —                       |
| `minor`             | Minor version number (e.g. 2) — from determine-version minor output                                                       | **Yes**  | —                       |
| `patch`             | Patch version number (e.g. 3) — from determine-version patch output                                                       | **Yes**  | —                       |
| `main-branch`       | Name of the main branch; semantic version tags are only published from this branch                                        | No       | main                    |
<!-- /action-docs:inputs -->

---

## Reusable Workflows

For a repository that replaces an inline workflow see the [migration guide](docs/migration-guide.md). The release jobs of the `*-package.yml` workflows (and `publish` of `tauri-app.yml`) request `contents: write`, `issues: write` and `pull-requests: read`; the calling job must grant them, or the run fails at startup.

### `nuget-package.yml`

A complete NuGet CI/CD pipeline: determine version → build → test → pack → verify → publish (on `main` only).

**Jobs:**

```
determine-version  →  build-test-pack (→ verify, if verify-package-files set)  →  publish (main only, environment: nuget-publish)
```

**Usage:**

```yaml
# .github/workflows/ci.yml
name: CI

on:
  push:
    branches: [main]
  pull_request:

jobs:
  ci:
    uses: GravionLabs/ci/.github/workflows/nuget-package.yml@v1
    with:
      dotnet-project: 'MyLib.sln'
      test-project: 'test/**/*.Test.csproj'
      gitversion-config-file: GitVersion.yml
      publish-feed-url: https://nuget.pkg.github.com/GravionLabs/index.json
      verify-package-files: |
        lib/net8.0/MyLib.dll
        lib/net10.0/MyLib.dll
        README.md
    secrets:
      publish-api-key: ${{ secrets.GITHUB_TOKEN }}
```

**Inputs**

| Name                     | Description                                                   | Required | Default        |
|--------------------------|---------------------------------------------------------------|----------|----------------|
| `dotnet-version`         | .NET SDK version                                              | No       | `10.x`         |
| `dotnet-project`         | Path to a .NET project (.csproj) or solution (.sln/.slnx)    | No       | `**/*.{sln,slnx}` |
| `test-project`          | Path or glob for the test projects to run                     | No       | `test/**/*.Test.csproj`  |
| `configuration`          | Build configuration                                           | No       | `Release`      |
| `gitversion-config-file` | Path to `GitVersion.yml`                                      | No       | `''`           |
| `feed-url`               | Private restore feed URL                                      | No       | `''`           |
| `feed-name`              | Private restore feed name                                     | No       | `private-feed` |
| `feed-username`          | Private restore feed username                                 | No       | `''`           |
| `publish-feed-url`       | Target publish feed URL                                       | **Yes**  | —              |
| `nuget-config`           | Path to `nuget.config`                                        | No       | `''`           |
| `verbosity`              | Verbosity level                                               | No       | `minimal`      |
| `coverage-format`        | Coverage report format                                        | No       | `cobertura`    |
| `force-publish`          | Publish regardless of branch (for pre-release from branches)  | No       | `false`        |
| `verify-package-files`   | Newline-separated paths to verify inside the `.nupkg`         | No       | `''`           |

**Secrets**

| Name              | Description                        | Required |
|-------------------|------------------------------------|----------|
| `feed-token`      | Token for the private restore feed | No       |
| `publish-api-key` | Token for the publish feed         | **Yes**  |
| `CI_APP_ID` / `CI_APP_PRIVATE_KEY` | GitHub App `GravionLabs CI` (see above): its token pushes the changelog commit of `update-changelog`; the app must be a ruleset bypass actor |
| `GH_PAT` | Deprecated and ignored (the fallback was removed, #245): still accepted so a caller that passes it does not fail; use `CI_APP_ID`/`CI_APP_PRIVATE_KEY` | No |

> The `publish` job uses `environment: nuget-publish`. Configure this environment in GitHub repository settings to add approval gates or deployment protection rules.

---

### `python-package.yml`

A complete Python CI/CD pipeline: determine version → build → test → publish (on `main` only).
Supports PyPI Trusted Publishing by default; pass `publish-feed-url` + `publish-api-key` for private feeds.

**Jobs:**

```
determine-version  →  build-test  →  publish (main only, environment: pypi-publish)
```

**Usage:**

```yaml
# .github/workflows/ci.yml
name: CI

on:
  push:
    branches: [main]
  pull_request:

jobs:
  ci:
    uses: GravionLabs/ci/.github/workflows/python-package.yml@v1
    with:
      working-directory: 'src/mypackage'
    permissions:
      id-token: write  # for PyPI Trusted Publishing
```

**Inputs**

| Name                     | Description                              | Required | Default     |
|--------------------------|------------------------------------------|----------|-------------|
| `python-version`         | Python version to use                    | No       | `3.14`      |
| `uv-version`             | uv version to pin; omit for latest       | No       | `''`        |
| `working-directory`      | Directory containing `pyproject.toml`    | No       | `.`         |
| `gitversion-config-file` | Path to `GitVersion.yml`                 | No       | `''`        |
| `pytest-args`            | Additional pytest arguments              | No       | `''`        |
| `coverage-report`        | Coverage report format                   | No       | `xml`       |
| `publish-feed-url`       | Target feed URL; empty = PyPI            | No       | `''`        |

**Secrets**

| Name                 | Description                                             | Required |
|----------------------|---------------------------------------------------------|----------|
| `publish-api-key`    | API token for private feeds; omit for PyPI Trusted Publishing | No |
| `CI_APP_ID` / `CI_APP_PRIVATE_KEY` | GitHub App `GravionLabs CI` (see above): its token pushes the changelog commit of `update-changelog`; the app must be a ruleset bypass actor |
| `GH_PAT` | Deprecated and ignored (the fallback was removed, #245): still accepted so a caller that passes it does not fail; use `CI_APP_ID`/`CI_APP_PRIVATE_KEY` | No |

> The `publish` job uses `environment: pypi-publish`. Configure this environment in GitHub repository settings to add approval gates or deployment protection rules.

---

### `docker-package.yml`

A complete Docker CI/CD pipeline: determine version → lint Dockerfile → build multi-arch image → publish with version tags → create GitHub release (on `main` only).

**Jobs:**
- `determine-version` and `lint` run in parallel for fast feedback
- `build-publish` builds for `linux/amd64` and `linux/arm64` and pushes to the registry
- `release` creates a GitHub Release (on `main` only)

**Tag strategy on `main`:** `latest`, `{major}`, `{major}.{minor}`, `{major}.{minor}.{patch}`, `{docker-version}`  
**Tag strategy on other branches:** `{docker-version}` only (e.g. `1.2.3-alpha.4-abc1234`)

**Usage:**

```yaml
# .github/workflows/docker.yml
on:
  push:
    branches: [main]
  pull_request:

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

| Input                   | Required | Default                    | Description                                              |
|-------------------------|----------|----------------------------|----------------------------------------------------------|
| `image-name`            | **Yes**  | —                          | Image name without registry (e.g. `org/myapp`)           |
| `registry`              | No       | `ghcr.io`                  | Container registry hostname                              |
| `dockerfile`            | No       | `Dockerfile`               | Path to the Dockerfile                                   |
| `context`               | No       | `.`                        | Docker build context path                                |
| `platforms`             | No       | `linux/amd64,linux/arm64`  | Comma-separated target platforms                         |
| `build-args`            | No       | `""`                       | Newline-separated build arguments (KEY=VALUE)            |
| `gitversion-config-file`| No       | `""`                       | Path to `GitVersion.yml`                                 |
| `main-branch`           | No       | `main`                     | Branch from which full version tags are published        |
| `force-publish`         | No       | `false`                    | Publish regardless of branch                             |
| `changelog-file`        | No       | `CHANGELOG.md`             | Path to changelog for release notes                      |
| `release-tag-prefix`    | No       | `v`                        | Git tag prefix (e.g. `v` → `v1.2.3`)                    |
| `recreate-branch`       | No       | `""`                       | Branch (e.g. `release/next`) recreated from the released commit when missing; an existing branch is never moved |

| Secret              | Required | Description                                          |
|---------------------|----------|------------------------------------------------------|
| `registry-username` | **Yes**  | Username for the container registry                  |
| `registry-token`    | **Yes**  | Token for the container registry (e.g. `GITHUB_TOKEN` for GHCR) |
| `CI_APP_ID` / `CI_APP_PRIVATE_KEY` | No | GitHub App `GravionLabs CI` (see above); its token pushes the changelog commit of `update-changelog` |
| `GH_PAT` | Deprecated and ignored (the fallback was removed, #245): still accepted so a caller that passes it does not fail; use `CI_APP_ID`/`CI_APP_PRIVATE_KEY` | No |

### GitHub App `GravionLabs CI` (CI token)

The CI automation runs as a GitHub App instead of the user PAT `GH_PAT`: an installation token has its own rate limit, so CI no longer competes with local agents for the 5000 GraphQL points per hour of one user. The reusable workflows (`nuget-package.yml`, `python-package.yml`, `docker-package.yml`, `tauri-app.yml`, `release-branch.yml`, `dependabot-alert-issues.yml`) and `ci.yml` mint the token with the SHA-pinned `actions/create-github-app-token` when both secrets are set, and pass it where `GH_PAT` was used (release PR, changelog commit). The `GH_PAT` fallback was removed (#245): without the app, a step that needs it (release PR, changelog commit, `recreate-branch`) fails with an error naming the two secrets instead of silently using `github.token`; the secret `GH_PAT` is still accepted, and ignored, so a caller that passes it does not fail.

| Secret | Description |
|---|---|
| `CI_APP_ID` | ID of the GitHub App (the numeric App ID, passed as `app-id`) |
| `CI_APP_PRIVATE_KEY` | Private key (PEM, whole file) of the app |

Setup (maintainer, once):

1. Create the app `GravionLabs CI` (Settings > Developer settings > GitHub Apps) with the repository permissions Contents (write), Issues (write), Pull requests (write), Workflows (write, Renovate updates workflow files), Checks (read), Commit statuses (write, Renovate sets `renovate/stability-days` and `renovate/artifacts` on its branch), Dependabot alerts (read, Renovate's `vulnerabilityAlerts` and [`dependabot-alert-issues.yml`](#dependabot-alert-issuesyml)), Metadata (read). A permission added later takes effect only after the owner accepts it on the installation. No webhook. Projects permissions do not help: an app cannot access a project owned by a user (see below).
2. Generate a private key, install the app on all GravionLabs repositories.
3. Store `CI_APP_ID` and `CI_APP_PRIVATE_KEY` as organization or per repository secrets (a caller without `secrets: inherit` passes both: `CI_APP_ID: ${{ secrets.CI_APP_ID }}`).
4. Add the app as bypass actor to the rulesets `main` (changelog commit on the default branch requires a pull request) and, where release PRs are created, as needed.
5. Delete the secret `GH_PAT` and revoke the PAT once every repository runs on the app (the workflows no longer read it; `issues.yml` still takes it as the fallback of `PROJECT_TOKEN`).

Project steps keep a classic PAT: project 17 belongs to the user `GravionLabs`, and a GitHub App cannot access user-owned projects (only organization projects; moving to an organization is GravionLabs/ci#128). `PROJECT_TOKEN` is therefore used for `add-to-project`, the Needs sync and the project Status. The Needs sync and the project Status read and write through the REST `projectsV2` endpoints (`GET /users|orgs/<owner>/projectsV2/<n>/fields` and `/items?fields[]=<id>&q=repo:<o/r>`, `PATCH .../items/<id>`) plus the REST issue endpoints (`sub_issues`, `dependencies/blocked_by`, `dependencies/blocking`, `pulls`), so they draw on the REST budget only and make no GraphQL call. What stays on GraphQL: `actions/add-to-project` (external action) and the field/option/view administration of `Set-ProjectStandard.ps1` (no REST update endpoint for single-select options; not part of the CI steps).

Renovate (`renovate.yml`) runs as the app, not as the PAT: it has its own rate limit, its pull requests are authored by the bot (the maintainer can approve them) and, unlike with the `GITHUB_TOKEN`, they trigger the PR checks. Its token also asks for Dependabot alerts (read), or `vulnerabilityAlerts` never fires and every run warns "Cannot access vulnerability alerts" (#365). It needs the Workflows permission and Commit statuses (write): Renovate sets the
`renovate/stability-days` status (`minimumReleaseAge` of the preset) and, on a failed lockfile update, `renovate/artifacts`
on its branch right after the push. Renovate turns every error of that call into `"result": "repository-changed"`: it
pushes the branch, aborts the run and opens no pull request, while the workflow stays green (#358). The step
[`renovate/check-result`](#renovatecheck-result) fails such a run. Dependabot alerts (read) removes the warning
`Cannot access vulnerability alerts`.

### `issues.yml`

Reusable workflow for issue and pull request events, independent jobs:

- **`add-to-project`** adds new issues and pull requests (`issues` opened, reopened, transferred; `pull_request` opened, reopened) to a project with the SHA-pinned `actions/add-to-project`. Off when `project-url` is empty.
- **`conventions`** runs [`issues/conventions`](#issuesconventions) on open issues (`issues` opened, edited, labeled, unlabeled, reopened, milestoned, demilestoned).
- **`reopen-status`** (`issues` reopened, needs `project-url`) runs [`project/reopen-status`](#projectreopen-status): a reopened issue whose project `Status` is `Done` gets `Todo`, so the project workflow "Auto-close issue" does not close it again. Independent of the other jobs; an issue outside the project or a missing token never fails the run.
- **`needs`** (opt-in, input `needs: true`, requires `project-url`) keeps the project field `Needs` current with [`project/needs`](#projectneeds). Event mode: `issues` labeled, unlabeled, closed, reopened, milestoned, demilestoned and `pull_request` opened, closed, ready_for_review (the issue is taken from the head branch); with `mode: full` or on `schedule` / `workflow_dispatch` it syncs every item of the calling repository, with `mode: project` every item of the project, any repository. Per-issue concurrency group, newer runs cancel older ones; `permissions: {}`; never checks out the caller or PR code.

**Usage:**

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

This repository calls it from `.github/workflows/issue-events.yml` (workflow "Issue events", formerly `add-to-project.yml`). The extra event types `closed` and `ready_for_review` only matter to the `needs` job; the other jobs ignore them.

**Central nightly sync** (repairs missed events, e.g. a cancelled run): one run per night syncs every item of the project across all repositories (mode `project`). Other repositories of the project need no `project-needs.yml`, only the event caller above. This repository's copy is `.github/workflows/project-needs.yml`; run it in one repository per project:

```yaml
name: Project needs
on:
  schedule:
    - cron: '17 3 * * *'   # off the full hour
  workflow_dispatch:
permissions: {}
jobs:
  needs:
    permissions:
      issues: write   # GitHub validates the permissions of every job of issues.yml at startup
    uses: GravionLabs/ci/.github/workflows/issues.yml@v1
    with:
      project-url: https://github.com/users/<owner>/projects/<n>
      needs: true
      mode: project
    secrets:
      PROJECT_TOKEN: ${{ secrets.PROJECT_TOKEN }}
```

**Inputs**

| Input               | Required | Default                    | Description                                                                                                  |
|---------------------|----------|----------------------------|--------------------------------------------------------------------------------------------------------------|
| `project-url`       | No       | `""`                       | Project URL (`https://github.com/users/<owner>/projects/<n>`); empty disables `add-to-project`               |
| `required-sections` | No       | `{}`                       | JSON map of level label to required headings, e.g. `{"pbi":["Acceptance criteria"],"task":["Files","Done when"]}`; `{}` disables the section check |
| `levels`            | No       | `epic,feature,pbi,task,bug` | Comma-separated level labels in precedence order                                                             |
| `needs`             | No       | `false`                    | Run the `needs` job (requires `project-url`)                                                                 |
| `mode`              | No       | `event`                    | `needs` job: `event` (sync the issue of the event), `full` (every item of the calling repository) or `project` (every item of the project, any repository) |

**Secrets**

| Secret          | Required | Description                                                                                                   |
|-----------------|----------|---------------------------------------------------------------------------------------------------------------|
| `GH_PAT`        | No       | Deprecated, use `PROJECT_TOKEN`: fallback of `PROJECT_TOKEN` |
| `PROJECT_TOKEN` | No       | Classic PAT with the scope `project`, plus `repo` for a private repository, for `add-to-project` and the `needs` job; `PROJECT_TOKEN \|\| GH_PAT` is used |

**Token notes**

- `PROJECT_TOKEN` (for `add-to-project`, else `GH_PAT`) must be a classic PAT with the scopes `project` and `repo`: neither the `GITHUB_TOKEN` nor a GitHub App can write to a user-owned project. Without it the job logs one warning and stays green.
- `needs` uses `secrets.PROJECT_TOKEN || secrets.GH_PAT`: a classic PAT with scope `project`, plus `repo` for a private repository (fine-grained tokens cannot access user-owned projects). No token = one warning, job green. `cancel-in-progress` is on, so a `merged` label event can be cancelled by the next event on the same issue; the central nightly sync repairs it.
- `conventions` writes with the `GITHUB_TOKEN`, so its own edits (title, label, comment) trigger no rerun. The calling job must grant `issues: write`; the workflow requests no more.
- Callers trigger on `pull_request`: GitHub blocks `pull_request_target` in public repositories by default since 2026-12-02 ([default policy](https://docs.github.com/en/actions/reference/security/securely-using-pull_request_target#default-policy-for-pull_request_target)). Fork and Dependabot PRs get no secret there and are skipped with the token warning; same-repository PRs (including Renovate) are handled. `pull_request_target` is still accepted for a repository whose Actions policy allows it. No job checks out PR code and titles and bodies are only read through the API, never through `${{ }}` expressions.
- Tests: `bash tests/issues-workflow.test.sh` (workflow invariants), `bash tests/project-needs.test.sh` (`project/needs`) and `node --test "issues/conventions/*.test.mjs"`; the `actionlint` job of `ci.yml` lints all workflows.

---

### `release-branch.yml`

Reusable workflow for pushes to a release branch. One job, three steps in order; it has no triggers of its own, the caller triggers it on `push` to `release/**`:

1. `versioning/release-pr` keeps the PR `release: <x.y>` (`release: next` for `release/next`) from the release branch to the default branch open and current (not while the branch changes no file against the base). With auto-merge on (input `auto-merge: true`, or the variable `RELEASE_AUTO_MERGE` of the caller's organization or repository set to `true`) it enables GitHub auto-merge with a merge commit, so the PR merges once its required checks pass; the CI app token then gets `contents: write`. The repository must allow auto-merge (Settings, General); without it, or when the app may not merge (a release that changes `.github/workflows/` needs the app's `workflows` permission), the run warns and the PR waits for a person.
2. `versioning/close-merged-issues` closes the open issues merged into the branch (it replaces `mark-merged-issues`, which labelled them) and sets the release milestone (the lowest open `M<nnn>`, else the lowest open `x.y.z`) on every closed PBI and Bug without an open one; features, epics, objectives and `release-test` issues stay unchanged ([rules](#versioningclose-merged-issues)). Its output `closed` holds the issues closed in the run. The inputs `label` and `project-status` stay for one major as no-ops: a caller that passes them gets a deprecation warning, not a failure.
3. [`project/needs`](#projectneeds) syncs the project field `Needs` of exactly those issues (input `issues`), with parents and dependents. Skipped when `project-url` is empty or nothing was closed; on a dry run it only prints that it would sync (a dry run closes nothing). Only issues closed in the run are synced: a failed sync is not retried by a rerun, because those issues are then already closed.

A reverted PR: its issues stay closed; reopen them by hand.

This repository calls the workflow itself by its local path: `.github/workflows/release-branch-caller.yml` (push to `release/**`, plus `workflow_dispatch` with `dry-run`).

**One-time run (`workflow_dispatch`):** the caller workflow can also trigger on `workflow_dispatch` with a boolean input `dry-run` that it passes on, so each repository can close today's issues that already carry `merged` without a new push:

```sh
gh workflow run release-branch.yml --ref release/next -f dry-run=true   # prints what would be closed
gh workflow run release-branch.yml --ref release/next                   # closes them
```

```yaml
on:
  push:
    branches: ['release/**']
  workflow_dispatch:
    inputs:
      dry-run:
        type: boolean
        default: false
# ... and in the job: with: { dry-run: "${{ inputs.dry-run || false }}" }
```

No checkout; `permissions: {}` at the top, the job requests `contents: read`, `issues: write`, `pull-requests: write`, which the calling job must grant.

**Usage:**

```yaml
on:
  push:
    branches: ['release/**']
permissions: {}
jobs:
  release-branch:
    permissions:
      contents: read
      issues: write
      pull-requests: write
    uses: GravionLabs/ci/.github/workflows/release-branch.yml@v1
    with:
      project-url: https://github.com/users/<owner>/projects/<n>
    secrets: inherit
```

**Inputs**

| Input            | Required | Default       | Description                                                                                              |
|------------------|----------|---------------|----------------------------------------------------------------------------------------------------------|
| `release-branch` | No       | `""`          | Release branch, e.g. `release/next`; empty = the triggering ref                                          |
| `base`           | No       | `""`          | Base branch of the release PR; empty = the repository default branch                                     |
| `label`          | No       | `""`          | Deprecated no-op (warning when set), removed in the next major                                           |
| `project-status` | No       | `""`          | Deprecated no-op (warning when set), removed in the next major                                           |
| `project-url`    | No       | `""`          | Project URL for the Needs sync of the closed issues; empty disables the sync                           |
| `require-pat`    | No       | `false`       | Deprecated no-op: the workflow always fails without the app secrets                                              |
| `dry-run`        | No       | `false`       | Print what would change without changing anything                                                        |

**Secrets**

| Secret          | Required | Description                                                                                                  |
|-----------------|----------|--------------------------------------------------------------------------------------------------------------|
| `CI_APP_ID`, `CI_APP_PRIVATE_KEY` | No | GitHub App `GravionLabs CI` (see above): its installation token creates the release PR, so the required checks run |
| `GH_PAT`        | No       | Deprecated and ignored (the fallback was removed, #245); accepted so a caller that passes it does not fail |
| `PROJECT_TOKEN` | No       | Classic PAT with the scope `project` (plus `repo` for a private repository) for project Status and Needs |

**Token requirements**

- A PR created with the `GITHUB_TOKEN` triggers no `pull_request` workflows, so its required checks never run and the PR stays blocked: pass the app secrets. Without them the job fails with an error (the `GH_PAT` fallback and the warning mode were removed, #245; `require-pat` is a no-op).
- The `GITHUB_TOKEN` cannot write to a user-owned project, and fine-grained tokens cannot access user-owned projects: Status and Needs need a classic PAT with the scope `project` (`PROJECT_TOKEN`). Without a project token the project steps warn and the job stays green.
- The secret names match `issues.yml`, so `secrets: inherit` works.
- The actions are referenced at `@v1`, the moving major tag (see "Pinning to a Specific Version").
- Tests: `bash tests/release-branch-workflow.test.sh`; the `actionlint` job of `ci.yml` lints the workflow.

---

### `node/ci`

Composite action that lints, builds, and tests a Node.js project with a single setup and dependency installation. Runs lint before build for fast failure.

**Usage:**

```yaml
- uses: GravionLabs/ci/node/ci@v1
  with:
    node-version: '26'
    working-directory: '.'
    package-manager: 'pnpm'
    run-lint: true
```

**Inputs**

| Name                | Description                                                    | Required | Default                        |
|---------------------|----------------------------------------------------------------|----------|--------------------------------|
| `node-version`      | Node.js version to use                                         | No       | `26`                           |
| `working-directory` | Working directory of the project                               | No       | `.`                            |
| `package-manager`   | Package manager to use (`npm`, `pnpm`, `yarn`)                 | No       | `npm`                          |
| `package-manager-version` | Package manager version (e.g. `11.6.0`). Empty = auto-detect from `packageManager` field | No       | `""`                           |
| `run-lint`          | Whether to run the lint step before build                      | No       | `true`                         |
| `lint-command`      | Override the lint command (empty = auto-detected)              | No       | `""`                           |
| `build-command`     | Override the build command (empty = auto-detected)             | No       | `""`                           |
| `run-tests`         | Whether to run the test suite                                  | No       | `true`                         |
| `test-command`      | Override the test command (empty = auto-detected)              | No       | `""`                           |
| `coverage-format`   | Coverage report format (`cobertura`, `lcov`)                   | No       | `cobertura`                    |
| `upload-results`    | Upload test results and coverage artifacts                     | No       | `true`                         |
| `publish-results`   | Publish test results as a Check Run and coverage summary       | No       | `true`                         |

---

## Pages Actions

### `pages.yml`

Builds an [Astro Starlight](https://starlight.astro.build/) or VitePress site and deploys it to GitHub Pages; a repository needs only a short caller. Call it from a workflow on `push` (`main`), `pull_request` and `workflow_dispatch`. Pull requests and manual runs build as a dry run (site tests, dead links, no upload); a push to `main` with `deploy: true` uploads the output folder and deploys (environment `github-pages`).

- **Framework detection:** an `astro.config.mjs`, `.mts`, `.ts` or `.js` in `site-path` makes the output folder `<site-path>/dist` (Astro); without one it is `<site-path>/.vitepress/dist` (VitePress).
- **Build:** the Node version comes from `.nvmrc`; install uses the lockfile (`npm ci` or `pnpm install --frozen-lockfile` in `site-path`; the lockfile and, for pnpm, the `packageManager` field come from `site-path`, else from the repository root when the site is a workspace member), then `pre-build` at the repository root, then `test`, then `build`. Dead links fail the build.
- **`SITE_BASE`:** every step of the build runs with `SITE_BASE=/<repository>/`, the path of `https://<owner>.github.io/<repository>/`. The site reads it for its base path.
- **Concurrency:** runs that deploy queue behind each other and are never cancelled; any other run (pull request, build only, other branch) replaces the earlier run of its ref.

| Input | Required | Default | Description |
|---|---|---|---|
| `site-path` | No | `site` | Directory of the site, relative to the repository root; its lockfile, else the one at the root (workspace) |
| `package-manager` | No | `npm` | `npm` or `pnpm`; any other value fails |
| `pre-build` | No | `""` | Shell command run at the repository root after the install, before tests and build |
| `deploy` | No | `true` | Deploy on a push to `main`; `false` builds only |

The calling job grants `contents: read`, `pages: write` and `id-token: write`. Settings -> Pages -> Source must be "GitHub Actions".

**Astro convention:** `astro.config.mjs` takes its `base` from `SITE_BASE`, so the same config builds for GitHub Pages and locally (unset: the root):

```js
import { defineConfig } from 'astro/config';
import starlight from '@astrojs/starlight';

export default defineConfig({
  base: process.env.SITE_BASE,
  integrations: [starlight({ title: 'My project' })],
});
```

Caller for a Starlight site in `site/`:

```yaml
name: Pages
on:
  push:
    branches: [main]
  pull_request:
    paths: ['site/**', '.github/workflows/pages.yml']
  workflow_dispatch:
permissions:
  contents: read
  pages: write
  id-token: write
jobs:
  pages:
    uses: GravionLabs/ci/.github/workflows/pages.yml@v1
    with:
      site-path: site
      deploy: ${{ vars.DEPLOY_PAGES == 'true' }}
```

### `vitepress-pages.yml`

> **Kept for existing callers.** New sites use [`pages.yml`](#pagesyml), which builds VitePress sites too; `vitepress-pages.yml` stays so existing callers keep working.

Builds a VitePress site and deploys it to GitHub Pages; a repository needs only a short caller. Pull requests and manual runs build as a dry run (site tests, dead links, no upload); a push to `main` with `deploy: true` uploads `<site-path>/.vitepress/dist` and deploys (environment `github-pages`). The Node version comes from `.nvmrc`; install uses the lockfile (`npm ci` or `pnpm install --frozen-lockfile` in `site-path`; the lockfile and, for pnpm, the `packageManager` field come from `site-path`, else from the repository root when the site is a workspace member), then `test`, then `build` with `SITE_BASE=/<repository>/`. A pull request replaces its own run, deployments queue.

| Input | Required | Default | Description |
|---|---|---|---|
| `site-path` | No | `site` | Directory of the VitePress site |
| `package-manager` | No | `npm` | `npm` or `pnpm` |
| `pre-build` | No | `""` | Shell command at the repository root after the install |
| `deploy` | No | `true` | `false` builds only, also on `main` |

```yaml
name: Pages
on:
  push:
    branches: [main]
  pull_request:
    paths: ['site/**', '.github/workflows/pages.yml']
  workflow_dispatch:
permissions:
  contents: read
  pages: write
  id-token: write
jobs:
  pages:
    uses: GravionLabs/ci/.github/workflows/vitepress-pages.yml@v1
    with:
      deploy: ${{ vars.DEPLOY_PAGES == 'true' }}
```

Settings -> Pages -> Source must be "GitHub Actions". Test: `bash tests/vitepress-pages-workflow.test.sh`.

---

### `pages/deploy`

> **Deprecated:** use the reusable workflow [`vitepress-pages.yml`](#vitepress-pagesyml). This action and `deploy-pages.yml` are removed in the next major.

Builds a [MkDocs Material](https://squidfunk.github.io/mkdocs-material/) site and uploads it as a GitHub Pages artifact.
**Does not perform a checkout** — the caller is responsible for checking out the repository first.

**Usage:**

```yaml
- uses: actions/checkout@v4
- uses: GravionLabs/ci/pages/deploy@v1
  with:
    mkdocs-config-file: mkdocs.yml
```

<!-- action-docs:inputs source="pages/deploy/action.yml" -->
| Name                 | Description                                             | Required | Default    |
|----------------------|---------------------------------------------------------|----------|------------|
| `docs-path`          | Path to the docs directory (relative to workspace root) | No       | docs       |
| `mkdocs-config-file` | Path to the mkdocs.yml configuration file               | No       | mkdocs.yml |
| `python-version`     | Python version to use for building the docs             | No       | 3.12       |
<!-- /action-docs:inputs -->

---

### `pages/docfx`

Builds a [DocFX](https://dotnet.github.io/docfx/) site from a .NET solution (including XML doc generation) and uploads it as a GitHub Pages artifact.
**Does not perform a checkout** — the caller is responsible for checking out the repository first.

**Usage:**

```yaml
- uses: actions/checkout@v4
- uses: GravionLabs/ci/pages/docfx@v1
  with:
    solution: MyLib.slnx
```

**Full example (Pages job):**

```yaml
pages:
  runs-on: ubuntu-latest
  permissions:
    contents: read
    pages: write
    id-token: write
  environment:
    name: github-pages
    url: ${{ steps.deploy.outputs.page_url }}
  steps:
    - uses: actions/checkout@v4
    - uses: GravionLabs/ci/pages/docfx@v1
      with:
        solution: MyLib.slnx
    - uses: actions/deploy-pages@v4
      id: deploy
```

<!-- action-docs:inputs source="pages/docfx/action.yml" -->
| Name             | Description                                                                          | Required | Default         |
|------------------|--------------------------------------------------------------------------------------|----------|-----------------|
| `dotnet-version` | .NET SDK version to install (e.g. 10.x)                                              | No       | 10.x            |
| `solution`       | Path or glob for the .NET solution or project file to build (for XML doc generation) | No       | **/*.{sln,slnx} |
| `docfx-json`     | Path to the docfx.json configuration file                                            | No       | docfx.json      |
| `site-output`    | Directory where DocFX writes the generated site (must match dest in docfx.json)      | No       | _site           |
<!-- /action-docs:inputs -->

---


## `scripts/Set-RepoRulesets.ps1`

Requires the check of the reusable workflow `pr-checks.yml` in every repository: it adds the context to the `required_status_checks` rule of the existing rulesets `main` (default branch) and `release` (`release/**`), creating the rule, or the ruleset, when missing. An existing ruleset without a `pull_request` rule (`main` or `release`) gets it, so the check applies to PRs. The `pull_request` rule also gets `allowed_merge_methods`: `["merge"]` for `main` (Conventional Commits stay visible to GitVersion and git-cliff), `["merge", "squash"]` for `release`; an existing ruleset is updated when they differ. Other rules, parameters and bypass actors stay; the `required_reviewers` and `require_extra_approval_for_unattributed_changes` parameters are not sent back (the API answers HTTP 422; omitting the flag leaves its default `true`). Only a non-empty `required_reviewers` blocks a ruleset: it is skipped completely (no merge methods and no `PR checks` context), with a warning saying so and exit 1.

```powershell
pwsh scripts/Set-RepoRulesets.ps1 -Repo ci,py-common                # dry run: prints the plan per repository
pwsh scripts/Set-RepoRulesets.ps1 -All -Replace ready -Apply       # every repository; removes the superseded check `ready`
```

| Parameter | Description |
|---|---|
| `-Repo` | Repository names (`name` or `owner/name`) |
| `-All` | Every non-archived repository of `-Owner` (default `GravionLabs`) |
| `-Context` | Required check context, default `PR checks`. GitHub names the check of a reusable-workflow job `<caller job id> / <job name>`; the callers use the job id `pr-checks`, so the check list shows `pr-checks / PR checks`: pass `-Context 'pr-checks / PR checks'` when that is the name that appears |
| `-Replace` | Contexts removed in the same update (e.g. `ready`) |
| `-Apply` | Write the changes; without it the script is a dry run and makes no write call |

- Skipped with a warning: a repository without a caller of `GravionLabs/ci/.github/workflows/pr-checks.yml` under `.github/workflows` (a required check that never runs would block every PR); archived repositories are skipped.
- Token: `gh` with a classic PAT with scope `repo` (administration of the repository, needed to write rulesets) or a fine-grained token with `Administration: write`.
- Rollback: delete the ruleset (the dry run prints the id of each ruleset it would change; Settings > Rules > Rulesets, or `gh api -X DELETE repos/<owner>/<repo>/rulesets/<id>`) and recreate it from the dry run output without the check.
- Tests: `npm test` (`tests/project/set-repo-rulesets.test.ts`, stubbed `gh`, needs pwsh).


## `scripts/Set-RepoSecurity.ps1`

Sets and checks the security and squash commit settings of the project standard (`docs/project-standard.md`, "Repository security settings") per repository, through `gh api`:

| Repositories | Setting |
|---|---|
| all | Dependabot alerts; squash commit title = PR title and message = PR body (`squash_merge_commit_title=PR_TITLE`, `squash_merge_commit_message=PR_BODY`), so GitVersion and git-cliff read the Conventional Commit subject |
| public | secret scanning and push protection; private vulnerability reporting; approval of fork pull requests from all outside contributors; the tag ruleset `version tags` on `refs/tags/v*.*.*` (rules `deletion`, `update`, `non_fast_forward`, no bypass actor) |
| named with `-ImmutableReleases` | immutable releases |

A second run changes nothing. A private repository gets a `SKIP ... needs a public repository` line for each setting that needs a public one; archived repositories are skipped.

```powershell
pwsh scripts/Set-RepoSecurity.ps1 -All                                       # dry run: PLAN lines for what would change, OK lines for the rest
pwsh scripts/Set-RepoSecurity.ps1 -Repo ci -Apply                            # one repository
pwsh scripts/Set-RepoSecurity.ps1 -All -ImmutableReleases ci,skills,helix -Apply
```

| Parameter | Description |
|---|---|
| `-Repo` | Repository names (`name` or `owner/name`) |
| `-All` | Every non-archived repository of `-Owner` (default `GravionLabs`), private ones included; the account of the token must be `-Owner` |
| `-ImmutableReleases` | Repositories that get immutable releases. Off by default and never switched off by the script: a release workflow that uploads assets after it published the release breaks with it (`tauri-app.yml` uploads before it publishes) |
| `-Apply` | Write the changes; without it the script is a dry run and makes no write call |

- Not set here: "require actions to be pinned to a full-length commit SHA" (open decision of GravionLabs/ci#239).
- Token: `gh` with a classic PAT with scope `repo` or a fine-grained token with `Administration: write`.
- Rollback: switch the setting off (Settings > Code security, Settings > General) or delete the ruleset `version tags` (Settings > Rules); change the squash commit message under Settings > General > Pull Requests.
- Tests: `npm test` (`tests/project/set-repo-security.test.ts`, stubbed `gh`, needs pwsh).

## Releasing ci

- Work goes through PRs into the rolling `release/next` branch (CI checks run on those PRs). Hotfixes are the exception: `fix/<nr>-<slug>` from `main`, merged directly into `main`, then merge `main` back into `release/next`.
- `GitVersion.yml` sets only `branches: release: { regex: ^release/next$ }` (no `increment`): the version follows the Conventional Commits, on `release/next` and on `main` alike. `release/next` carries a pre-release version (GitVersion's default label, observed as `1.1.0-beta.1`, not configured here).
- Merging `release/next` into `main` releases the next version; the `release` job of `ci.yml` tags it (`v<x.y.z>`), publishes it and moves the major tag `v<major>` to it (`versioning/move-major-tag`). Every caller uses `@v1` (see "Pinning to a Specific Version"), never `@main` or a commit SHA. `v1` is protected by the ruleset `major tags`: only the CI app moves it, so the release job needs `CI_APP_ID` and `CI_APP_PRIVATE_KEY`.
- **Self-references follow the major tag.** Every `uses: GravionLabs/ci/...` inside this repository (reusable workflows, composite actions) is `@v<major>` of the next release, so a caller on `@v1` runs the actions of the same line. `tests/self-references.test.sh` fails on `@main`, a SHA or another major; a breaking change (`feat!:`) raises them to `@v2` in the same pull request. A caller pinned to an exact `@v1.x.y` still gets the nested actions of `@v1`.
- **The bump comes from Conventional Commits.** `ci.yml` runs `determine-version` with `conventional-commits: 'true'`: a `feat:` commit (squashed PR title) on `release/next` makes the merge into `main` a minor, `<type>!:` or a `BREAKING CHANGE:` footer a major, everything else a patch. No `+semver: minor` footer is needed; `+semver:` stays as an escape hatch. Without the rules a plain `--no-ff` merge is only a patch (GitVersion ignores the branch rule on `main`); `tests/determine-version.test.sh` asserts that, `tests/conventional-commits.test.sh` the Conventional Commit cases.
- Patch releases come only from hotfixes merged directly into `main` (for example `1.1.1`).

---

## Dependabot alert issues

Renovate opens a pull request for a known vulnerability, which mostly helps with direct dependencies. An alert for an indirect one with no fitting update gets an issue here.

### `dependabot-alert-issues.yml`

Reusable workflow that keeps one open issue per vulnerable package of the calling repository; the caller runs it daily.

- An open alert of a package without such an issue creates one: advisory (GHSA, CVE, summary), severity, vulnerable range, fixed version and manifest. Further alerts of the package create no second issue and do not change its text.
- Once no alert of the package is open (fixed, or dismissed by a person or a rule) the issue is closed with a comment.
- The issue gets no label, so neither `ready` nor `agent:auto`: the owner releases it.
- An issue closed by hand while an alert is still open is created again on the next run: dismiss the alert instead.
- The workflow recognizes its issue by the hidden first line of the body and by a bot as author.
- **In a public repository the issue makes the alert public.** Its text holds only what the advisory publishes, plus the manifest path.

**Permission of the GitHub App** `GravionLabs CI` (see [GitHub App](#github-app-gravionlabs-ci-ci-token)): the repository permissions **Dependabot alerts (read)** and **Issues (write)**, accepted on the installation. The token is limited to these two and to the calling repository; the `GITHUB_TOKEN` cannot read the alerts. Without the secrets or a permission, or with Dependabot alerts turned off in the repository, the run fails instead of reading this as "no alerts".

```yaml
# .github/workflows/dependabot-alert-issues.yml
name: Dependabot alert issues
on:
  schedule:
    - cron: '37 4 * * *'   # daily, off the full hour
  workflow_dispatch:
permissions: {}
jobs:
  alerts:
    uses: GravionLabs/ci/.github/workflows/dependabot-alert-issues.yml@v1
    secrets: inherit
```

| Input | Required | Default | Description |
|---|---|---|---|
| `app-environment` | No | `""` | GitHub environment of the calling repository that holds the two secrets; it must admit the default branch |

| Secret | Required | Description |
|---|---|---|
| `CI_APP_ID`, `CI_APP_PRIVATE_KEY` | Yes (from the caller or the environment) | GitHub App `GravionLabs CI` |

### `security/dependabot-issues`

The action behind the workflow, run with `actions/github-script`; nothing is checked out.

**Inputs**

<!-- action-docs:inputs source="security/dependabot-issues/action.yml" -->
| Name    | Description                                                                                                                  | Required | Default |
|---------|------------------------------------------------------------------------------------------------------------------------------|----------|---------|
| `token` | Installation token of a GitHub App with Dependabot alerts (read) and Issues (write); the GITHUB_TOKEN cannot read the alerts | **Yes**  | —       |
<!-- /action-docs:inputs -->

Tests: `node --test "tests/security/*.test.mjs"` (fake GitHub API), `bash tests/dependabot-alert-issues-workflow.test.sh`.

---

## Third-party Actions

Every action outside GravionLabs that a workflow or composite action of this repository uses is pinned to the commit
of a release tag, with the version as a comment (`actions/checkout@<sha> # v4.4.0`). A tag such as `@v4` can be moved
by the owner of the action; the next run of every caller would then execute the new code, in some jobs with signing
keys and release tokens. `tests/pinned-actions.test.sh` (job `actionlint` of `ci.yml`) fails on a tag, a branch or a
SHA without the full version comment. Renovate raises SHA and comment together (`helpers:pinGitHubActionDigests`).

---

## Renovate Preset

`default.json` is the shared Renovate preset: `extends: ['config:recommended', 'github>GravionLabs/ci']`. It holds a
release back for 7 days (`minimumReleaseAge`, `internalChecksFilter: 'strict'`), pins action digests (not those of
`GravionLabs/ci`, which stays at `@v1`) and exempts security fixes and own code (`GravionLabs/ci`, the helix packages, `agent-scripts`) from the age. It keeps at most two pull requests open at a time (`prConcurrentLimit`);
they target the default branch, so a repository without a release branch sets no `baseBranchPatterns`. A repository that
works on `release/next` also extends `release-next.json` (`github>GravionLabs/ci:release-next`, #326): its pull requests
target `release/next`, all non-major updates and security fixes come in one pull request, all majors in a second one (#365). A minor update of a dependency below 1.0 may break the build and goes with the majors (#406); its patch, pin and digest updates and its security fixes stay in the first. pnpm and npm have their own setting for installs
(`minimumReleaseAge: 10080` in `pnpm-workspace.yaml`, `min-release-age=7` in `.npmrc`). How a repository adopts it and
how a package is exempted: [docs/project-standard.md](docs/project-standard.md#dependency-updates-and-minimum-release-age). It keeps `typescript` below 6.1, the range Angular supports.

---

## Pinning to a Specific Version

> **Use the moving major tag `@v1`.** Every repository of GravionLabs does, also one with signing secrets or
> published packages. The `release` job moves `v1` to every 1.x release: fixes and features arrive without a pull
> request, a breaking change becomes `v2` and is taken over deliberately. Do not use `@main` (every merge reaches
> you, breaking or not) and do not pin a commit SHA. `v1` is protected by the ruleset `major tags`: only the CI app
> moves it. The shared Renovate preset keeps `GravionLabs/ci` out of `helpers:pinGitHubActionDigests`
> (`pinDigests: false`). Actions outside GravionLabs stay pinned to a commit SHA.

```yaml
# Recommended — follows latest v1.x.y patches and features, no breaking changes
uses: GravionLabs/ci/dotnet/build@v1

# Exact release — only to hold back a single release while it is being fixed; nested actions still follow @v1
uses: GravionLabs/ci/dotnet/build@v1.2.3
```

See [CHANGELOG.md](CHANGELOG.md) for what changed between versions.

---

## `wiki/sync`

Syncs `docs/**/*.md` and `README.md` to the GitHub Wiki. Automatically initializes the wiki on first run if no pages have been created yet.

File names are derived from the docs path: `docs/concepts/plugins.md` → `Concepts-Plugins.md`. `README.md` maps to `Home.md`.

> Requires **Wikis** to be enabled in the repository settings (Settings → General → Features → Wikis).

**Usage (via reusable workflow — recommended):**

```yaml
# .github/workflows/sync-wiki.yml
name: Sync Wiki

on:
  push:
    branches: [main]
    paths:
      - 'README.md'
      - 'docs/**/*.md'
  workflow_dispatch:

permissions:
  contents: write

jobs:
  sync-wiki:
    uses: GravionLabs/ci/.github/workflows/sync-wiki.yml@v1
    secrets: inherit
```

**Usage (composite action directly):**

```yaml
- uses: GravionLabs/ci/wiki/sync@v1
  with:
    token: ${{ secrets.GITHUB_TOKEN }}
    docs-path: docs          # optional, default: docs
    readme-path: README.md   # optional, default: README.md
```

**Inputs**

| Name          | Description                                                             | Required | Default              |
|---------------|-------------------------------------------------------------------------|----------|----------------------|
| `token`       | GitHub token with `contents: write` permission                          | Yes      |                      |
| `repository`  | Target repository (`owner/repo`). Defaults to the calling repository.   | No       | `github.repository`  |
| `docs-path`   | Path to the docs directory                                              | No       | `docs`               |
| `readme-path` | Path to the README file (maps to `Home.md` in the wiki)                 | No       | `README.md`          |



