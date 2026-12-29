# The only settings file of the employee lifecycle. No secret goes here.
#
# While a value is empty, nothing runs and nothing can be changed.
# The safety limits are not here: they are in functions/Get-SafetyRule.ps1.
@{
    # Language of the reports: 'en' or 'fr'
    Language      = 'en'

    # "Today", the last day and the hour of the pass use this time zone.
    TimeZone      = 'America/Toronto'

    # Domain of the accounts. Example: 'my-lab.onmicrosoft.com'
    Domain        = ''

    # Country of the licences, two capital letters.
    UsageLocation = 'CA'

    # Subscriptions where Azure roles are read, and removed at a departure. A role somewhere else is not seen.
    # Example: @('11111111-2222-3333-4444-555555555555')
    Subscriptions = @()

    # Name of the Key Vault that receives the temporary access passes. Use one that the daily health report
    # does not watch: an expired pass would raise an alert there.
    PassVault     = ''

    # The pass works once, from this hour of the first day, for this number of minutes.
    # The pass policy of Entra ID must allow this duration. By default it allows 480 minutes at most.
    PassStart     = '08:00'
    PassMinutes   = 480

    # One line per department, written as in the HR file. The groups must exist, and start with "lab-".
    # Example: 'Sales' = @{ Group = 'lab-sales'; Licence = 'lab-licence-standard'; Access = @('lab-app-crm') }
    Departments   = @{
    }
}
