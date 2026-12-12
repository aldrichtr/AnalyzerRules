function Measure-ParameterPosition {
    <#
    .SYNOPSIS
        Flags parameter Position attributes that don't start at 0.
    .DESCRIPTION
        PSScriptAnalyzer custom rule that checks all functions/cmdlets in a script
        and reports a warning if the lowest Position value is not 0.
    #>
    [CmdletBinding()]
    [OutputType([Microsoft.Windows.PowerShell.ScriptAnalyzer.Generic.DiagnosticRecord[]])]
    param(
        [Parameter(Mandatory)]
        [System.Management.Automation.Language.ScriptBlockAst]$ScriptBlockAst
    )

    $results = [System.Collections.Generic.List[Microsoft.Windows.PowerShell.ScriptAnalyzer.Generic.DiagnosticRecord]]::new()

    # Find all function definitions
    $functions = $ScriptBlockAst.FindAll({
        param($ast)
        $ast -is [System.Management.Automation.Language.FunctionDefinitionAst]
    }, $true)

    foreach ($function in $functions) {
        if (-not $function.Body.ParamBlock) { continue }

        # Collect all explicit Position values in this function
        $positions = @()

        foreach ($param in $function.Body.ParamBlock.Parameters) {
            foreach ($attr in $param.Attributes) {
                if ($attr.TypeName.GetReflectionType() -ne [System.Management.Automation.ParameterAttribute]) {
                    continue
                }

                foreach ($namedArg in $attr.NamedArguments) {
                    if ($namedArg.ArgumentName -eq 'Position') {
                        $positions += [PSCustomObject]@{
                            Value  = $namedArg.Argument.SafeGetValue()
                            Extent = $namedArg.Extent
                        }
                    }
                }
            }
        }

        if ($positions.Count -eq 0) { continue }

        $minPosition = ($positions | Sort-Object Value | Select-Object -First 1)

        if ($minPosition.Value -ne 0) {
            $result = [Microsoft.Windows.PowerShell.ScriptAnalyzer.Generic.DiagnosticRecord]@{
                Message  = "Function '$($function.Name)': Parameter positions should start at 0, but the lowest is $($minPosition.Value)."
                Extent   = $minPosition.Extent
                RuleName = 'Measure-ParameterPosition'
                Severity = 'Warning'
            }
            $results.Add($result)
        }
    }

    return $results.ToArray()
}