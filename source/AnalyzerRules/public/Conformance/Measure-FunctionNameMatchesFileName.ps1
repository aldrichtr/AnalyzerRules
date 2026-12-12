

function Measure-FunctionNameMatchesFileName {
  [CmdletBinding()]
  [OutputType([Microsoft.Windows.PowerShell.ScriptAnalyzer.Generic.DiagnosticRecord[]])]
  param(
    [Parameter(Mandatory)]
    [ValidateNotNullOrEmpty()]
    [System.Management.Automation.Language.ScriptBlockAst]$ScriptBlockAst
  )
  process {
    $filePath = $ScriptBlockAst.Extent.File   # <-- the path is here
    if ([string]::IsNullOrEmpty($filePath)) { return }   # parsed from a string, no file

    $expectedName = [System.IO.Path]::GetFileNameWithoutExtension($filePath)

    $ScriptBlockAst.FindAll(
      { param($a) $a -is [System.Management.Automation.Language.FunctionDefinitionAst] },
      $false
    ) | ForEach-Object {
      if ($_.Name -ne $expectedName) {
        [Microsoft.Windows.PowerShell.ScriptAnalyzer.Generic.DiagnosticRecord]@{
          Message  = "Function '$($_.Name)' does not match file name '$expectedName'"
          Extent   = $_.Extent
          RuleName = $PSCmdlet.MyInvocation.InvocationName
          Severity = 'Warning'
        }
      }
    }
  }
}
