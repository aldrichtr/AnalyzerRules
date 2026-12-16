
using namespace Microsoft.Windows.PowerShell.ScriptAnalyzer.Generic
using namespace System.Management.Automation.Language

function Measure-UnintendedNullOutput {
  <#
  .SYNOPSIS
    Flags `return $null`, which emits one pipeline object (the value $null), not zero.
  .DESCRIPTION
    `return` (bare) exits a function/scriptblock emitting zero pipeline objects. `return $null`
    exits emitting exactly one pipeline object whose value happens to be `$null` - the caller sees
    a 1-item result, not "nothing." Code that intends "no output" (e.g. a PSScriptAnalyzer custom
    rule signaling "no violation found") but writes `return $null` instead of bare `return` ends up
    emitting a phantom item, which can crash or misbehave downstream (e.g. `.Count -eq 1` instead of
    `0`, or a caller dereferencing a property on that phantom `$null`).

    This rule only flags a `return` statement whose piped expression is the literal `$null` variable.
    It does not flag `return` with no expression, and it does not (yet) flag other ways of
    emitting a phantom `$null` (e.g. a bare `$null` as the last statement in a scriptblock).
  .INPUTS
    [System.Management.Automation.Language.ScriptBlockAst]
  .OUTPUTS
    [Microsoft.Windows.PowerShell.ScriptAnalyzer.Generic.DiagnosticRecord[]]
  #>
  [RuleCategory('Correctness')]
  [OutputType([Microsoft.Windows.PowerShell.ScriptAnalyzer.Generic.DiagnosticRecord[]])]
  [CmdletBinding()]
  param(
    [Parameter(Mandatory)]
    [ValidateNotNullOrEmpty()]
    [ScriptBlockAst]$ScriptBlockAst
  )
  process {
    $self = $MyInvocation.MyCommand
    $ruleName = $self | Select-ShortName

    $predicate = {
      param([Ast]$Ast)
      if ($Ast -isnot [ReturnStatementAst]) { return $false }
      $elements = $Ast.Pipeline.PipelineElements
      if ($elements.Count -ne 1) { return $false }
      $expression = ${elements}?[0]?.Expression
      ($expression -is [VariableExpressionAst]) -and ($expression.VariablePath.UserPath -eq 'null')
    }

    # -Recurse: a `return $null` typically lives inside a function body, which is itself a
    # nested ScriptBlockAst - without -Recurse, Select-RuleViolation won't descend into it.
    $violations = $ScriptBlockAst | Select-RuleViolation -Filter $predicate -Recurse

    if ($violations.Count -eq 0) { return }

    $results = New-DiagnosticRecordCollection

    foreach ($violation in $violations) {
      $recordOptions = @{
        RuleName = $ruleName
        Extent   = $violation.Extent
        Message  = "'return `$null' emits one pipeline object (the value `$null), not zero. " +
          "Use bare 'return' if the intent is to emit nothing."
      }
      [void]$results.Add((New-DiagnosticRecord @recordOptions))
    }

    return $results
  }
}
