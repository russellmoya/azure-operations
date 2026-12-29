<#
.SYNOPSIS
    People who start soon, or have just started: are the account, the groups and the pass ready?
#>
[CmdletBinding()]
param([Parameter(Mandatory)] [object] $Context)

$check = 'Arrivals'
Assert-Setting -Context $Context -Name Domain, UsageLocation, Subscriptions, PassVault, Departments

foreach ($person in (Get-ComparisonPlan -Context $Context).People | Where-Object Kind -EQ 'Arrival') {
    $values = $person.Number, $person.Employee.FirstDay.ToString('yyyy-MM-dd'), @($person.Steps | Where-Object IsChange).Count
    New-ReportItem -Context $Context -Check $check -Level Attention -Id "arrival:$($person.Number)" -Text 'Arrival.NotReady' -Values $values
}
