
using namespace System.Management.Automation.Language

<#
.SYNOPSIS
  Tests for the public function Measure-UnintendedNullOutput.
.DESCRIPTION
  Parses small script snippets, finds the ScriptBlockAst, and asserts
  Measure-UnintendedNullOutput flags `return $null` but not bare `return`
  or `return <other value>`.
#>

Describe 'GIVEN the public function Measure-UnintendedNullOutput' -Tag @('unit', 'Correctness', 'Measure', 'UnintendedNullOutput') {

  Context 'WHEN a function uses "return $null"' {

    BeforeAll {
      $script = @'
function Test-Foo {
  return $null
}
'@
      $tokens = @()
      $errors = @()
      $scriptAst = [Parser]::ParseInput($script, [ref]$tokens, [ref]$errors)
      $result = @(Measure-UnintendedNullOutput -ScriptBlockAst $scriptAst)
    }

    It 'THEN it should report one violation' {
      $result.Count | Should-Be 1
    }

    It 'THEN the violation should name this rule' {
      [string]$result[0].RuleName | Should-BeLikeString '*UnintendedNullOutput*'
    }
  }

  Context 'WHEN a function uses bare "return"' {

    BeforeAll {
      $script = @'
function Test-Foo {
  return
}
'@
      $tokens = @()
      $errors = @()
      $scriptAst = [Parser]::ParseInput($script, [ref]$tokens, [ref]$errors)
      $result = @(Measure-UnintendedNullOutput -ScriptBlockAst $scriptAst)
    }

    It 'THEN it should report no violations' {
      $result.Count | Should-Be 0
    }
  }

  Context 'WHEN a function returns a non-null value' {

    BeforeAll {
      $script = @'
function Test-Foo {
  return 'hello'
}
'@
      $tokens = @()
      $errors = @()
      $scriptAst = [Parser]::ParseInput($script, [ref]$tokens, [ref]$errors)
      $result = @(Measure-UnintendedNullOutput -ScriptBlockAst $scriptAst)
    }

    It 'THEN it should report no violations' {
      $result.Count | Should-Be 0
    }
  }

  Context 'WHEN a function has both a bare "return" and a "return $null"' {

    BeforeAll {
      $script = @'
function Test-Foo {
  if ($true) {
    return $null
  }
  return
}
'@
      $tokens = @()
      $errors = @()
      $scriptAst = [Parser]::ParseInput($script, [ref]$tokens, [ref]$errors)
      $result = @(Measure-UnintendedNullOutput -ScriptBlockAst $scriptAst)
    }

    It 'THEN it should report exactly the "return $null" violation' {
      $result.Count | Should-Be 1
      [string]$result[0].Extent.Text | Should-BeLikeString '*return*$null*'
    }
  }
}
