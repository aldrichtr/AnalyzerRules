# 0002. Generic "source module template" loader

- Status: Accepted
- Date: 2026-12-12
- Deciders: Timothy Aldrich

## Context

`source/AnalyzerRules/AnalyzerRules.psm1` is the module's `RootModule`. Rather than hand-maintaining a list
of `.ps1`/`.psm1`/`.psd1` files to dot-source/import, the file is a generic, project-agnostic "source
module template" (currently versioned internally as `0.7.3`, see the `$private:templateInfo` header) that
walks a fixed set of source directories and loads whatever it finds. This loader is not AnalyzerRules
code - it's a reusable pattern copied across the author's sibling module projects.

## Decision

- The loader walks `enum/`, `classes/`, `private/`, `public/` (in that order) under
  `source/AnalyzerRules/`, recursively, picking up every `.ps1`, `.psm1`, and `.psd1` file.
- Within each directory, files load in the alphabetical order `Get-ChildItem` returns, **unless** a
  `LoadOrder.txt` file exists next to `AnalyzerRules.psm1`. If present, it lists relative file paths (one
  per line; blank lines and `#`-comment lines ignored) in the desired load order; any files not listed are
  then loaded afterward in the default alphabetical order.
- File-type handling:
  - `.ps1` files are dot-sourced (`. $file`).
  - `.psm1` files are loaded via a generated `using module $filePath` scriptblock, and their base name is
    registered as a PowerShell type accelerator (so `[RuleCategoryAttribute]`/`[StringCase]`-style classes
    and enums defined in `classes/`/`enum/` are usable unqualified elsewhere in the module and in
    consuming code/tests). Type accelerators are torn down again in `OnRemove` when the module is removed.
  - `.psd1` files are `Import-Module`-d.
  - A `prefix.ps1`/`suffix.ps1` at the module root, if present, are dot-sourced before/after the main load
    loop respectively.
- There is **no manually maintained export list** - `FunctionsToExport = '*'` in the manifest, and adding
  a new rule function is just "drop the `.ps1` file in the right folder."
- Optional `formats/*.Formats.ps1xml` and `types/*.Types.ps1xml` are appended via
  `Update-FormatData`/`Update-TypeData` if present.
- `$env:__PSMODULE_DEBUG` (matching the module name, `$true`, or `'all'`) turns on `$DebugPreference =
  'Continue'` for the duration of the load, restoring the prior preference variables afterward.

## Consequences

- Adding a new `Measure-*`/`Format-*` rule, a new `enum`, or a new private helper requires no edits to
  `AnalyzerRules.psm1` or the manifest's export list - just place the file under the matching top-level
  directory. This is why `source/AnalyzerRules/public/HelpAndDocumentation/`,
  `ManifestsAndData/`, and `Performance/` currently exist as empty `.gitkeep`-only placeholders: they're
  pre-staged category directories, not yet populated, and need no loader changes once rules are added.
  Same for `private/Ast/` as new AST helpers are added.
- Because the loader is a shared template (not bespoke to this module), bug fixes or improvements
  typically originate in a sibling project and get ported over, rather than being designed from scratch
  here; `AGENTS.md` already calls this out explicitly ("a generic 'source module template' loader (not
  AnalyzerRules-specific code)").
- Load order is normally not load-bearing (alphabetical, independent `.ps1` files calling each other only
  at invocation time, not at parse time), but `classes/`/`enum/` loading before `private/`/`public/` matters
  for type accelerators like `[RuleCategoryAttribute]` and `[StringCase]` to exist before rule functions
  that use them as attribute/parameter types are dot-sourced. `LoadOrder.txt` exists as an escape hatch if
  alphabetical order ever stops being sufficient, but none is currently needed/present in this module.
- A known, separate, module-load-order issue (`Unable to find type [CorrectionExtent]` in
  `KeywordCase.Tests.ps1`, documented in `AGENTS.md`'s "Known failing tests" section) has not been root-caused
  as of this writing; it may or may not be related to this loader's behavior under test harnesses that
  import the module differently than normal (e.g. re-importing after PSScriptAnalyzer is already loaded).
  Not assumed to be caused by this ADR's decision without further investigation.

## Alternatives considered

- **Explicit `FunctionsToExport` list + explicit dot-source list in the `.psm1`:** the conventional
  ModuleBuilder/"full" module layout. Rejected for the *source/dev* module (this file) because it would
  require editing the loader every time a rule is added, which this project's sibling modules all avoid;
  the **built/staged** module (via `ModuleBuilder`'s `Build-Module`, see
  [ADR-0004](0004-git-tag-semver-versioning.md)) does concatenate/flatten source differently and is a
  separate concern from this dev-time loader.

## Notes

- This loader long predates the roadmap/ADR work in this PR; it is documented here retroactively because
  it is a decision embedded in the code (not something newly designed), per `AGENTS.md`'s "Module source
  layout" section.
