param(
  # Build Markdown Documents
  [Parameter(
  )]
  [switch]$WithDocs
)
$stitchDir = (Join-Path $env:APPDATA 'DevKit')
$toolsDir = (Join-Path $stitchDir 'tools')
$sourceDir = (Join-Path $BuildRoot 'source')
$sourcePath = $sourceDir

$projectName = ($BuildRoot | Split-Path -Leaf)
$manifest = (Join-Path $sourceDir $projectName "${projectName}.psd1")

function Resolve-SemVer {
  <#
  .SYNOPSIS
     Compute the module's SemVer from git tags, mirroring ../PSMarkdig and ../PowerGit.
  .NOTES
     No GitVersion dependency: `git describe --tags --match 'v*' --long` ->
     `vX.Y.Z-<commits>-g<sha>`; tag exactly -> `X.Y.Z`. No tags yet -> `0.1.0-<sha>` (fallback `0.1.0`).
  #>
  $sha = ''
  if (Get-Command 'git' -ErrorAction SilentlyContinue) {
    $desc = git -C $BuildRoot describe --tags --match 'v*' --long 2>$null
    if ($LASTEXITCODE -eq 0 -and $desc) { return ("$desc".Trim() -replace '^v', '') }
    $raw = git -C $BuildRoot rev-parse --short HEAD 2>$null
    if ($raw) { $sha = "$raw".Trim() }
  }
  if ($sha) { return "0.1.0-$sha" }
  return '0.1.0'
}

task Clean {
  @('stage', 'out')
  | ForEach-Object {
    Get-ChildItem "$BuildRoot/$_"
    | Remove-Item -Recurse -Force
  }

}

task Validate -Before Compile {
  @('docs', 'out', 'publish', 'stage')
  | ForEach-Object {
    $dir = (Join-Path $BuildRoot $_)
    if (-not ($dir | Test-Path)) {
      New-Item -Path $dir -ItemType Directory
    }
  }
}

task Compile -Before Build {
  $projectFiles = Get-ChildItem $BuildRoot -Filter '*.csproj' -Recurse
  $solutionFiles = Get-ChildItem $BuildRoot -Filter '*.sln' -Recurse
  if (($null -ne $projectFiles) -or ($null -ne $solutionFiles)) {
    & dotnet @('build')
  }
}

task Build -Before Test {
  $semver = Resolve-SemVer
  Get-ChildItem -Path $sourceDir -Directory
  | ForEach-Object {
    Set-Location $_
    Build-Module -OutputDirectory '..\..\stage' -SemVer $semver
  }
  Set-Location $BuildRoot
}

task Test -Before Install {
  Import-Module PSScriptAnalyzer -Force -Global
  $testRunner = (Join-Path $toolsDir "runTests.ps1")
  Write-Build Yellow "Running tests using $testRunner"
  . "$toolsDir\runTests.ps1"
}

task Install {}

task Uninstall {}

task Publish {}

task . Build

task CreateDocs -After Build -If ($WithDocs) {
  $outputDir = "$BuildRoot\docs"
  if (-not ($outputDir | Test-Path)) {
    New-Item $outputDir -ItemType Directory -Force
  }
  Import-Module Microsoft.PowerShell.PlatyPS
  . "$toolsDir\loadStagedModules.ps1"
  $options = @{
    ModuleInfo     = (Get-Module 'PSOrgMode')
    OutputFolder   = $outputDir
    WithModulePage = $true
  }
  New-MarkdownCommandHelp @options
}



# NOTE: ModuleVersion is no longer hand-bumped in the manifest. `Build-Module` is given a
# `-SemVer` computed by `Resolve-SemVer` (git tag + commits-since + short sha) in the `Build`
# task above, matching ../PSMarkdig and ../PowerGit. See docs/adr/0004-git-tag-semver-versioning.md.
# Release: tag `vX.Y.Z` on `main`.
