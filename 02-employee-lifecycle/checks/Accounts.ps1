<#
.SYNOPSIS
    What the tool never changes by itself: accounts without a row, and people that it refuses to touch.
#>
[CmdletBinding()]
param([Parameter(Mandatory)] [object] $Context)

$check = 'Accounts'
Assert-Setting -Context $Context -Name Domain, UsageLocation, Subscriptions, PassVault, Departments

$plan = Get-ComparisonPlan -Context $Context
# Someone who left and can still sign in is already in the check of the departures.
foreach ($person in $plan.People | Where-Object { $_.Kind -eq 'Refused' -and -not $_.StillOpen }) {
    New-ReportItem -Context $Context -Check $check -Level Critical -Id "refused:$($person.Number)" -Text "Refused.$($person.Reason)" -Values $person.Number
}
foreach ($number in $plan.NoRow) {
    New-ReportItem -Context $Context -Check $check -Level Attention -Id "no-row:$number" -Text 'Account.NoRow' -Values $number
}
