# Settings of the demo mode only. Everything here is invented.
@{
    Language       = 'en'
    TimeZone       = 'America/Toronto'
    SubscriptionId = '00000000-0000-0000-0000-000000000000'
    ResourceGroups = @('rg-demo-web', 'rg-demo-data')
    Regions        = @('canadacentral', 'canadaeast')
    Apps           = @(
        @{ Name = 'Shop'; Address = 'https://shop.example.com/' }
        @{ Name = 'Booking API'; Address = 'https://booking.example.com/health' }
    )
    AzureDevOps    = @{ OrganizationUrl = 'https://dev.azure.com/demo'; Project = 'demo'; Ignore = @() }
    Microsoft365   = @{ Services = @() }
    Limits         = @{
        ExpirationDays         = 30
        ExpirationCriticalDays = 7
        OldExpiredDays         = 30
        AppMaxSeconds          = 3
        SecondTryWaitSeconds   = 20
    }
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
    AiSummary      = $false
}
