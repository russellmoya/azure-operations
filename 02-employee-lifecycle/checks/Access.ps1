<#
.SYNOPSIS
    People who work here: do they have the groups of their department, and an active licence?
#>
[CmdletBinding()]
param([Parameter(Mandatory)] [object] $Context)

$check = 'Access'
Assert-Setting -Context $Context -Name Domain, UsageLocation, Subscriptions, PassVault, Departments

foreach ($person in (Get-ComparisonPlan -Context $Context).People) {
    if ($person.Kind -eq 'RoleChange') {
        $missing = @($person.Steps | Where-Object Name -EQ 'AddGroup' | ForEach-Object Values)
        $tooMuch = @($person.Steps | Where-Object Name -Like 'Remove*' | ForEach-Object Values)
        $values = $person.Number, $person.Employee.Department, ($missing -join ', '), ($tooMuch -join ', ')
        New-ReportItem -Context $Context -Check $check -Level Attention -Id "access:$($person.Number)" -Text 'Access.Different' -Values $values
    }
    # A group licence can fail in silence, for example when no licence is free.
    if ($person.Account -and $person.Account.IsOpen -and ($person.Account.Licences | Where-Object State -NE 'Active')) {
        New-ReportItem -Context $Context -Check $check -Level Critical -Id "licence:$($person.Number)" -Text 'Access.Licence' -Values $person.Number
    }
}
