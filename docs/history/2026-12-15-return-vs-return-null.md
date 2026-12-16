# 2026-12-15 - `return` vs `return $null` pipeline-semantics bug, and the new `Correctness` rule

## Context

While fixing `PSMarkdig`'s `PSScriptAnalyzerSettings.psd1` (separate repo/effort - see that repo's
`fix/psscriptanalyzer-settings` branch), running `Invoke-ScriptAnalyzer` with this module's
`CustomRulePath` pointed at the built `AnalyzerRules.psd1` manifest crashed while evaluating
`Format-KeywordCase.ps1` and `Format-TypeOperator.ps1`.

## Root cause

Both functions used `return $null` to mean "this rule found no violation, emit nothing." That's not
what `return $null` does:

- `return` (bare) exits the function emitting **zero** pipeline objects.
- `return $null` exits the function emitting **exactly one** pipeline object, whose value is `$null`.

Any bare expression/value that "falls out" of a function body becomes pipeline output the same way -
`$null` is a value like any other, so writing it emits it. PSScriptAnalyzer's custom-rule engine calls
each rule function expecting it to emit zero or more `DiagnosticRecord` objects; when it instead got one
object that *is* `$null` and tried to read `.Message` off it, it crashed.

## Fixes applied (in `fix/parameterblock-selectrulename`, not yet merged as of this note)

- `Format-KeywordCase.ps1`: two `return $null` -> bare `return` (the "nothing to enforce" early exit and
  the "no violations found" early exit).
- `Format-TypeOperator.ps1`: same pattern, two call sites (rule disabled; invalid `Case` setting).
- Unrelated bugs found in the same pass, fixed in the same branch: `Select-RuleName` (typo) ->
  `Select-ShortName` in `Format-ParameterBlock.ps1`; `Get-Indent -Argument` -> `-AtText` (2 call sites);
  `New-PSSADiagnosticRecord` -> `New-DiagnosticRecord`; a `$TrapStatementAst` copy-paste leftover in
  `Format-TypeOperator.ps1` that should have read `$CommandAst`.

## Follow-up: new rule to catch this automatically

Rather than just fix the two instances found by hand, added a new custom rule,
`Measure-UnintendedNullOutput`, under a new `Correctness` rule category, to catch `return $null` going
forward. See [ADR-0007](../adr/0007-correctness-category-unintended-null-output.md) for the category
decision and the rule's scope (v1 only flags `return $null` itself, not the equivalent trailing-bare-
`$null`-with-no-`return`-keyword pattern).

A plain-language explanation of the `return`/`return $null` distinction (written for a general
PowerShell knowledge base, not specific to this module) was also saved to
`~/vaults/KmSystem/notes/pwsh.return-null.md`.
