# 0001. `[RuleCategory(...)]` attribute + rule -> category -> `FormatKeywords` settings fallback

- Status: Accepted
- Date: 2026-12-12
- Deciders: Timothy Aldrich

## Context

Every rule function in this module (`Format-*`/`Measure-*` under `source/AnalyzerRules/public/`) needs a
way to resolve PSScriptAnalyzer settings for itself without each rule re-implementing lookup/merge logic.
PSScriptAnalyzer settings files are flat hashtables keyed by rule name, but this module's rules are
organized hierarchically - e.g. `Format-BreakStatement`, `Format-ContinueStatement`, and
`Format-ReturnStatement` all format a single keyword and conceptually belong to a `FormatBranchingStatement`
category, which itself belongs to the broader `FormatKeyword`/`FormatKeywords` concept. Users should be able
to configure case at any of those levels without duplicating settings per function.

`source/AnalyzerRules/classes/RuleCategoryAttribute.psm1` already existed with `Settings()`/
`Settings(hashtable)` methods and two `TODO` comments (`TODO[epic=Testing]`, `TODO[epic=Settings]`) flagging
that the settings hierarchy wasn't documented anywhere.

## Decision

- Tag every rule function with one or more custom `[RuleCategory('Name')]` attributes (class in
  `source/AnalyzerRules/classes/RuleCategoryAttribute.psm1`, registered as a type accelerator by the module
  loader - see [ADR-0002](0002-generic-source-module-loader.md)).
- Rules that format a single keyword stack **two** `[RuleCategory(...)]` attributes: a broad one
  (`FormatKeyword`) and a specific one naming the keyword's semantic group (e.g.
  `FormatBranchingStatement`, `FormatExceptionHandler`, `FormatIterationControl`, `FormatConditional`,
  `FormatTypeStructure`, `FormatVisibility`, `FormatParameterKeyword`, `FormatNamedBlock`). See
  `Format-BreakStatement.ps1`, `Format-CatchClause.ps1`, etc. under
  `source/AnalyzerRules/public/FormatAndStyle/Keywords/`.
- Settings resolve through `Get-RuleSetting`/`Add-RuleSetting`
  (`source/AnalyzerRules/private/Settings/`), backed by `[Helper]::Instance.GetRuleArguments()`
  (PSScriptAnalyzer's own settings store), in **this precedence** (documented concretely in
  `Format-KeywordCase.ps1`, the shared engine every keyword-case `Format-*` rule delegates to):
  1. **Rule-level** setting, keyed by the function's short name (e.g. `BreakStatement` for
     `Format-BreakStatement`, via `Format-RuleName`/`Select-ShortName`) - highest priority, can disable
     (`Enable = $false`) or override `Case` outright.
  2. **Category-level** setting, keyed by the specific `[RuleCategory(...)]` name passed in the rule's
     `KeywordMap` (e.g. `FormatBranchingStatement`).
  3. **Top-level `FormatKeywords`** fallback - applies to every keyword-case rule that doesn't have a more
     specific setting.
- Function names (`Verb-Noun`) are converted to the short settings-key name used for lookups by
  `Format-RuleName.ps1` (e.g. `Format-TrapStatement` -> `TrapStatement`; `Format-LanguageComponent` ->
  `FormatLanguageComponent`, since the verb's leading word is itself meaningful for some names - see that
  file's `.NOTES`). `Select-ShortName.ps1` is a thin pipeline wrapper around it.

## Consequences

- A single settings file can configure a whole family of rules at once (`FormatKeywords = @{ Case =
  'lower' }`) without authors needing to enumerate every `Format-*` function, while still allowing
  per-category or per-rule overrides when needed. See
  `tests/AnalyzerRules/FormatAndStyle/Keywords/data/*.TestData.psd1` for concrete examples of all three
  levels.
- The hierarchy is currently implemented/duplicated by hand inside `Format-KeywordCase.ps1`; a rule
  category that *isn't* a keyword-case rule (e.g. `Format-ParameterBlock`, `Format-TypeOperator`) does not
  automatically get this same three-level resolution - each new rule *shape* needs either to reuse
  `Format-KeywordCase`-style delegation or implement its own resolution against `Get-RuleSetting`.
- `RuleCategoryAttribute.Settings()`/`Settings(hashtable)` exist as a convenience API but aren't yet
  exercised by tests (the first `TODO` on the class). Follow-up: add unit tests under
  `tests/AnalyzerRules/` for the attribute itself, not just the rules that use it.
- Resolves the second `TODO` on `RuleCategoryAttribute.psm1` ("document the settings hierarchy") - this ADR
  is that documentation; the class comment can now point here instead of carrying its own prose.

## Alternatives considered

- **Flat per-function settings only** (no category rollup): rejected - would force every sibling rule
  (e.g. all iteration-control keywords) to be configured individually, defeating the purpose of grouping
  related `Format-*` functions under a shared category.
- **A single `[RuleCategory]` per function** (no stacking): considered, but the keyword rules need to be
  discoverable both as "a keyword-formatting rule" (broad, for tooling/listing) and as "a specific kind of
  keyword" (narrow, for settings) - one attribute can't carry both without conflating the two concerns, so
  stacking two attributes was kept.

## Notes

- See `source/AnalyzerRules/private/Attributes/Get-RuleCategory.ps1` /
  `Get-RuleAttribute.ps1` for how a rule's categories are introspected at runtime (used by any future
  settings-presets/listing tooling).
