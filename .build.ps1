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
$stageDir = (Join-Path $BuildRoot 'stage')

$projectName = ($BuildRoot | Split-Path -Leaf)
$manifest = (Join-Path $sourceDir $projectName "${projectName}.psd1")

# This repo now holds more than one source module (e.g. AnalyzerRules, StringCase), and
# AnalyzerRules declares StringCase as a RequiredModules dependency. The dev-kit's own
# loadSourceModules.ps1/loadStagedModules.ps1 scripts (outside this repo) Import-Module each
# source/stage directory independently in alphabetical order, which cannot guarantee a
# dependency loads before its dependent. Adding both directories to PSModulePath lets ordinary
# module dependency resolution (RequiredModules) find a sibling module regardless of that
# iteration order. $sourceDir is added last so it is searched first - Test should resolve
# RequiredModules against source, not a (possibly stale) stage build.
foreach ($dir in @($stageDir, $sourceDir)) {
  if (($dir | Test-Path) -and ($env:PSModulePath -notlike "*$dir*")) {
    $env:PSModulePath = "$dir$([IO.Path]::PathSeparator)$env:PSModulePath"
  }
}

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

task generateBuildConfig -Before Build {
  <#
  .SYNOPSIS
     Write each source module's build.psd1 explicitly, mirroring ../PSMarkdig.
  .NOTES
     ModuleBuilder's `Build-Module` only concatenates *.ps1* files under `SourceDirectories`
     into the built .psm1 - a `.psm1`/`.psd1` file dropped in `classes/` or `enum/` is silently
     skipped (see docs/adr/0002-generic-source-module-loader.md). Writing SourceDirectories
     here explicitly (rather than relying on ModuleBuilder's own default) keeps that contract
     visible instead of implicit, and gives every source module the same generated config.
  #>
  $generatedFileWarning = (@(
      ('#' * 80), '## ModuleBuilder Configuration File', ('#' * 80),
      '## Do not make changes to this file, it will be overwritten by the build', ('#' * 80),
      "## Generated at $(Get-Date -Format 'yyyy.MM.dd HH:mm')"
    ) -join "`n")
  Get-ChildItem -Path $sourceDir -Directory
  | ForEach-Object {
    $moduleName = $_.Name
    $buildConfigPath = Join-Path $_.FullName 'build.psd1'
    $generatedFileWarning | Set-Content $buildConfigPath
    $suffixArg = if (Test-Path (Join-Path $_.FullName 'suffix.ps1')) { "    Suffix = 'suffix.ps1'`n" } else { '' }
    @(
      '@{',
      "    Path = '$moduleName.psd1'",
      "    OutputDirectory = '../stage'",
      '    VersionedOutputDirectory = $true',
      "    SourceDirectories = @('enum', 'classes', 'private', 'public')",
      "$suffixArg    Target = 'CleanBuild'",
      '}'
    ) -join "`n" | Add-Content $buildConfigPath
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
