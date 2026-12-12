# 0006. Split StringCase into its own sibling source module

- Status: Accepted
- Date: 2026-12-12
- Deciders: Timothy Aldrich

## Context

`StringCase` (`Convert-Case`, `ConvertTo-*Case`/`Test-*Case` per case family, `Test-Case`,
`Test-StringCase`, `Get-CasePattern`, `Split-Phrase`, `ConvertTo-StringCaseType`, and the `[StringCase]`
enum) is a general-purpose case-conversion/testing toolkit. It has no dependency on anything
PSScriptAnalyzer-specific (`RuleCategory`, `DiagnosticRecord`, `Get-RuleSetting`, etc.) - confirmed by
grepping `source/AnalyzerRules/public/StringCase/**` for those symbols before this change, with zero
matches. `AnalyzerRules` depends on it, not the other way around:
`private/Rule/Format-KeywordCase.ps1` and `public/FormatAndStyle/Operators/Format-TypeOperator.ps1` call
`[StringCase]`, `Test-Case`, and `Convert-Case` directly.

This is a candidate for eventual extraction into its own repo/published module (reuse beyond
AnalyzerRules), but that's a larger, separate decision - see `docs/ROADMAP.md`'s "Manifest and
dependencies" section for the deferred follow-on. This ADR covers only the first, reversible step: moving
it into its own **source module within this same repo**, to prove the separation is clean before paying
the cost of a second repo/release pipeline.

The repo's own tooling was already generic enough to support this with minimal change:
`.build.ps1`'s `Build`/`generateBuildConfig` tasks loop over every directory under `source/*`; the external
dev-kit's `loadSourceModules.ps1`/`loadStagedModules.ps1` loop over every directory under `source/*`/
`stage/*` and `Import-Module` each independently; `tests/CodeQuality.Tests.ps1` discovers
`source/*/public|private` generically. None of that needed to change.

## Decision

- Moved `source/AnalyzerRules/enum/StringCase.ps1` and `source/AnalyzerRules/public/StringCase/**` (24
  files) into a new `source/StringCase/{enum,public}/**`, flattening the now-redundant
  `public/StringCase/` nesting (it was a category folder under `AnalyzerRules`; as `StringCase`'s own
  module root, `public/` alone is enough).
- New `source/StringCase/StringCase.psm1` - an unmodified copy of the generic dev-mode loader (it's
  already project-agnostic per its own docstring; see [ADR-0002](0002-generic-source-module-loader.md)) -
  and `source/StringCase/StringCase.psd1`, a new manifest with its own GUID.
- `source/AnalyzerRules/AnalyzerRules.psd1`: added `RequiredModules = @('StringCase')`. This is a real
  module dependency now, not just file placement - `Import-Module` resolves `RequiredModules` (searching
  `$env:PSModulePath`) before running the dependent module's own `RootModule`, which is what guarantees
  `StringCase` is loaded before `AnalyzerRules.psm1` executes, regardless of the dev-kit loop's
  alphabetical directory order (`AnalyzerRules` sorts before `StringCase`).
- `.build.ps1`: added both `source/` and `stage/` to `$env:PSModulePath` (source added last, so it's
  searched first) - without this, `RequiredModules = @('StringCase')` has nothing to resolve against,
  since neither directory is on the path by default and the dev-kit's loader scripts import each module
  directory independently rather than letting PowerShell's own dependency resolution do it.
