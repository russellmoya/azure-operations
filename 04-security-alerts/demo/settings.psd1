# Settings of the demo. Everything here is fictional.
@{
    Language          = 'en'
    TimeZone          = 'America/Toronto'
    Sentinel          = @{
        SubscriptionId = '00000000-0000-0000-0000-000000000000'
        ResourceGroup  = 'rg-demo-security'
        Workspace      = 'log-demo'
    }
    Sources           = @(
        @{ Name = 'Defender'; Enabled = $true }
        @{ Name = 'Sentinel'; Enabled = $true }
        @{ Name = 'Roles'; Enabled = $true }
        @{ Name = 'EligibleRoles'; Enabled = $true }
        @{ Name = 'SignIns'; Enabled = $true }
        @{ Name = 'Changes'; Enabled = $true }
    )
    SensitiveAccounts = @()
    # The address of the fictional office. Two users of the demo share it.
    SharedAddresses   = @('192.0.2.*')
    Limits            = @{ HistoryDays = 90; GroupHours = 72; MaxLinked = 10; MaxUsers = 50 }
    AiSummary         = $false
}
