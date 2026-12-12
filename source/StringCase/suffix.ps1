
# Registers [StringCase] as a type accelerator so it resolves for code outside this module
# (e.g. AnalyzerRules' Format-KeywordCase.ps1/Format-TypeOperator.ps1, which reference
# [StringCase] directly). A class/enum defined inside a module's own concatenated .psm1 is only
# visible within that module's session state by default - the dev-mode loader papers over this
# by registering every discovered class/enum as a global type accelerator (see
# AnalyzerRules.psm1/StringCase.psm1's "Add Type Accelerators" section), but ModuleBuilder's
# Build-Module has no equivalent step, so a built module needs its own suffix.ps1 to do it. See
# docs/adr/0002-generic-source-module-loader.md and
# docs/adr/0005-build-time-type-resolution-fixes.md.
$script:__typeAcceleratorClass = [psobject].Assembly.GetType('System.Management.Automation.TypeAccelerators')
$script:__typesToAccelerate = @('StringCase')
$script:__acceleratorsAdded = [System.Collections.ArrayList]::new()

foreach ($private:name in $script:__typesToAccelerate) {
  if ($private:name -notin $script:__typeAcceleratorClass::Get.Keys) {
    $private:type = $private:name -as [System.Type]
    $null = $script:__typeAcceleratorClass::Add($private:name, $private:type)
    [void]$script:__acceleratorsAdded.Add($private:name)
  }
}

$private:acceleratorsAdded = $script:__acceleratorsAdded
$private:typeAcceleratorClass = $script:__typeAcceleratorClass
$private:module = $MyInvocation.MyCommand.ScriptBlock.Module
if ($null -ne $private:module) {
  # Only built modules (RootModule context) have a Module to hang OnRemove off of. The
  # dev-mode loader dot-sources this file directly (no Module), and already removes its own
  # accelerators itself - see StringCase.psm1's `finally` block.
  $private:module.OnRemove = {
    foreach ($private:name in $private:acceleratorsAdded) {
      $null = $private:typeAcceleratorClass::Remove($private:name)
    }
  }.GetNewClosure()
}
