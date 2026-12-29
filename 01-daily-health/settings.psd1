# The only settings file of the daily health report. No secret goes here.
#
# Complete SubscriptionId, ResourceGroups and Apps. While one of them is empty, the checks
# that need it are critical, and the others still run.
@{
    # Language of the report: 'en' or 'fr'
    Language       = 'en'

    # Time zone of the dates in the report. Montreal uses America/Toronto.
    TimeZone       = 'America/Toronto'

    # Example: '11111111-2222-3333-4444-555555555555'
    SubscriptionId = ''

    # Example: @('rg-web', 'rg-data')
    ResourceGroups = @()

    # Azure problems in other regions are ignored. Empty list = every region.
    Regions        = @('canadacentral', 'canadaeast')

    # One line per app, without the "#" of the examples. MaxSeconds and ExpectedStatus are optional.
    Apps           = @(
        # @{ Name = 'My site'; Address = 'https://my-site.example/' }
        # @{ Name = 'My API'; Address = 'https://my-api.example/health'; MaxSeconds = 1.5; ExpectedStatus = 204 }
    )

    # Empty = the project of the pipeline that runs this report. On your computer, both are needed.
    # Example: 'https://dev.azure.com/my-organisation' and 'my-project'
    AzureDevOps    = @{
        OrganizationUrl = ''
        Project         = ''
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
