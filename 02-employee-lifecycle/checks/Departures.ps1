<#
.SYNOPSIS
    People whose last day has passed: is sign-in blocked, and is everything removed?
#>
[CmdletBinding()]
param([Parameter(Mandatory)] [object] $Context)

$check = 'Departures'
Assert-Setting -Context $Context -Name Domain, UsageLocation, Subscriptions, PassVault, Departments

foreach ($person in (Get-ComparisonPlan -Context $Context).People) {
    if ($person.StillOpen) {
        $day = $person.Employee.LastDay.ToString('yyyy-MM-dd')
        # The tool may not touch some people: then only a person can block sign-in.
        $why = if ($person.Reason) { Get-Text -Context $Context -Key "Refused.$($person.Reason).What" -Values $person.Number } else { '' }
        $name = $why ? 'Departure.ByHand' : 'Departure.Open'
        New-ReportItem -Context $Context -Check $check -Level Critical -Id "open:$($person.Number)" -Text $name -Values $person.Number, $day, $why
    }
    elseif ($person.Kind -eq 'Departure') {
        New-ReportItem -Context $Context -Check $check -Level Attention -Id "left:$($person.Number)" -Text 'Departure.Left' -Values $person.Number, @($person.Steps | Where-Object IsChange).Count
    }
}
