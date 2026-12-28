# Changelog
All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]
### Added
- Initial release
- New `Correctness` rule category; `Measure-UnintendedNullOutput` flags `return $null` (which emits one
  pipeline object, not zero). See
  [ADR-0007](docs/adr/0007-correctness-category-unintended-null-output.md).

### Changed
- `StringCase` split out of `source/AnalyzerRules` into its own sibling source module,
  `source/StringCase/` (own manifest/GUID), with `AnalyzerRules` depending on it via
  `RequiredModules`. No change to the module's public surface. See
  [ADR-0006](docs/adr/0006-stringcase-sibling-source-module.md).

### Fixed
- `Format-ParameterBlock` called a nonexistent `Select-RuleName`; fixed to call `Select-ShortName`,
  the function every other rule uses.
- `Format-ParameterBlock` called a nonexistent `New-PSSADiagnosticRecord`; fixed to call
  `New-DiagnosticRecord`, the actual helper.
- `Format-ParameterBlock` called `Get-Indent -Argument`, a parameter that doesn't exist on
  `Get-Indent`; fixed both call sites to use `-AtText`.
- `Format-TypeOperator` referenced `$TrapStatementAst`, a copy-paste leftover from a different rule;
  fixed to use its own bound parameter, `$CommandAst`.
- `Format-KeywordCase` and `Format-TypeOperator` used `return $null` for "no violation found," which
  emits one pipeline object (the value `$null`), not zero - crashing any caller (including
  PSScriptAnalyzer's own custom-rule engine) that expects zero-or-more `DiagnosticRecord` objects and
  instead gets one that *is* `$null`. Fixed four call sites (two in each function) to use bare
  `return`. See `docs/history/2026-12-15-return-vs-return-null.md` and
  [ADR-0007](docs/adr/0007-correctness-category-unintended-null-output.md) (new `Measure-UnintendedNullOutput`
  rule added separately to catch this pattern going forward).

All six bugs were found while running this module's own custom rules (via `CustomRulePath` pointed at
the built manifest) against a sibling project (`PSMarkdig`) - every one of them previously went
undetected because nothing had exercised these code paths end-to-end before.

