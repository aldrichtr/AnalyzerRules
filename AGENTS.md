# AGENTS.md

## What this is

`AnalyzerRules` is a PowerShell module of **custom PSScriptAnalyzer rules**
covering format/style/coding conventions. The module source lives at
`source/AnalyzerRules`; the built/staged module ends up at
`stage/AnalyzerRules/<version>/`.

This repo also holds a second, sibling source module, `source/StringCase`
(a general-purpose case conversion/testing toolkit with no PSScriptAnalyzer
dependency), which `AnalyzerRules` depends on via `RequiredModules`. See
[ADR-0006](docs/adr/0006-stringcase-sibling-source-module.md) and "Module
source layout" below.

For additional details see the following documents:

- [Roadmap](docs/ROADMAP.md) Living task list (`Topic`/`Group` checkboxes); the single source for "what's
  next"
- [Architecture Decision Records](docs/adr/README.md) Durable design decisions
- [History](docs/history/README.md) Dated, append-only research notes, corrections, and session handoffs -
  not edited after the fact

## Branching strategy

Lightweight **trunk-based** development, **pull requests only**. `main` is the default branch and trunk.

1. Branch short-lived off latest `main`: `feat/<slug>`, `fix/<slug>`, `docs/<slug>`, `chore/<slug>`,
   `refactor/<slug>`, `test/<slug>`. slug = kebab-case. Keep branches short; one logical change.
   **Conventional Commits** (`feat`, `fix`, `docs`, `refactor`, `test`, `chore`, `build`, `ci`, `perf`;
   `feat!:`/`BREAKING CHANGE:` -> major).
2. **Pull requests only.** Push the branch, open a PR. **Merge commit** (not squash/rebase) - version is
   computed from commits-since-tag, see "Versions" below.
3. **Release:** tag `vX.Y.Z` on `main`.
4. After merge: `git switch main && git pull`; delete the merged branch (local + remote).

## Versions

**SemVer 2.0.0** computed at **build time** from git tags, not hand-edited:
`git describe --tags --match 'v*' --long` -> tag exactly `X.Y.Z`; commits since a tag ->
`X.Y.Z-<n>-g<shortsha>`; no tag yet -> `0.1.0-<sha>` (fallback `0.1.0`). Passed as `-SemVer` to
`Build-Module` in the `Build` task. `ModuleVersion` in `source/AnalyzerRules/AnalyzerRules.psd1` stays a
static placeholder. No `GitVersion.yml`/`dotnet-gitversion` dependency. See
[ADR-0004](docs/adr/0004-git-tag-semver-versioning.md).

## Build / test commands

