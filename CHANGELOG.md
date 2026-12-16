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

