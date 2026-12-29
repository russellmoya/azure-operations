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
    SubscriptionId = '6cbb2a18-5cae-4325-953a-9532011fc710'

    # A group that does not exist is critical. After their first deployment, add
    # 'rg-rental-preprod' and 'rg-claims-preprod'.
    ResourceGroups = @('rg-lms-preprod', 'rg-ticketing-preprod')

    # Azure problems in other regions are ignored. Empty list = every region.
    # LMS is in the two Canadian regions, ticketing in West US 2.
    Regions        = @('canadacentral', 'canadaeast', 'westus2')

    # One line per app. MaxSeconds and ExpectedStatus are optional, such as: MaxSeconds = 1.5; ExpectedStatus = 204
    # For an API, use its /health page: it never wakes the database, which costs money while it is awake.
    Apps           = @(
        @{ Name = 'LMS website'; Address = 'https://app-inspirsa-lms-web-preprod.azurewebsites.net/' }
        @{ Name = 'LMS API'; Address = 'https://app-inspirsa-lms-api-preprod.azurewebsites.net/health' }
        # Azure added the letters. They may change if the apps are deleted and created again.
        @{ Name = 'Ticketing website'; Address = 'https://app-ticketing-portal-preprod-d8cpa3bqfvbuf4dn.westus2-01.azurewebsites.net/' }
        @{ Name = 'Ticketing API'; Address = 'https://app-ticketing-api-preprod-gec3b3fpabb6andc.westus2-01.azurewebsites.net/health' }

        # After the first deployment of the rental platform:
        # @{ Name = 'Rental website'; Address = 'https://app-inspirsa-rental-portal-preprod.azurewebsites.net/' }
        # @{ Name = 'Rental API'; Address = 'https://app-inspirsa-rental-api-preprod.azurewebsites.net/health' }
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
