################################################################################
## ModuleBuilder Configuration File
################################################################################
## Do not make changes to this file, it will be overwritten by the build
################################################################################
## Generated at 2026.12.12 14:34
@{
    Path = 'AnalyzerRules.psd1'
    OutputDirectory = '../stage'
    VersionedOutputDirectory = $true
    SourceDirectories = @('enum', 'classes', 'private', 'public')
    Suffix = 'suffix.ps1'
    Target = 'CleanBuild'
}
