# 2026-12-12 - KeywordCase test failure investigation

## Context

Picked up on `docs/roadmap-adr-history` (PR #4) at the user's request, to investigate the 109 pre-existing
`KeywordCase.Tests.ps1` failures noted in `docs/ROADMAP.md`'s "Bugs" section and `AGENTS.md`'s "Known
failing tests" section, both of which said "root cause not confirmed."

## What was tried, in order

1. **Initial theory:** `classes/RuleCategoryAttribute.psm1` and `enum/StringCase.psm1` being `.psm1` meant
   `ModuleBuilder`'s `Build-Module` (which only concatenates `*.ps1`) silently dropped them from the staged
   module. Confirmed via `ModuleBuilder.psm1`'s own source and via `Select-String` against the staged
   `.psm1` before/after renaming. **This theory was correct but incomplete** - renaming fixed `[StringCase]`
   resolution entirely, but `Format-BreakStatement` (which uses `[RuleCategory(...)]`) still failed with
   `Cannot find the type for custom attribute 'RuleCategory'` after the rename.
2. **Isolated repros** (built in `$TEMP\opencode\test-attr*.psm1`, not committed) to narrow down exactly
   when a custom `Attribute` subclass fails to resolve for an external caller:
   - Dot-sourcing always worked.
   - Plain `Import-Module` of a `.psm1` with both the class and an attributed function, called externally,
     always failed - regardless of whether the attribute shorthand (`[Foo(...)]`) or full name
     (`[FooAttribute(...)]`) was used in the *source*, the *lookup* PowerShell performs is always keyed off
     the short name typed in the attribute.
   - Explicitly registering a type accelerator under the attribute's class name (`FooAttribute`) was **not
     sufficient** - only registering the *short* name (`Foo`) made `[Foo(...)]` resolve.
   - One early repro (`modtest2.psm1`, no manual accelerator registration) appeared to succeed; this was
     not reconciled and is believed to be a stale-module-reuse artifact across `pwsh` invocations in the
     same shell session, not a real counter-example. Don't trust that result if revisiting this.
3. Wrote `source/AnalyzerRules/suffix.ps1` (appended to the built module via `ModuleBuilder`'s `-Suffix`,
   wired up by a new `.build.ps1` `generateBuildConfig` task) to register both `RuleCategoryAttribute` and
   `RuleCategory` as accelerators, with teardown on module removal.
4. First version of `suffix.ps1` broke `Invoke-Build Test` differently: `AnalyzerRules doesn't appear to be
   loaded` / `Could not load module`. Root cause: the dev-mode loader (`AnalyzerRules.psm1`) dot-sources
   `suffix.ps1` directly with **no** `Module` object in scope, so `$MyInvocation.MyCommand.ScriptBlock.
   Module.OnRemove = ...` threw. Fixed by guarding with `if ($null -ne $module)` - the dev loader already
   tears down its own accelerators separately.
5. Re-ran `Invoke-Build Test`: still 109 failures, but now `RuntimeException: Unable to find type
   [CorrectionExtent]` instead of the `RuleCategory` error - confirmed via `Select-String` that it's a
   genuinely different error, not a leftover of the same one.
6. Traced `[CorrectionExtent]` to `New-Correction.ps1`'s `[OutputType([CorrectionExtent])]`, which relies on
   a `using namespace Microsoft.Windows.PowerShell.ScriptAnalyzer.Generic` statement in the same file.
   Repro'd directly (`test-nc*.psm1`, not committed): the *same* short-name-plus-`using namespace`
   combination resolves fine when the file is dot-sourced, but fails when `Import-Module`-loaded - even
   though ordinary type usage elsewhere in the module (e.g. `[BreakStatementAst]$InputAst` as a parameter
   type) does **not** have this problem. The failure appears specific to attribute-argument position
   (`[OutputType(...)]`, and by extension likely any other attribute argument). Fixed by fully-qualifying
   the type name instead of relying on `using namespace` for this one usage.
7. Re-ran `Invoke-Build Test`: failure count stayed at 109, but the error changed again, to
   `RuntimeException: You cannot call a method on a null-valued expression` at
   `Format-KeywordCase.ps1:166` (`[void]$results.Add($record)`). Traced to
   `New-DiagnosticRecordCollection.ps1` returning a `List[DiagnosticRecord]` as a bare trailing statement -
   PowerShell's pipeline unrolls `IEnumerable` return values, so an empty list becomes `$null` before the
   caller ever gets to call `.Add()`. Noticed `New-CorrectionCollection.ps1` (same shape, same codebase)
   already had the correct `Write-Output $collection -NoEnumerate` fix in place; applied the same pattern.
8. Re-ran `Invoke-Build Test`: **1494 passed, 0 failed, 0 skipped** (previously 1058 passed / 109 failed /
   327 skipped - the 327 skips turned out to be downstream collateral of bug 4, not an independent gap).

## Outcome

All four bugs and fixes are recorded as the durable decision in
[ADR-0005](../adr/0005-build-time-type-resolution-fixes.md). This note exists to preserve the
investigative trail (what was tried, what didn't pan out, what the dead ends were) in case a *similar but
not identical* type-resolution issue comes up later in this module or a sibling one.

## Open question for later

Steps 2 and 6 both found that PowerShell's type resolution behaves differently for **attribute-argument
position** specifically (custom `[Attribute(...)]` shorthand, and `[OutputType([X])]`) than for ordinary
parameter-type or body-internal usage of the same type name, when the difference is dot-sourcing vs.
`Import-Module`. This wasn't chased down to a documented PowerShell engine explanation - just empirically
confirmed by repro. Worth keeping in mind as a recurring risk category (not just a one-off) when adding new
rule functions that use `[OutputType(...)]` with a short, `using namespace`-qualified type name, or any new
custom attribute class.
