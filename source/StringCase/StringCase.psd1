@{
    #---------------------------------------------------------------------------
    # SECTION Module Info

    ModuleVersion = '0.1.0'
    Description = 'String case conversion and testing toolkit (camelCase, PascalCase, snake_case, etc.)'
    GUID = '79f91a28-58a6-46ce-9ef0-43af7b14761b'
    # HelpInfoURI = ''

    # !SECTION Module Info
    #---------------------------------------------------------------------------

    #---------------------------------------------------------------------------
    # SECTION Module Components

    RootModule = 'StringCase.psm1'
    # ScriptsToProcess = @()
    # TypesToProcess = @()
    # FormatsToProcess = @()
    # NestedModules = @()
    # ModuleList = ''
    # FileList = @()

    # !SECTION Module Components
    #---------------------------------------------------------------------------

    #---------------------------------------------------------------------------
    # SECTION Public Interface

    CmdletsToExport = '*'
    FunctionsToExport = '*'
    VariablesToExport = '*'
    AliasesToExport = '*'
    # DSCResourcesToExport = @()
    # DefaultCommandPrefix = ''

    # !SECTION Public Interface
    #---------------------------------------------------------------------------

    #---------------------------------------------------------------------------
    # SECTION Requirements

    # CompatiblePSEditions = @()
    # PowerShellVersion = ''
    # PowershellHostName = ''
    # PowershellHestVersion = ''
    # RequiredModules = ''
    # RequiredAssemblies = ''
    # ProcessorArchitecture = ''
    # DotNetFrameworkVersion = ''
    # CLRVersion = ''

    # !SECTION Requirements
    #---------------------------------------------------------------------------

    #---------------------------------------------------------------------------
    # SECTION Author

    Author = 'Timothy Aldrich'
    CompanyName = 'aldrichtr'
    Copyright = '(c) Timothy Aldrich. All rights reserved.'

    # !SECTION Author
    #---------------------------------------------------------------------------

    PrivateData = @{
        PSData = @{
        #---------------------------------------------------------------------------
        # SECTION Project

        Tags = @('StringCase', 'CaseConversion')
        LicenseUri = 'https://github.com/aldrichtr/AnalyzerRules/LICENSE.md'
        ProjectUri = 'https://github.com/aldrichtr/AnalyzerRules'
        # IconUri = ''
        Prerelease = ''
        RequireLicenseAcceptance = $false
        ExternalModuleDependencies = @()
        ReleaseNotes = ''

        # !SECTION Project
        #---------------------------------------------------------------------------
        }  # end PSData
    } # end PrivateData
} # end hashtable
