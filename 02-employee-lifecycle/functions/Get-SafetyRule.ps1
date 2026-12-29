function Get-SafetyRule {
    <#
    .SYNOPSIS
        The safety rules. They are in the code, not in the settings: changing one needs a review and a changed test.
    #>
    [CmdletBinding()]
    [OutputType([hashtable])]
    param()

    @{
        # Only accounts whose name starts with this.
        Prefix            = 'lab-'
        # One file never removes more people than this. Both limits apply.
        MaxDepartures     = 3
        MaxPercent        = 10
        # A real change runs only in this Azure DevOps environment, after its approval.
        Environment       = 'operations-approval'
        # An account is created only around the first day. An old row never creates one.
        ArrivalDaysBefore = 7
        ArrivalDaysAfter  = 14
        # An approved plan is too old after this.
        PlanHours         = 24
    }
}
