
# Registers type accelerators for custom [Attribute] subclasses so their short-name
# attribute-shorthand (e.g. [RuleCategory('X')] instead of [RuleCategoryAttribute('X')])
# resolves correctly when functions are called from outside this module. ModuleBuilder's
# concatenated .psm1 defines the class (see classes/RuleCategoryAttribute.ps1) but has no
# equivalent to the dev-mode loader's own accelerator registration - see
# docs/adr/0002-generic-source-module-loader.md.
$script:__typeAcceleratorClass = [psobject].Assembly.GetType('System.Management.Automation.TypeAccelerators')
$script:__attributeTypesToAccelerate = @([RuleCategoryAttribute])
$script:__acceleratorsAdded = [System.Collections.ArrayList]::new()

foreach ($private:attrType in $script:__attributeTypesToAccelerate) {
  $private:shortName = $private:attrType.Name -replace 'Attribute$', ''
  foreach ($private:name in @($private:attrType.Name, $private:shortName)) {
    if ($private:name -notin $script:__typeAcceleratorClass::Get.Keys) {
      $null = $script:__typeAcceleratorClass::Add($private:name, $private:attrType)
      [void]$script:__acceleratorsAdded.Add($private:name)
    }
  }
}

$private:acceleratorsAdded = $script:__acceleratorsAdded
$private:typeAcceleratorClass = $script:__typeAcceleratorClass
$private:module = $MyInvocation.MyCommand.ScriptBlock.Module
if ($null -ne $private:module) {
  # Only built modules (RootModule context) have a Module to hang OnRemove off of. The
  # dev-mode loader dot-sources this file directly (no Module), and already removes its
  # own accelerators itself - see AnalyzerRules.psm1's `finally` block.
  $private:module.OnRemove = {
    foreach ($private:name in $private:acceleratorsAdded) {
      $null = $private:typeAcceleratorClass::Remove($private:name)
    }
  }.GetNewClosure()
}
