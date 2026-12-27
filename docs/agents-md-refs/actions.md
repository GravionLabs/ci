# Changing actions and workflows

Behavior and inputs: the action or workflow file and `README.md`.

## Inputs and names

- Tool-specific identifiers get a tool prefix (`dotnet-version`, `test-project`, `gitversion-config-file`).
- Generic flags do not (`configuration`, `verbosity`).
- Infrastructure params do not (`feed-url`, `feed-token`, `api-key`).
- Credential secrets: `publish-api-key` (not `api-token`).
- A new action input that callers should reach is also added to and passed through the reusable workflow.
- After changing action inputs or outputs run `python3 scripts/generate_docs.py`.
- A new action gets a README section with `<!-- action-docs:inputs source="..." -->` markers.

## Actions

- `dotnet-project` (solution or library) and `test-project` stay separate inputs.
- .NET steps after the build use `--no-build`.
- Python actions mirror the dotnet ones and use `uv`.
- A glob input in a bash `run:` step needs `shopt -s globstar nullglob`.

## Third-party actions

- Take the commit SHA of a pin from the release tag (`git ls-remote https://github.com/<owner>/<action> 'refs/tags/v<x.y.z>^{}'`, without `^{}` for a lightweight tag), never from elsewhere.
