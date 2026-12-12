# 0005. Build-time type resolution fixes for custom classes, attributes, and collections

- Status: Accepted
- Date: 2026-12-12
- Deciders: Timothy Aldrich

## Context

`Invoke-Build Test` reported 109 failures, all in `KeywordCase.Tests.ps1`, with `RuntimeException: Unable
to find type [CorrectionExtent]`. `AGENTS.md`'s "Known failing tests" section and
[ADR-0002](0002-generic-source-module-loader.md) both recorded this as "root cause not confirmed." It
turned out to be **three separate, unrelated bugs**, each only reproducible against the **built/staged**
module (`stage/AnalyzerRules/<version>/AnalyzerRules.psm1`), not the dev-mode source loader - which is why
the dev loader "just worked" while the thing `Invoke-Build Test` actually exercises did not.

## Decision

### Bug 1 - `classes/`/`enum/` `.psm1` files silently dropped from the build

`ModuleBuilder`'s `Build-Module` only concatenates `*.ps1` files under each `SourceDirectories` entry into
the built `.psm1` (confirmed from `ModuleBuilder.psm1`'s own source:
`Get-ChildItem -Path $SourceDirectory -Filter *.ps1 -Recurse`). `classes/RuleCategoryAttribute.psm1` and
`enum/StringCase.psm1` were `.psm1` files, so neither the `RuleCategoryAttribute` class nor the
`StringCase` enum existed at all in the staged module - only in the dev-mode loader, which handles `.psm1`
specially (see ADR-0002).

**Fix:** renamed both files to `.ps1` (`git mv`). `Build-Module` now concatenates their text into the
staged `.psm1` like any other source file.

### Bug 2 - custom `[Attribute]` subclasses need an accelerator for their *short* name

`RuleCategoryAttribute` is invoked via PowerShell's attribute shorthand, `[RuleCategory('X')]`, not
`[RuleCategoryAttribute('X')]`. That shorthand resolves through the type-accelerator table using the short
name (`RuleCategory`), which nothing registers by default - a plain `class RuleCategoryAttribute : ...`
declaration only makes the full name resolvable via normal CLR/PowerShell class lookup, not the `Attribute`
-suffix-stripped shorthand, for a consumer outside the declaring file/scope. The dev-mode loader's own
accelerator registration (ADR-0002) only ever registered the class's literal declared name
(`RuleCategoryAttribute`), never the short alias, and relied on `.psm1` dot-invoke scoping quirks to make
the shorthand resolve in-process; `Build-Module`'s concatenation has no equivalent step at all.

**Fix:** added `source/AnalyzerRules/suffix.ps1`, appended to the built module via `ModuleBuilder`'s
`-Suffix` parameter (set from `.build.ps1`'s `generateBuildConfig` task, mirroring `../PSMarkdig`'s
`Suffix = 'suffix.ps1'` pattern). It registers both `RuleCategoryAttribute` and the `Attribute`-suffix-
stripped short name (`RuleCategory`) as type accelerators, and tears them down via `$Module.OnRemove` -
guarded with a `$null -ne $Module` check, since the dev-mode loader dot-sources this same file directly
(no `Module` context) and already manages its own accelerators.

### Bug 3 - short type names in attribute arguments (`[OutputType([Foo])]`) need `using namespace` to resolve *at the right time*

`New-Correction.ps1`'s `[OutputType([CorrectionExtent])]` used the short name of a PSScriptAnalyzer type
(`Microsoft.Windows.PowerShell.ScriptAnalyzer.Generic.CorrectionExtent`), relying on a `using namespace`
statement. Confirmed by direct repro: a `using namespace`-qualified short name inside an *attribute
argument* fails to resolve for a function invoked from an `Import-Module`-loaded `.psm1`, even with the
`using namespace` present in the same file, while the identical short name resolves fine when referenced
*inside a function body* (e.g. `[CorrectionExtent]::new(...)`), or when the whole file is dot-sourced
instead of imported as a module. Ordinary type usage elsewhere in this codebase (e.g. `[BreakStatementAst]`
as a parameter type) was not observed to have this problem - it appears specific to attribute-argument
position.

