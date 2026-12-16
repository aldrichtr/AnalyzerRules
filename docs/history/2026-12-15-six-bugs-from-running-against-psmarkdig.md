# 2026-12-15 - Six real bugs found running AnalyzerRules' own rules against PSMarkdig

## Context

While fixing `PSMarkdig`'s `PSScriptAnalyzerSettings.psd1` (separate repo/effort), pointed
`Invoke-ScriptAnalyzer -CustomRulePath` at this module's built `AnalyzerRules.psd1` manifest and ran it
against `PSMarkdig`'s real source tree. This was the first time these rules had been exercised
end-to-end outside this repo's own (passing) test suite - and it crashed immediately.

## Bugs found and fixed (this branch)

1. **`Format-ParameterBlock.ps1`: `Select-RuleName` doesn't exist.** The function is named
   `Select-ShortName` (see `source/AnalyzerRules/private/Rule/Select-ShortName.ps1`); every other rule
   calls that. Typo/stale reference. Fixed.
2. **`Format-ParameterBlock.ps1`: `New-PSSADiagnosticRecord` doesn't exist.** The actual helper is
   `New-DiagnosticRecord` (`source/AnalyzerRules/private/DiagnosticRecord/New-DiagnosticRecord.ps1`).
   Fixed.
3. **`Format-ParameterBlock.ps1`: `Get-Indent -Argument` - no such parameter.** `Get-Indent` takes
   `-AtText`, not `-Argument`. Two call sites. Fixed.
4. **`Format-TypeOperator.ps1`: `$TrapStatementAst` used where `$CommandAst` was meant.** The
   function's own bound parameter is `$CommandAst` (see its `param()` block); `$TrapStatementAst` is a
   copy-paste leftover from a different rule file, and would be `$null` at runtine, making the whole
   rule silently find zero violations instead of erroring. Fixed.
5. and 6. **`Format-KeywordCase.ps1` / `Format-TypeOperator.ps1`: `return $null` instead of bare
   `return`.** Four call sites total (two in each function), all meaning "no violation, emit nothing."
   `return $null` instead emits one pipeline object whose value is `$null`; PSScriptAnalyzer's
   custom-rule engine then crashes reading `.Message` off that phantom record. Fixed to bare `return`.
   See `docs/history/2026-12-15-return-vs-return-null.md` on `feat/measure-return-null`
   (the KM note is at `~/vaults/KmSystem/notes/pwsh.return-null.md`) for the full semantics writeup, and
   [ADR-0007](adr/0007-correctness-category-unintended-null-output.md) (same branch) for the new
   `Measure-UnintendedNullOutput` rule added to catch this class of bug automatically going forward.

## Why none of this was caught by `tests/CodeQuality.Tests.ps1` or the unit suite

`tests/CodeQuality.Tests.ps1` only checks that each source file parses and that
`Invoke-ScriptAnalyzer` reports no findings *about* that file's own style - it doesn't execute the rule
functions themselves against real target code. The unit tests for `Format-TypeOperator` and
`Format-ParameterBlock` are thin/placeholder (see `docs/ROADMAP.md`'s "Tests" section, "No dedicated
tests yet for `Format-ParameterBlock` or the `Conformance` rules") - `KeywordCase.Tests.ps1` exercises
`Format-KeywordCase.ps1` only through the 21 keyword-case `Format-*` wrappers with mocked settings, never
hitting the "rule is disabled" / "all cases resolve to None" early-exit branches with real violating
code from an actual project. Running the built module against a real, large, previously-unseen
codebase (`PSMarkdig`) was what actually exercised these paths for the first time.

## Follow-up (not done in this branch)

Dedicated unit tests for `Format-ParameterBlock` and `Format-TypeOperator` (already a known gap in
`docs/ROADMAP.md`) would have caught bugs 1-4 directly; worth prioritizing now that they're known to
hide real bugs, not just missing coverage.
