# Releasing ci

- Hotfixes are the exception to `release/next`: `fix/<nr>-<slug>` from `main`, merged directly into `main`, then merge `main` back into `release/next`. Patch releases come only from those hotfixes (for example `1.1.1`).
- Merging `release/next` into `main` releases the next version (the `release` job of `ci.yml`).
- The squashed PR title decides the bump: `feat:` makes a minor, `<type>!:` or a `BREAKING CHANGE:` footer a major, everything else a patch.
- **A breaking footer must be the last paragraph of the commit body**: `determine-version` does not match a `BREAKING CHANGE:` mid-body (a squash body with `## Verification` or `Closes` after it).
