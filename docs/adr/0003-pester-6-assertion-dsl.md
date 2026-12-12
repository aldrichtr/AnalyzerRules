# 0003. Pester 6 `Should-*` assertion DSL, not legacy `Should -Be`

- Status: Accepted
- Date: 2026-12-12
- Deciders: Timothy Aldrich

## Context

This repo's test suite (`tests/`) is written against Pester 6, using the newer assertion DSL
(`Should-Be`, `Should-BeNull`, `Should-HaveType`, `Should-BeLikeString`, `Should-NotBeNull`, ...) rather
than the legacy Pester 5-and-earlier operator syntax (`Should -Be`, `Should -BeNullOrEmpty`, etc.). Both
Pester 6.2.0 and an older 3.4.0 may be installed side by side on a given machine, and PowerShell resolves
`Invoke-Pester`/`Describe`/`It` to whichever version's module loads first - so simply having Pester 6
installed is not sufficient; it has to actually be the version that loads.

## Decision

- All tests under `tests/` use the Pester 6 `Should-*` command DSL
  (e.g. `tests/StringCase/Test-Case.Tests.ps1`: `$result | Should-Be $Expect`), never the legacy
  `Should -Be` operator form.
- `Invoke-Build Test` is responsible for loading the correct Pester version before running tests (via the
  external DevKit `runTests.ps1`, see `AGENTS.md`'s "Build / test commands" section) - this is an
  environment/tooling concern delegated outside this repo, but the *test code itself* commits to the
  Pester 6 DSL regardless of how it's invoked.
- Anyone running tests manually (not via `Invoke-Build Test`) must explicitly ensure Pester 6 is the loaded
  version (e.g. `Import-Module Pester -MinimumVersion 6.0.0 -Force`) before calling `Invoke-Pester`,
  otherwise `Should-*` commands won't exist and tests fail with "command not found" rather than a
  meaningful assertion failure.
- `tests/CodeQuality.Tests.ps1` is treated as a distinct **quality gate** (tagged `'cq','code-quality'`),
  not a unit test exercising a `Should-*` assertion against application behavior - it runs
  `Invoke-ScriptAnalyzer` over every source file. It can be skipped with `-ExcludeTag 'cq'` while iterating
  on unit tests, independent of the Pester-version decision above.

## Consequences

- Test files are **not** interchangeable with Pester 5-style examples/snippets found online or in
  older sibling-project history without translating `Should -Be $x` style calls to `Should-Be $x`
  (DSL, not operator) - a common source of confusion when porting or referencing older test patterns.
- Because `[RuleCategory(...)]` is a custom attribute registered as a type accelerator only when
  `AnalyzerRules.psm1` loads (see [ADR-0002](0002-generic-source-module-loader.md)), and PSScriptAnalyzer
  must also be imported first, tests that exercise rule functions directly need **both** modules loaded
  in the right order before any `Should-*` assertions run - see `AGENTS.md`'s explicit warning against
  running `Invoke-Pester` directly on `./tests` without first importing `PSScriptAnalyzer` and the staged
  `AnalyzerRules.psd1`.
- As of this writing, `Invoke-Build Test` reports 109 failures confined to
  `tests/AnalyzerRules/FormatAndStyle/Keywords/KeywordCase.Tests.ps1` (`RuntimeException: Unable to find
  type [CorrectionExtent]`), tracked separately in `AGENTS.md`'s "Known failing tests" section - not
  attributed to the Pester-version decision itself (the type resolves fine when PSScriptAnalyzer is
  imported standalone), but noted here since it's the most visible current symptom of the module-load
  fragility this ADR's "must load in the right order" consequence describes.

## Alternatives considered

- **Legacy `Should -Be` operator syntax:** rejected - Pester 6 is the actively maintained major version and
  the one already in use across this author's sibling projects (PSMarkdig, PowerGit); staying on the
  legacy syntax would mean carrying technical debt into every new test file.

## Notes

- `tests/StringCase/*.Tests.ps1` and `tests/AnalyzerRules/FormatAndStyle/**/*.Tests.ps1` are the current
  canonical examples of the DSL in use.
