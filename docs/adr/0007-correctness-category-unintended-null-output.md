# 0007. New `Correctness` rule category; `Measure-UnintendedNullOutput` flags `return $null`

- Status: Accepted
- Date: 2026-12-15
- Deciders: Timothy Aldrich

## Context

While diagnosing crashes in `Format-KeywordCase.ps1` and `Format-TypeOperator.ps1` (both used
`return $null` to mean "no violation found"), we root-caused a general PowerShell pipeline-semantics
footgun: `return` (bare) exits a function emitting **zero** pipeline objects, but `return $null` exits
emitting **one** pipeline object whose value happens to be `$null`. A caller (including
PSScriptAnalyzer's own custom-rule engine, which expects a rule function to emit zero or more
`DiagnosticRecord` objects) that receives that phantom one-item result and then reads a property off
it (e.g. `.Message`) crashes, or more subtly just miscounts ("found 1 result" when there were none).

This is a correctness/reliability bug, not a formatting concern (`FormatAndStyle`) and not a
naming/structure conformance check (`Conformance`, today's two rules there -
`Measure-FunctionNameMatchesFileName`, `Measure-ParameterPosition` - are both about shape/naming) and
not a performance anti-pattern (`Performance`, scaffolded but empty). None of the five existing
categories (`FormatAndStyle`, `Conformance`, `HelpAndDocumentation`, `ManifestsAndData`, `Performance`)
fit a rule whose purpose is "this code emits something other than what the author almost certainly
intended."

## Decision

- Add a sixth top-level rule category, **`Correctness`**, under `source/AnalyzerRules/public/Correctness/`,
  scoped to runtime-behavior footguns - unintended pipeline output, accidental side effects, and similar
  patterns where the code's shape doesn't match its apparent intent - as distinct from `FormatAndStyle`
  (cosmetic), `Conformance` (naming/structure), and `Performance` (efficiency).
- First rule in the category: **`Measure-UnintendedNullOutput`**
  (`source/AnalyzerRules/public/Correctness/Measure-UnintendedNullOutput.ps1`). Scope is intentionally
  narrow for v1: it flags only a `ReturnStatementAst` whose piped expression is the literal `$null`
  variable (`return $null`). It does **not** flag bare `return` (no violation), `return <other value>`
  (no violation), or a trailing bare `$null` as the last statement of a scriptblock with no `return`
  keyword at all (same phantom-output bug, but out of scope for v1 - see "Consequences").
- Tagged `[RuleCategory('Correctness')]` (single category, no stacking - unlike the keyword-case rules,
  this isn't part of a broader/narrower settings hierarchy today).
- Follows the existing `Measure-*` rule shape (see
  `source/AnalyzerRules/public/Conformance/Measure-FunctionNameMatchesFileName.ps1`): takes a
  `[ScriptBlockAst]$ScriptBlockAst`, uses `Select-RuleViolation -Recurse` (the `-Recurse` is required
  here - a `return $null` lives inside a function body, itself a nested `ScriptBlockAst`, which
  `Ast.FindAll` won't descend into without it) with a predicate matching
  `ReturnStatementAst` nodes whose single pipeline element's expression is a `VariableExpressionAst`
  named `null`, and builds `DiagnosticRecord`s via the shared `New-DiagnosticRecord`/
  `New-DiagnosticRecordCollection` helpers.

## Consequences

- A new `Correctness` category exists for this and future runtime-behavior-footgun rules, without
  overloading `Conformance` (naming/structure) or `Performance` (efficiency) with a meaning they don't
  currently carry.
- v1 scope deliberately does not cover "a bare `$null` as the last statement in a function/scriptblock
  with no `return` keyword" (e.g. `function Foo { $null }`), which emits the same phantom pipeline item
  via a different AST shape (no `ReturnStatementAst` at all - just a trailing `PipelineAst`/
  `CommandExpressionAst`). That is a real instance of the same underlying bug class and is a reasonable
  follow-up Topic under `Correctness`, but finding "the last executed statement on every code path" is
  materially harder (branches, loops, `try/catch`) than matching a `ReturnStatementAst`, so it's
  deferred rather than attempted in the same rule.
- No settings/configuration surface was added for this rule (unlike the keyword-case rules' `Case`/
  `Enable` settings) - there's no sensible "configuration" for "don't emit a phantom `$null`," so it's
  unconditional once the category/rule exists. If that turns out to be wrong (e.g. a real codebase wants
  to suppress it for a specific file), standard PSScriptAnalyzer suppression (`ExcludeRules` in settings,
  or `[SuppressMessage(...)]` at the call site) already covers that without any extra work here.
- See `docs/history/2026-12-15-return-vs-return-null.md` for the fuller pipeline-semantics explanation
  that motivated this rule, and the `AnalyzerRules` fixes
  (`fix/parameterblock-selectrulename` branch, not yet merged as of this ADR) to
  `Format-KeywordCase.ps1`/`Format-TypeOperator.ps1` that removed the two real instances of this bug from
  this module's own source.

## Alternatives considered

- **Force it into `Conformance`:** rejected - `Conformance`'s two existing rules are both naming/structure
  checks (`Measure-FunctionNameMatchesFileName`, `Measure-ParameterPosition`); stretching that category to
  also mean "any kind of code smell" would make it a catch-all with no coherent definition.
- **Broader v1 scope (also catch trailing bare `$null`):** rejected for v1 - correctly identifying "the
  last statement executed on every code path through a scriptblock" requires reasoning about branches,
  loops, and exception handling that a single AST-shape predicate (as used by every other rule in this
  module so far) doesn't capture. Narrow and precise now; broaden later as a separate Topic if warranted.

## Notes

- Test: `tests/AnalyzerRules/Correctness/Measure-UnintendedNullOutput.Tests.ps1`.
- Roadmap: `docs/ROADMAP.md` "Rule categories" section, new `Correctness` Group.