Uses `InvokeBuild` (`.build.ps1`), `ModuleBuilder`, and `PsdKit`. Required
modules are listed in `requirements.psd1` (not a standard manifest format —
it's consumed by an external installer, "stitch").

```powershell
Invoke-Build Build   # stages module -> ./stage/AnalyzerRules/<version>/
Invoke-Build Test    # runs Build first, then the test suite
Invoke-Build Clean   # removes ./stage and ./out
```

`Invoke-Build Test` delegates to an **external, non-repo** script:
`%APPDATA%\DevKit\tools\runTests.ps1` (part of a personal dev-kit tool
called "stitch", installed via `requirements.psd1`). That script and its
Pester config (`pester/unittests.config.psd1` in the same DevKit folder,
`Path = './tests'`) are not part of this repo and may not exist in other
environments. If `Invoke-Build Test` fails with "file not found" for
`runTests.ps1`, the dev-kit isn't installed — that's an environment gap,
not a code problem.

Do **not** try to `Invoke-Pester` directly against `./tests` without first
importing both `PSScriptAnalyzer` and the staged `AnalyzerRules.psd1` into
the session — the custom `[RuleCategory(...)]` attribute used on every rule
function requires the module (which registers it as a type accelerator) to
already be loaded, or every test errors with
`Cannot find the type for custom attribute 'RuleCategory'`. `AnalyzerRules`
also requires `StringCase` (`RequiredModules`); `.build.ps1` adds both
`source/` and `stage/` to `$env:PSModulePath` so `Import-Module
AnalyzerRules` resolves it automatically — if importing manually outside
`Invoke-Build`, make sure one of those is on `$env:PSModulePath` first.

## Test framework: Pester 6, not Pester 5/legacy

Tests use the **Pester 6 assertion DSL** (`Should-Be`, `Should-BeNull`,
`Should-HaveType`, `Should-BeLikeString`, `Should-NotBeNull`, ...), not the
legacy `Should -Be` operator syntax. Both Pester 6.2.0 and 3.4.0 may be
installed on a given machine — make sure Pester 6 is what actually loads.
See [ADR-0003](docs/adr/0003-pester-6-assertion-dsl.md).

`tests/CodeQuality.Tests.ps1` is a **quality gate**, not a unit test: it
parses every `source/*/public|private/**/*.ps1` file and runs
`Invoke-ScriptAnalyzer` against it, tagged `'cq','code-quality'`. Use
`-ExcludeTag 'cq'` to skip it when iterating on unit tests.

## Module source layout

`source/AnalyzerRules/AnalyzerRules.psm1` is a generic "source module
template" loader (not AnalyzerRules-specific code) that auto-loads, in
order, everything under `enum/`, `classes/`, `private/`, `public/`
(alphabetically within each, unless a `LoadOrder.txt` exists). `.ps1` files
are dot-sourced, `.psm1` files are `using module`-d, `.psd1` files are
`Import-Module`-d. There's no manually maintained export list to edit when
adding a function — just drop the file in the right folder. See
[ADR-0002](docs/adr/0002-generic-source-module-loader.md).

`source/StringCase/StringCase.psm1` is an unmodified copy of the same
generic loader — the two source modules under `source/` share this
template rather than each having bespoke loading code. `.build.ps1`'s
`Build`/`generateBuildConfig` tasks and the external dev-kit's
`loadSourceModules.ps1`/`loadStagedModules.ps1` all loop over every
directory under `source/`/`stage/` generically, so adding a third sibling
module needs no build-tooling changes — just the module's own
`<Name>.psm1`/`<Name>.psd1` plus a `RequiredModules` entry on whichever
manifest consumes it. If a new sibling module defines a `class`/`enum`
consumed by another module, it needs its own `suffix.ps1` type-accelerator
registration (see `source/StringCase/suffix.ps1`) — a built module's
`class`/`enum` is only visible within that module's own session state
otherwise. See [ADR-0006](docs/adr/0006-stringcase-sibling-source-module.md).

## Rule conventions specific to this repo

- Every rule function is tagged with a custom `[RuleCategory('Name')]`
  attribute (class in `source/AnalyzerRules/classes/RuleCategoryAttribute.psm1`).
- Settings for a rule are resolved hierarchically by
  `Get-RuleSetting` (`source/AnalyzerRules/private/Settings/Get-RuleSetting.ps1`):
  **rule-level setting → category-level setting → top-level `FormatKeywords`
  fallback**. See [ADR-0001](docs/adr/0001-rulecategory-settings-hierarchy.md).
- Rule function names (`Verb-Noun`) are converted to short settings-key
  names by `Format-RuleName.ps1` (e.g. `Format-TrapStatement` →
  `FormatExceptionHandler` category key) — if you're hunting for where a
  settings key name comes from, start there, not in the rule file itself.

## Settings files (don't confuse these)

- `PSScriptAnalyzerSettings.psd1` — analyzer settings for linting *this
  repo's own source* (used by the `cq` code-quality tests and normal
  editor/CI linting).
- `ESCSSettings.psd1` — config for an external refactoring/code-gen tool
  ("ESCS"), unrelated to PSScriptAnalyzer itself; defines module paths and
  refactor behaviors like splat-expression generation.

## Formatting

`.editorconfig` enforces 2-space indentation, LF line endings, trailing
whitespace trimmed, final newline required. The 108-column ruler in
`AnalyzerRules.code-workspace` is the intended line-length guideline.
