# The only settings file of the daily health report. No secret goes here.
@{
    # Language of the report: 'en' or 'fr'
    Language       = 'en'

    # Time zone of the dates in the report. Montreal uses America/Toronto.
    TimeZone       = 'America/Toronto'

    # Replace the example values below with yours.
    SubscriptionId = '00000000-0000-0000-0000-000000000000'
    ResourceGroups = @('rg-example-web', 'rg-example-data')

    # Azure problems in other regions are ignored. Empty list = every region.
    Regions        = @('canadacentral', 'canadaeast')

    # MaxSeconds and ExpectedStatus are optional for each app.
    Apps           = @(
        @{ Name = 'Example site'; Address = 'https://www.example.com/' }
        # @{ Name = 'Example API'; Address = 'https://api.example.com/health'; MaxSeconds = 1.5; ExpectedStatus = 204 }
    )

    AzureDevOps    = @{
        OrganizationUrl = 'https://dev.azure.com/example'
        Project         = 'example'
        # Names of pipelines to leave out. This report always leaves itself out.
        Ignore          = @()
    }

    Microsoft365   = @{
        # Names as shown in the Microsoft 365 admin centre, such as 'Exchange Online'. Empty list = every service.
        Services = @()
    }

    Limits         = @{
        # Secrets, certificates and app credentials
        ExpirationDays         = 30   # attention
        ExpirationCriticalDays = 7    # critical
        OldExpiredDays         = 30   # expired longer than this: information only

        # App addresses
        AppMaxSeconds          = 3    # slower than this: attention
        SecondTryWaitSeconds   = 20   # wait before the second try, for an app that was sleeping
    }

    # Turn a check off with $false. The report then says so.
    Checks         = @(
        @{ Name = 'ResourceHealth'; Enabled = $true }
        @{ Name = 'AppAddresses'; Enabled = $true }
        @{ Name = 'AzureAlerts'; Enabled = $true }
        @{ Name = 'AzureServiceHealth'; Enabled = $true }
        @{ Name = 'Backups'; Enabled = $true }
        @{ Name = 'KeyVaultExpirations'; Enabled = $true }
        @{ Name = 'EntraCredentials'; Enabled = $true }
        @{ Name = 'Pipelines'; Enabled = $true }
        @{ Name = 'Microsoft365Health'; Enabled = $true }
    )

    # Place kept for a summary written by an AI. Nothing is connected: see summary/Add-AiSummary.ps1.
    AiSummary      = $false
}
