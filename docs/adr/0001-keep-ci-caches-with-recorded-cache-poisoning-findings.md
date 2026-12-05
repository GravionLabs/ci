# 0001. Keep CI caches; record zizmor cache-poisoning findings

Status: Accepted

Date: 2026-12-05

## Context

zizmor reports `cache-poisoning` where a workflow restores a cache that a job of a release build may use: in poimen, `actions/setup-node` with `cache: pnpm` and the Cargo caches in `ci.yml`, which the release check of `main` also runs. A poisoned cache could reach a release build. `ci.yml` and `vitepress-pages.yml` of this repository use `cache: npm` and are not reported.

Two options were weighed:

- **A:** keep the caches and record the finding with its reason in `.github/zizmor.yml` of the affected repository.
- **B:** turn the caches off on pushes to `main` and on `workflow_call`, which makes the release check slower by about 2 to 5 minutes.

## Decision

Option A. The caches stay. Each finding that zizmor reports on a cache is recorded in `.github/zizmor.yml` of the repository that owns the workflow, with the reason:

- caches are scoped per branch, and a pull request cannot write the cache of `release/*` or `main`;
- the release check builds no artifact that is published.

Owner decision, 2026-12-05 (issue #315).

## Consequences

- The release check keeps its speed.
- The exception hides `cache-poisoning` for the named jobs only. Any new cache-poisoning finding stays visible.
- This repository reports no cache-poisoning finding today, so it records nothing in `.github/zizmor.yml`. A repository that starts to report one needs its own entry with this reason, or a change to option B in a new ADR.
- The rule that the caches are scoped per branch holds only while GitHub keeps branch-scoped cache access for pull requests. If that changes, this decision is revisited.