**Fix:** fully qualified the type in the one place it mattered -
`[OutputType([Microsoft.Windows.PowerShell.ScriptAnalyzer.Generic.CorrectionExtent])]`.

### Bug 4 (found while fixing bug 3) - empty/single-item `List[T]` unrolls on pipeline output

Once bugs 1-3 were fixed, a new failure appeared at the same 109-test count:
`RuntimeException: You cannot call a method on a null-valued expression`, at
`Format-KeywordCase.ps1`'s `[void]$results.Add($record)`. `New-DiagnosticRecordCollection` built a
`List[DiagnosticRecord]` and returned it as the last statement in the function body. PowerShell's pipeline
unrolls any `IEnumerable` return value - an empty list becomes `$null`, not an empty collection - so
`$results = New-DiagnosticRecordCollection` was `$null` before any item was ever added.
`New-CorrectionCollection.ps1` (same codebase, same `Collection[T]`-returning shape) already had the
correct fix in place (`Write-Output $collection -NoEnumerate`); `New-DiagnosticRecordCollection.ps1` simply
never got the same treatment.

**Fix:** applied the identical `Write-Output $collection -NoEnumerate` pattern to
`New-DiagnosticRecordCollection.ps1`, matching `New-CorrectionCollection.ps1`'s existing style exactly.

## Consequences

- `Invoke-Build Test`: 1494 passed, 0 failed, 0 skipped (previously 1058 passed / 109 failed / 327
  skipped - the skips were downstream collateral of bug 4, not independent gaps).
- `AGENTS.md`'s "Known failing tests" section and [ADR-0002](0002-generic-source-module-loader.md)'s open
  "not root-caused" note are now stale and are updated/removed alongside this ADR.
- The built module now carries an explicit accelerator-registration step (`suffix.ps1`) that the dev-mode
  loader does not need and must not duplicate - any **new** custom `Attribute` subclass added to
  `classes/` needs a corresponding entry added to `suffix.ps1`'s `$script:__attributeTypesToAccelerate`
  list, or its short-name attribute shorthand will silently fail to resolve in the *built* module only
  (dev-mode will keep working, masking the gap until `Invoke-Build Test` is run).
- Any **new** `[OutputType(...)]` (or other attribute-argument) reference to a type from an external
  assembly (not a module-local `class`/`enum`) should use the type's fully-qualified name, not rely on
  `using namespace`, to avoid repeating bug 3.
- Any **new** function that constructs and returns a `.NET` collection type (`List[T]`, `Collection[T]`,
  etc.) as its last statement must return it via `Write-Output $collection -NoEnumerate`, not a bare
  trailing expression, to avoid repeating bug 4.

## Alternatives considered

- **Theory (disproven):** that renaming `.psm1` -> `.ps1` for `classes/`/`enum/` alone would fix
  everything. It fixed bug 1 only; bugs 2-4 were independent and required separate fixes. Recorded here so
  the disproven theory isn't re-litigated.
- **Alternative to `suffix.ps1`:** modifying `Build-Module`'s behavior or `SourceDirectories` ordering
  instead. Rejected - `ModuleBuilder`'s `-Suffix` parameter is the documented extension point for exactly
  this kind of post-concatenation code, and `../PSMarkdig` already establishes the convention.

## Notes

- See
  [history/2026-12-12-keywordcase-test-failure-investigation.md](../history/2026-12-12-keywordcase-test-failure-investigation.md)
  for the investigative trail - the order bugs were found in, dead ends (a disproven early repro result),
  and an open question about why attribute-argument-position type resolution behaves differently from
  ordinary usage under `Import-Module`.
- Confirmed via isolated `.psm1`/`Import-Module` repros (not committed to this repo) that: (a) attribute
  shorthand resolution for a custom `Attribute` subclass requires a type accelerator registered under the
  *short* name specifically, not just the class's own declared name; (b) that requirement is unique to
  attribute-shorthand resolution - ordinary `[ClassName]::new(...)`/parameter-type usage of the same class
  does not need it; (c) `[OutputType([ShortName])]` with `using namespace` present behaves differently when
  dot-sourced vs. `Import-Module`-loaded, even for the same file content.
