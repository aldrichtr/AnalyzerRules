# 0004. SemVer computed at build time from git tags; `ModuleVersion` not hand-edited

- Status: Accepted
- Date: 2026-12-12
- Deciders: Timothy Aldrich

## Context

`.build.ps1` had a `bumpVersion` task calling `Get-GitVersion` and `Update-Metadata` to write
`ModuleVersion`/`PreRelease` into `source/AnalyzerRules/AnalyzerRules.psd1`. No module in this environment
provides `Get-GitVersion`, and there is no `GitVersion.yml` or `dotnet`/`dotnet-gitversion` tooling
installed - the task was effectively dead code, and no git tags exist yet in this repo
(`git tag -l` returns nothing).

Sibling projects use two different approaches:

- `PowerGit` (`PowerGit.build.ps1` + `GitVersion.yml`): full GitVersion-based versioning via
  `dotnet-gitversion`, which requires the .NET SDK and GitVersion config.
- `PSMarkdig` (`.build.ps1`'s `Resolve-SemVer`): a dependency-free fallback using
  `git describe --tags --match 'v*' --long`, with `dotnet-gitversion` preferred only if present on `PATH`.

Neither `dotnet` nor `dotnet-gitversion` is available in this environment, so adopting the heavier
GitVersion approach would add a dependency this project can't currently satisfy, while the `git describe`
approach has no such requirement.

## Decision

- Adopt PSMarkdig's lightweight, dependency-free scheme: a `Resolve-SemVer` helper in `.build.ps1` that
  calls `git describe --tags --match 'v*' --long` against `$BuildRoot`.
  - A tag match (`vX.Y.Z-<commits-since>-g<shortsha>`) has its leading `v` stripped and is returned as-is.
  - If `git` is unavailable or no `v*` tag exists yet, fall back to `0.1.0-<shortsha>` using
    `git rev-parse --short HEAD`.
  - If `git` itself is unavailable, fall back to the bare literal `0.1.0`.
- The `Build` task now computes `$semver = Resolve-SemVer` once and passes it to `Build-Module -SemVer
  $semver` for every source module under `source/` (today, just `AnalyzerRules`), instead of leaving
  `ModuleBuilder` to read whatever static `ModuleVersion` is in the manifest.
- The old `Get-GitVersion`/`Update-Metadata`-based `bumpVersion` task is removed. `ModuleVersion` in
  `source/AnalyzerRules/AnalyzerRules.psd1` stays a static `'0.1.0'` placeholder (never hand-bumped);
  the real, build-time version is whatever `Resolve-SemVer` computes and `Build-Module -SemVer` applies to
  the staged manifest.
- `PrivateData.PSData.Prerelease` in the manifest is now an explicit empty string (`Prerelease = ''`)
  rather than commented out, matching what `Build-Module -SemVer` with a prerelease-bearing semver string
  expects (removes a `Cannot set Prerelease in module manifest` build warning).
- Releases are tagged `vX.Y.Z` on `main` (annotated, `v`-prefixed), matching PSMarkdig/PowerGit. No tags
  exist yet, so the first tag starts the project at whatever version is chosen at that time (e.g.
  `v0.1.0`).
- Conventional Commits (`feat`, `fix`, `docs`, `refactor`, `test`, `chore`, `build`, `ci`, `perf`; `feat!:`/
  `BREAKING CHANGE:` -> major) are used as commit-message discipline to keep the eventual tag/changelog
  decisions easy, matching the branching convention already adopted (merge-commit PRs, trunk-based).

## Consequences

- No new tooling dependency: versioning works today with only `git` on `PATH`, which is already assumed
  everywhere else in this workflow.
- Until the first `v*` tag is created, every local/CI build computes a `0.1.0-<shortsha>` prerelease-style
  version rather than a clean `0.1.0` - this is expected and matches PSMarkdig's behavior pre-first-tag.
- If richer version metadata (build number, branch name, full GitVersion `AssemblySemVer`/
  `InformationalVersion`, etc.) is ever needed, a GitVersion-based `Resolve-SemVer` (preferring
  `dotnet-gitversion` when present, as PSMarkdig's own `Resolve-SemVer` already does defensively) can be
  layered in later without changing the `Build` task's contract (`Resolve-SemVer` returning a single
  SemVer string) - see "Alternatives considered."
- `Invoke-Build Build` was verified to succeed end-to-end with this change (staged output written to
  `stage/AnalyzerRules/0.1.0/` absent any tags), and the `Prerelease` manifest fix removed the prior build
  warning.

## Alternatives considered

- **Full `GitVersion.yml` + `dotnet-gitversion`** (PowerGit's approach): rejected for now - `dotnet` isn't
  installed in this environment, and the added configuration complexity isn't justified before this
  project has any tagged releases. Can be revisited later; `Resolve-SemVer` is already structured
  (mirroring PSMarkdig) to prefer `dotnet-gitversion` automatically if it's ever installed, without
  requiring a rewrite.
- **Hand-edited `ModuleVersion`** (the status quo the dead `bumpVersion` task implied): rejected - manual
  version bumps drift from actual release history and conflict with Conventional-Commits-driven tagging;
  matches the reasoning already applied in PSMarkdig/PowerGit.

## Notes

- See `.build.ps1`'s `Resolve-SemVer` function and the `Build` task for the implementation.
- See `AGENTS.md` for build/test command context this ADR assumes.
