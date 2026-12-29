# The only settings file of the security alerts report. No secret and no personal data goes here.
@{
    # Language of the report: 'en' or 'fr'
    Language          = 'en'

    # Time zone of the dates in the report. Montreal uses America/Toronto.
    TimeZone          = 'America/Toronto'

    # Only for a Sentinel workspace that is still in the Azure portal. Replace the example values.
    # If it is connected to the Defender portal, turn the source 'Sentinel' off: Defender already gives its alerts.
    Sentinel          = @{
        SubscriptionId = '00000000-0000-0000-0000-000000000000'
        ResourceGroup  = 'rg-example-security'
        Workspace      = 'log-example-security'
    }

    # Turn a source off with $false. The report then says so.
    Sources           = @(
        @{ Name = 'Defender'; Enabled = $true }
        @{ Name = 'Sentinel'; Enabled = $true }
        @{ Name = 'Roles'; Enabled = $true }
        # Turn this one off only if you do not use Privileged Identity Management (PIM).
        @{ Name = 'EligibleRoles'; Enabled = $true }
        @{ Name = 'SignIns'; Enabled = $true }
        @{ Name = 'Changes'; Enabled = $true }
    )

    # Accounts that are sensitive without an administrator role, such as the finance director.
    # Entra object numbers only, never a name or an email address.
    SensitiveAccounts = @()

    # Public addresses of your offices or VPN: '203.0.113.10' or '203.0.113.*'.
    # Everyone uses them, so they never link two alerts.
    SharedAddresses   = @()

    Limits            = @{
        HistoryDays = 90   # closed alerts read, to find similar ones
        GroupHours  = 72   # longest time between two alerts of one incident
        MaxLinked   = 10   # seen with more users or devices than this: links only alerts with the same title
        MaxUsers    = 50   # users whose sign-ins and changes are read, most severe alerts first
    }

    # Writes ai-request.json, with names and addresses masked. No AI service is called: see the README.
    AiSummary         = $false
}
