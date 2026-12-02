# Changelog

All notable changes to the DevSecOps templates. Consumers pin `@v1` (moving major tag) or an exact `@v1.x.y`.

## [Unreleased]

### Added
- `deployment.yml` master workflow: `ci -> dev -> qa -> prod`, PR-driven, deploy-before-merge.
- `ci.yml`: GitVersion 6 version validated against `release/vX.Y.Z`, build/test/scan for `dotnet` and `node`, one artifact with sha256.
- `deploy.yml`: one parametrised deploy per GitHub Environment; verifies the promoted artifact; dry-run (phase 1) or Azure App Service via OIDC (phase 2).
- `tag-release.yml`: tags `vX.Y.Z` on main after the merge and publishes a GitHub Release.
- `actions/load-vars`: AzDO vars-file parser (map and list formats, AzDO name normalisation, fail-fast rules).
- `actions/azure-login`: OIDC login wrapper.
- `selftest.yml`: actionlint, shellcheck and parser tests.
