@{
    RootModule           = 'Shared.psm1'
    ModuleVersion        = '1.0.0'
    GUID                 = '5b0c1f1e-7a57-4d0b-9d0b-6a3f0a1f2c11'
    Author               = 'azure-operations'
    Description          = 'Read-only requests, checks and reports shared by all tasks.'
    PowerShellVersion    = '7.4'
    CompatiblePSEditions = @('Core')
    FunctionsToExport    = @(
        'Assert-Setting'
        'Compare-Report'
        'ConvertTo-MarkdownReport'
        'ConvertTo-UtcDate'
        'Format-ReportDate'
        'Get-ExpirationLevel'
        'Get-Field'
        'Get-GroupResource'
        'Get-LookBack'
        'Get-PortalLink'
        'Get-ShortHash'
        'Get-Text'
        'Import-PreviousState'
        'Import-Setting'
        'Initialize-AccessToken'
        'Invoke-Check'
        'Invoke-ReadOnlyRequest'
        'New-CheckContext'
        'New-FailedCheckItem'
        'New-ReportItem'
        'Stop-Check'
        'Test-AppAddress'
        'Write-ReportFile'
    )
    CmdletsToExport      = @()
    VariablesToExport    = @()
    AliasesToExport      = @()
}
