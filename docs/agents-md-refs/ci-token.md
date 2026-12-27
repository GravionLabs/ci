# Tokens of the CI workflows

Which workflow uses which token, and the setup of the GitHub App: README, "GitHub App".

- Where a protected branch or the release PR needs the token of the GitHub App `GravionLabs CI`, a missing app is an error, never a silent `github.token`; `GH_PAT` is ignored there.
- Project steps need the classic PAT `PROJECT_TOKEN`: an app cannot access a user-owned project.

Test: `bash tests/ci-app-token.test.sh`.
