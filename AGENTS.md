# AGENTS.md

## What this is

`AnalyzerRules` is a PowerShell module of **custom PSScriptAnalyzer rules**
covering format/style/coding conventions. The module source lives at
`source/AnalyzerRules`; the built/staged module ends up at
`stage/AnalyzerRules/<version>/`.

## Build / test commands

Uses `InvokeBuild` (`.build.ps1`), `ModuleBuilder`, and `PsdKit`. Required
modules are listed in `requirements.psd1` (not a standard manifest format —
it's consumed by an external installer, "stitch").

```powershell
Invoke-Build Build   # stages module -> ./stage/AnalyzerRules/<version>/
Invoke-Build Test    # runs Build first, then the test suite
Invoke-Build Clean   # removes ./stage and ./out
```

`Invoke-Build Test` delegates to an **external, non-repo** script:
`%APPDATA%\DevKit\tools\runTests.ps1` (part of a personal dev-kit tool
called "stitch", installed via `requirements.psd1`). That script and its
Pester config (`pester/unittests.config.psd1` in the same DevKit folder,
`Path = './tests'`) are not part of this repo and may not exist in other
environments. If `Invoke-Build Test` fails with "file not found" for
`runTests.ps1`, the dev-kit isn't installed — that's an environment gap,
not a code problem.

Do **not** try to `Invoke-Pester` directly against `./tests` without first
importing both `PSScriptAnalyzer` and the staged `AnalyzerRules.psd1` into
the session — the custom `[RuleCategory(...)]` attribute used on every rule
function requires the module (which registers it as a type accelerator) to
already be loaded, or every test errors with
`Cannot find the type for custom attribute 'RuleCategory'`.

## Test framework: Pester 6, not Pester 5/legacy

Tests use the **Pester 6 assertion DSL** (`Should-Be`, `Should-BeNull`,
`Should-HaveType`, `Should-BeLikeString`, `Should-NotBeNull`, ...), not the
legacy `Should -Be` operator syntax. Both Pester 6.2.0 and 3.4.0 may be
installed on a given machine — make sure Pester 6 is what actually loads.

`tests/CodeQuality.Tests.ps1` is a **quality gate**, not a unit test: it
parses every `source/*/public|private/**/*.ps1` file and runs
`Invoke-ScriptAnalyzer` against it, tagged `'cq','code-quality'`. Use
`-ExcludeTag 'cq'` to skip it when iterating on unit tests.

## Known failing tests (current branch state)

As of this writing, `Invoke-Build Test` reports **109 failures**, all in
`tests/AnalyzerRules/FormatAndStyle/Keywords/KeywordCase.Tests.ps1`, with
`RuntimeException: Unable to find type [CorrectionExtent]` thrown from
`Format-KeywordCase.ps1` (inside `New-Correction`, which constructs a
`[Microsoft.Windows.PowerShell.ScriptAnalyzer.Generic.CorrectionExtent]`).
The type resolves fine when PSScriptAnalyzer is imported standalone, so
this looks like a module-load-order issue specific to that test file/task,
not a missing dependency. Root cause not confirmed — don't assume new
failures elsewhere are related to this one without checking.

## Module source layout

`source/AnalyzerRules/AnalyzerRules.psm1` is a generic "source module
template" loader (not AnalyzerRules-specific code) that auto-loads, in
order, everything under `enum/`, `classes/`, `private/`, `public/`
(alphabetically within each, unless a `LoadOrder.txt` exists). `.ps1` files
are dot-sourced, `.psm1` files are `using module`-d, `.psd1` files are
`Import-Module`-d. There's no manually maintained export list to edit when
adding a function — just drop the file in the right folder.

## Rule conventions specific to this repo

- Every rule function is tagged with a custom `[RuleCategory('Name')]`
  attribute (class in `source/AnalyzerRules/classes/RuleCategoryAttribute.psm1`).
- Settings for a rule are resolved hierarchically by
  `Get-RuleSetting` (`source/AnalyzerRules/private/Settings/Get-RuleSetting.ps1`):
  **rule-level setting → category-level setting → top-level `FormatKeywords`
  fallback**.
- Rule function names (`Verb-Noun`) are converted to short settings-key
  names by `Format-RuleName.ps1` (e.g. `Format-TrapStatement` →
  `FormatExceptionHandler` category key) — if you're hunting for where a
  settings key name comes from, start there, not in the rule file itself.

## Settings files (don't confuse these)

- `PSScriptAnalyzerSettings.psd1` — analyzer settings for linting *this
  repo's own source* (used by the `cq` code-quality tests and normal
  editor/CI linting).
- `ESCSSettings.psd1` — config for an external refactoring/code-gen tool
  ("ESCS"), unrelated to PSScriptAnalyzer itself; defines module paths and
  refactor behaviors like splat-expression generation.

## Formatting

`.editorconfig` enforces 2-space indentation, LF line endings, trailing
whitespace trimmed, final newline required. The 108-column ruler in
`AnalyzerRules.code-workspace` is the intended line-length guideline.
