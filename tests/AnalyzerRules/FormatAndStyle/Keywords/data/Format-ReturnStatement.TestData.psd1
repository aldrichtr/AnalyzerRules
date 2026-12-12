@{
  FunctionName = 'Format-ReturnStatement'
  AstType      = 'ReturnStatementAst'
  Categories   = @('FormatKeyword', 'FormatBranchingStatement')
  TestCases    = @(
    # -- Settings: Category set, FormatKeyword not set --
    @{
      Name       = 'Category=lower, keyword is lower - no violation'
      Settings   = @{
        FormatBranchingStatement = @{ Enable = $true; Case = 'lower' }
      }
      Script     = 'function foo { return $null }'
      Expected   = 'pass'
    }
    @{
      Name       = 'Category=lower, keyword is UPPER - violation'
      Settings   = @{
        FormatBranchingStatement = @{ Enable = $true; Case = 'lower' }
      }
      Script     = 'function foo { RETURN $null }'
      Expected   = 'fail'
      Correction = 'return'
    }
    @{
      Name       = 'Category=upper, keyword is upper - no violation'
      Settings   = @{
        FormatBranchingStatement = @{ Enable = $true; Case = 'upper' }
      }
      Script     = 'function foo { RETURN $null }'
      Expected   = 'pass'
    }
    @{
      Name       = 'Category=upper, keyword is lower - violation'
      Settings   = @{
        FormatBranchingStatement = @{ Enable = $true; Case = 'upper' }
      }
      Script     = 'function foo { return $null }'
      Expected   = 'fail'
      Correction = 'RETURN'
    }
    @{
      Name       = 'Category=capital, keyword is Capital - no violation'
      Settings   = @{
        FormatBranchingStatement = @{ Enable = $true; Case = 'capital' }
      }
      Script     = 'function foo { Return $null }'
      Expected   = 'pass'
    }
    @{
      Name       = 'Category=capital, keyword is lower - violation'
      Settings   = @{
        FormatBranchingStatement = @{ Enable = $true; Case = 'capital' }
      }
      Script     = 'function foo { return $null }'
      Expected   = 'fail'
      Correction = 'Return'
    }

    # -- Settings: FormatKeyword set, Category not set (fallback) --
    @{
      Name       = 'FormatKeyword=lower (fallback), keyword is UPPER - violation'
      Settings   = @{
        FormatKeywords = @{ Case = 'lower' }
      }
      Script     = 'function foo { RETURN $null }'
      Expected   = 'fail'
      Correction = 'return'
    }
    @{
      Name       = 'FormatKeyword=lower (fallback), keyword is lower - no violation'
      Settings   = @{
        FormatKeywords = @{ Case = 'lower' }
      }
      Script     = 'function foo { return $null }'
      Expected   = 'pass'
    }

    # -- Settings: Both set, Category overrides FormatKeyword --
    @{
      Name       = 'FormatKeyword=lower, Category=upper - Category wins, lower violates'
      Settings   = @{
        FormatKeywords = @{ Case = 'lower' }
        FormatBranchingStatement = @{ Enable = $true; Case = 'upper' }
      }
      Script     = 'function foo { return $null }'
      Expected   = 'fail'
      Correction = 'RETURN'
    }
    @{
      Name       = 'FormatKeyword=lower, Category=upper - Category wins, UPPER passes'
      Settings   = @{
        FormatKeywords = @{ Case = 'lower' }
        FormatBranchingStatement = @{ Enable = $true; Case = 'upper' }
      }
      Script     = 'function foo { RETURN $null }'
      Expected   = 'pass'
    }

    # -- Settings: Neither set - no enforcement --
    @{
      Name       = 'No settings configured - no violation regardless of case'
      Settings   = @{}
      Script     = 'function foo { RETURN $null }'
      Expected   = 'pass'
    }

    # -- Settings: Enable = false --
    @{
      Name       = 'Category Enable=false - no violation regardless of case'
      Settings   = @{
        FormatBranchingStatement = @{ Enable = $false; Case = 'lower' }
      }
      Script     = 'function foo { RETURN $null }'
      Expected   = 'pass'
    }
  )
}
