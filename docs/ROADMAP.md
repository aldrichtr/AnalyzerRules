---
title: Project Roadmap for AnalyzerRules
id: 8c6eab9e-01d5-4a19-869d-6df060db2ea2
---

> **Last reconciled:** 2026-12-15, on `fix/parameterblock-selectrulename`-adjacent branch
> `feat/measure-return-null`, after adding the `Correctness` category + `Measure-UnintendedNullOutput`.
> This roadmap was reconciled against the source tree (not just commit messages).
> **Architecture decisions are recorded as ADRs in [docs/adr/](adr/README.md).**
> **Dated research/correction/handoff notes live in [docs/history/](history/README.md)**, linked from here,
> not pasted inline.

## Overview

`AnalyzerRules` is a PowerShell module of custom [PSScriptAnalyzer](https://github.com/PowerShell/PSScriptAnalyzer)
rules covering format/style/coding conventions. The initial focus has been keyword case, string case
conversion/testing, and operator/parameter formatting. The next phase is filling in the other scaffolded
rule categories (`Conformance`, `HelpAndDocumentation`, `ManifestsAndData`, `Performance`), closing known
test/build gaps, and growing the documentation workflow (ADRs, roadmap, history) alongside the code.

## Task vocabulary: Topic vs Group

Every checkbox in this document is either a **Topic** or a **Group**, regardless of indentation depth:

- **Topic** - a leaf checkbox with no child checkboxes under it. This is the atomic, actionable unit of
  work: one branch, one PR, one roadmap tick. Example: `Measure-ExportedFunctionHasHelp`.
- **Group** - a checkbox (or heading) that has child checkboxes nested under it. Not directly actionable; it
  exists to label a cluster of related Topics and is only `[x]` once every child Topic is `[x]`. Example:
  `Conformance` (the category line), whose children are the per-rule Topics.

A Topic should name one function, one fix, or one tightly-scoped change - not a bundle of unrelated ones
(e.g. "tests for A, B, and C" should be three sibling Topics under a Group, not one line).

**Order is priority.** Within a section, Topics are worked top-to-bottom; the first unchecked Topic
encountered (depth-first) is "next." Reordering a Topic's position reorders its priority - no separate
backlog/priority field exists.

## Current state (2026-12-12)

- **Modules.** Two sibling PowerShell source modules in this repo: `AnalyzerRules`
  (`source/AnalyzerRules`) and `StringCase` (`source/StringCase`), each one function per `.ps1`, each using
  the same generic "source module template" loader (`AnalyzerRules.psm1`/`StringCase.psm1`), no manually
  maintained export list (`FunctionsToExport = '*'`). `AnalyzerRules.psd1` depends on `StringCase` via
  `RequiredModules`. See [ADR-0002](adr/0002-generic-source-module-loader.md) and
  [ADR-0006](adr/0006-stringcase-sibling-source-module.md).
- **Build.** `InvokeBuild` (`.build.ps1`) + `ModuleBuilder` + `PsdKit`, looping generically over every
  `source/*` directory (so both modules build the same way, no per-module build logic).
  `Invoke-Build Build` stages to `stage/<ModuleName>/<version>/`; `Invoke-Build Test` delegates to an
  external, non-repo DevKit script (`%APPDATA%\DevKit\tools\runTests.ps1`) that may not exist in every
  environment. See `AGENTS.md`.
- **Versioning.** SemVer computed at build time from git tags (`git describe --tags --match 'v*' --long`);
  `ModuleVersion` in the manifest is a static placeholder, never hand-edited. No tags exist yet (first
  build/tag will be `0.1.0`/`v0.1.0`). See [ADR-0004](adr/0004-git-tag-semver-versioning.md).
- **Settings.** Rule functions are tagged with a custom `[RuleCategory('Name')]` attribute; settings
  resolve rule-level -> category-level -> top-level `FormatKeywords` fallback. See
  [ADR-0001](adr/0001-rulecategory-settings-hierarchy.md).
- **Tests.** Pester 6 `Should-*` assertion DSL (not legacy `Should -Be`). See
  [ADR-0003](adr/0003-pester-6-assertion-dsl.md). `tests/CodeQuality.Tests.ps1` is a quality gate
  (`Invoke-ScriptAnalyzer` over every source file), tagged `'cq','code-quality'`.
- **Rules implemented today:**
  - `FormatAndStyle/Keywords` - 21 `Format-*` functions enforcing configured case on language keywords
    (branching, exception handling, iteration, conditionals, type/function structure, visibility,
    parameter keywords, named blocks), all delegating to the shared `Format-KeywordCase` engine.
  - `FormatAndStyle/Operators` - `Format-TypeOperator` (case of type operators like `-as`/`-is`).
  - `FormatAndStyle/Parameters` - `Format-ParameterBlock`.
  - `Conformance` - `Measure-FunctionNameMatchesFileName`, `Measure-ParameterPosition`.
  - `Correctness` - `Measure-UnintendedNullOutput` (flags `return $null`, which emits one pipeline
    object, not zero). See [ADR-0007](adr/0007-correctness-category-unintended-null-output.md).
  - `StringCase` (own sibling module, `source/StringCase/`, not `AnalyzerRules` itself) - a full
    case-conversion/testing toolkit (`Convert-Case`, `ConvertTo-*Case` for Camel, Cobol, Constant, Dot,
    Kebab, Pascal, Snake, Train; `Test-*Case` counterparts; `Test-Case`, `Test-StringCase`,
    `Get-CasePattern`, `Split-Phrase`, `ConvertTo-StringCaseType`). Not PSScriptAnalyzer rules themselves -
    it's the engine the `Format-*` rules and a future `Format-StringCase`-family rule would use to enforce
    case on identifiers, not just keywords. See [ADR-0006](adr/0006-stringcase-sibling-source-module.md).
- **Scaffolded, not yet implemented:** `HelpAndDocumentation/`, `ManifestsAndData/`, `Performance/` (each
  currently only a `.gitkeep` placeholder directory under `source/AnalyzerRules/public/`).
- **Git.** `main` is the default branch; trunk-based, PR-only, merge-commit workflow; PR #3 merged
  2026-12-12.

## Review findings - reconciled

### Bugs

- [x] **Known failing tests (fixed):** `Invoke-Build Test` reported 109 failures in
  `tests/AnalyzerRules/FormatAndStyle/Keywords/KeywordCase.Tests.ps1`. Root-caused as four separate bugs
  specific to the built/staged module (not the dev-mode loader): (1) `classes/`/`enum/` `.psm1` files
  silently dropped by `Build-Module` (only `.ps1` is concatenated); (2) custom `[Attribute]` subclasses
  need their short-name alias registered as a type accelerator for `[RuleCategory(...)]`-style shorthand
  to resolve outside dev mode; (3) `[OutputType([ShortName])]` needs full qualification, not just `using
  namespace`, for external-assembly types; (4) a `List[T]`-returning function must use
  `Write-Output $collection -NoEnumerate` or an empty/1-item list unrolls to `$null`/the bare item on the
  pipeline. All four fixed; `Invoke-Build Test` now reports 1494 passed, 0 failed, 0 skipped. See
  [ADR-0005](adr/0005-build-time-type-resolution-fixes.md).

### Design and consistency

- [ ] `RuleCategoryAttribute.Settings()`/`Settings(hashtable)` methods exist but aren't exercised by any
      test yet (see [ADR-0001](adr/0001-rulecategory-settings-hierarchy.md)'s "Consequences").
- [ ] `Format-ParameterBlock.ps1` has an open `TODO(Refactor)`: change the `Separator` setting to accept
      `'CR'`, `'CRLF'`, `'SPACE'` instead of its current representation.
- [ ] `Format-TypeOperator.ps1` has an open `TODO(Defaults)`: when the `DefaultCase` setting isn't
      configured, decide whether the rule should still break/report a violation.
- [ ] `Get-AnalyzerSettingPreset.ps1` has an open `TODO`: add a `Name` parameter to narrow the presets
      returned instead of always returning all of them.
- [ ] Only keyword-case rules currently get the full rule -> category -> `FormatKeywords` settings
      resolution (via `Format-KeywordCase`'s shared engine). `Format-ParameterBlock` and
      `Format-TypeOperator` each resolve settings independently - evaluate whether they should share a
      common resolution helper too.

### Tests

- [ ] No dedicated tests yet for `Format-ParameterBlock` or the `Conformance` rules
      (`Measure-FunctionNameMatchesFileName`, `Measure-ParameterPosition`) - only
      `tests/AnalyzerRules/FormatAndStyle/Keywords/` and `.../Operators/Format-TypeOperator.Tests.ps1`
      exist for `FormatAndStyle`.
- [x] Resolve the `KeywordCase.Tests.ps1` `[CorrectionExtent]` failure (see "Bugs" above) before trusting
      green `Invoke-Build Test` runs as a release gate.

### Manifest and dependencies

- [x] `ModuleVersion` placeholder (`0.1.0`), build-time version from git tag via `Resolve-SemVer` +
      `Build-Module -SemVer`; no `Get-GitVersion`/GitVersion.yml dependency. See
      [ADR-0004](adr/0004-git-tag-semver-versioning.md).
- [x] `PrivateData.PSData.Prerelease` set to an explicit empty string (was commented out), matching what
      `Build-Module -SemVer` expects; removes a `Cannot set Prerelease in module manifest` build warning.
- [ ] `requirements.psd1` lists `PsdKit`, `Configuration`, `Metadata` - confirm these are still the full
      and correct set as new rule categories are implemented.
- [x] Move the `StringCase` toolkit out of `source/AnalyzerRules` into its own sibling source module,
      `source/StringCase/`, in this same repo. See
      [ADR-0006](adr/0006-stringcase-sibling-source-module.md). A follow-on Topic (splitting it into a
      fully separate repo/published module) is deferred, not yet filed.

## Architecture Decision Records

Durable design decisions (done + planned) live in **[docs/adr/](adr/README.md)**.

Convention: `NNNN-title.md`, Michael-Nygard format (`Context` / `Decision` / `Consequences`),
`Status: Proposed|Accepted|Deprecated|Superseded`.

## Rule categories

The module organizes custom rules into categories under `source/AnalyzerRules/public/`. Each category is
either a `Format-*` rule (analyzes and corrects source) or a `Measure-*` rule (analyzes and warns, without
necessarily changing source) - see `Format-RuleName.ps1`'s `.DESCRIPTION` for that verb distinction.

- [x] **FormatAndStyle/Keywords** - case of language keywords *(Group)*
  - [x] Format-BreakStatement
  - [x] Format-CatchClause
  - [x] Format-ContinueStatement
  - [x] Format-DataStatement
  - [x] Format-DoUntilStatement
  - [x] Format-DoWhileStatement
  - [x] Format-ForEachStatement
  - [x] Format-ForStatement
  - [x] Format-FunctionDefinition
  - [x] Format-FunctionMember
  - [x] Format-IfStatement
  - [x] Format-NamedBlock
  - [x] Format-ParamBlock
  - [x] Format-PropertyMember
  - [x] Format-ReturnStatement
  - [x] Format-SwitchStatement
  - [x] Format-ThrowStatement
  - [x] Format-TrapStatement
  - [x] Format-TryStatement
  - [x] Format-TypeDefinition
  - [x] Format-UsingStatement
  - [x] Format-WhileStatement
- [x] **FormatAndStyle/Operators** - case/style of operators *(Group)*
  - [x] Format-TypeOperator
- [x] **FormatAndStyle/Parameters** - parameter block formatting *(Group)*
  - [x] Format-ParameterBlock (separator setting still `TODO(Refactor)`, see above)
- [x] **Conformance** - naming/structure conformance checks *(Group)*
  - [x] Measure-FunctionNameMatchesFileName
  - [x] Measure-ParameterPosition
- [x] **Correctness** - runtime-behavior footguns (unintended output, accidental side effects) *(Group)*
  - [x] Measure-UnintendedNullOutput
  - [ ] Measure-UnintendedNullOutput: broaden to also catch a trailing bare `$null` as the last statement
        of a scriptblock with no `return` keyword (same phantom-output bug, different AST shape - see
        [ADR-0007](adr/0007-correctness-category-unintended-null-output.md)'s "Consequences")
- [x] **StringCase** - case conversion/testing toolkit (own sibling module, `source/StringCase/`, not
      rules themselves - see [ADR-0006](adr/0006-stringcase-sibling-source-module.md)) *(Group)*
  - [x] Convert-Case / ConvertTo-StringCaseType / Get-CasePattern / Split-Phrase / Test-Case /
        Test-StringCase
  - [x] Per-case ConvertTo-*/Test-* pairs: Camel, Cobol, Constant, Dot, Kebab, Pascal, Snake, Train
  - [x] Base case tests: Test-UpperCase, Test-LowerCase, Test-CapitalCase

The following categories are scaffolded (empty placeholder directories) and in the backlog:

- [ ] **HelpAndDocumentation** *(Group)* - e.g. comment-based help completeness/consistency rules
- [ ] **ManifestsAndData** *(Group)* - e.g. module manifest / `.psd1` conformance rules
- [ ] **Performance** *(Group)* - e.g. rules flagging known PowerShell performance anti-patterns

## Still open

- Dependency-free git-tag SemVer is in place; no tags exist yet, so every build today reports a
  `0.1.0-<sha>` prerelease version until the first `v*` tag is created.
