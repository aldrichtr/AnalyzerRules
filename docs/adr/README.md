# Architecture Decision Records

Durable records of significant architecture/design decisions for AnalyzerRules - what we've **done** and
what we **will do**. Lightweight **Michael Nygard** format.

## Convention

- File name `NNNN-title.md`; zero-padded 4-digit number; kebab-case title; append-only numbering.
- `0000-template.md` is the template.
- **Status:** `Proposed` | `Accepted` | `Deprecated` | `Superseded by ADR-NNNN`. Decisions aren't edited to
  rewrite history; supersede with a new ADR. (Roadmap status `[x]`/`[ ]` lives in `docs/ROADMAP.md`.)
- Keep `Context`, `Decision`, `Consequences`. Add `Alternatives considered`, `Notes`, links.
- Cite code paths (`source/AnalyzerRules/...`), `docs/ROADMAP.md`, `AGENTS.md`, PRs.

## Index

|                             #                              | Title                                                                                    | Status   |
| :----------------------------------------------------------: | :---------------------------------------------------------------------------------------- | :------- |
|          [0001](0001-rulecategory-settings-hierarchy.md)   | `[RuleCategory(...)]` attribute + rule -> category -> `FormatKeywords` settings fallback | Accepted |
|          [0002](0002-generic-source-module-loader.md)      | Generic "source module template" loader (`enum`/`classes`/`private`/`public`, alphabetical, optional `LoadOrder.txt`) | Accepted |
|          [0003](0003-pester-6-assertion-dsl.md)             | Pester 6 `Should-*` assertion DSL, not legacy `Should -Be`                                | Accepted |
|          [0004](0004-git-tag-semver-versioning.md)          | SemVer computed at build time from git tags (`git describe`); `ModuleVersion` not hand-edited | Accepted |
|          [0005](0005-build-time-type-resolution-fixes.md)   | Build-time type resolution fixes: `.ps1` classes/enums, attribute-shorthand accelerators, `[OutputType]` qualification, `-NoEnumerate` collections | Accepted |
|          [0006](0006-stringcase-sibling-source-module.md)   | Split `StringCase` into its own sibling source module (`source/StringCase/`), `RequiredModules` + cross-module type-accelerator `suffix.ps1` | Accepted |
|          [0007](0007-correctness-category-unintended-null-output.md) | New `Correctness` rule category; `Measure-UnintendedNullOutput` flags `return $null` | Accepted |