- **New cross-module type-accelerator gap, fixed the same way as [ADR-0005](0005-build-time-type-resolution-fixes.md)'s bug 2:**
  a `class`/`enum` concatenated into a built module's `.psm1` is only visible within *that module's own
  session state* by default - it does not automatically become visible to a second module that merely
  declares a `RequiredModules` dependency on the first. In dev mode this was invisible because the shared
  loader's own accelerator registration (`AnalyzerRules.psm1`'s "Add Type Accelerators" section) adds
  every discovered `class`/`enum` as a **global, process-wide** type accelerator - so `[StringCase]`
  "just worked" everywhere once either module's dev-mode loader had run once, masking the module-boundary
  problem entirely. `Build-Module` has no equivalent step. Confirmed by direct repro: `Import-Module
  AnalyzerRules -Force` against the **built** modules threw `Unable to find type [StringCase]` the moment
  `[StringCase]::Camel` was referenced, even with `StringCase` itself imported successfully as a
  `RequiredModules` dependency.
  - **Fix:** new `source/StringCase/suffix.ps1`, wired via the same `ModuleBuilder -Suffix` mechanism as
    `AnalyzerRules/suffix.ps1`. Registers `StringCase` as a type accelerator and tears it down via
    `$Module.OnRemove`, guarded for the no-`Module`-context dev-mode case exactly like
    `AnalyzerRules/suffix.ps1`.
- `source/AnalyzerRules/enum/` is now empty; added `.gitkeep`, matching this repo's existing
  empty-placeholder-directory convention (e.g. `public/HelpAndDocumentation/.gitkeep`).

## Consequences

- `Invoke-Build Build` and `Invoke-Build Test` both verified green after this change: build succeeds with
  no warnings; `Invoke-Build Test` still reports 1494 passed, 0 failed, 0 skipped - both against the
  dev-mode source tree and (verified manually via `Import-Module` against `stage/`) the built module.
- **Any future module in this repo that defines a `class`/`enum` consumed by another sibling module needs
  its own `suffix.ps1` accelerator registration**, exactly like `AnalyzerRules/suffix.ps1`'s existing
  `RuleCategoryAttribute` entry and this ADR's new `StringCase` entry - this is a new, repo-wide gotcha
  introduced by going from one source module to more than one; it did not exist before this change. See
  [ADR-0005](0005-build-time-type-resolution-fixes.md) for the single-module version of this problem and
  the `powershell-module-type-resolution-pitfalls` skill (outside this repo) for the general pattern.
- `AnalyzerRules.psd1` now has a real (same-repo) module dependency. If `StringCase` is ever extracted
  into its own repo/published module (the deferred follow-on, see `docs/ROADMAP.md`), `RequiredModules`
  stays correct as-is - only *how* `StringCase` gets onto `$env:PSModulePath` changes (install via
  PSGallery/`requirements.psd1`'s `stitch` mechanism, instead of this repo's own `.build.ps1` wiring).
- No change to AnalyzerRules' published surface - `FunctionsToExport = '*'` on both manifests means every
  `StringCase` function remains importable the same way it was before, just from a second module instead
  of folded into the first.

## Alternatives considered

- **Leave `StringCase` under `source/AnalyzerRules/`.** Simpler, but perpetuates mixing a
  general-purpose, PSScriptAnalyzer-independent toolkit with PSScriptAnalyzer-rule-specific code, and
  blocks ever reusing `StringCase` from a different project without duplicating it. Rejected per the
  user's stated intent to eventually extract it.
- **Skip the in-repo intermediate step and extract straight to a new repo.** Rejected for now - the
  in-repo move is cheap, reversible, and de-risks the separation (confirms nothing in `AnalyzerRules`
  secretly needed same-module scoping) before paying the larger, harder-to-reverse cost of a second
  repo/release pipeline. See `docs/ROADMAP.md` for the deferred follow-on Topic.

## Notes

- Confirmed via direct `Import-Module`/`Remove-Module` repro, before writing `suffix.ps1`, that the
  built-module cross-module accelerator gap is real and specific to the built artifact: dev-mode
  (`Import-Module` against `source/StringCase/StringCase.psd1` + `source/AnalyzerRules/AnalyzerRules.psd1`)
  resolved `[StringCase]` without any extra step, because the dev-mode loader's own global accelerator
  registration covers it; only the `stage/` build needed the new `suffix.ps1`.
