function Get-LifecyclePlan {
    <#
    .SYNOPSIS
        The differences between the HR file and Entra ID, as an ordered list of steps. Changes nothing.
    .PARAMETER Urgent
        The number of one person who leaves now. The HR file is not used.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] [object] $Context,
        [AllowEmptyCollection()] [object[]] $Employees = @(),
        [string] $Urgent
    )

    Assert-Setting -Context $Context -Name Domain, UsageLocation, Subscriptions, PassVault, Departments
    $Context.Resources.Clear()
    $organisation = @(Invoke-ReadOnlyRequest -Context $Context -Service Graph -Uri 'https://graph.microsoft.com/v1.0/organization' -All)
    if ($Context.Settings.Domain -notin @($organisation | ForEach-Object { $_.verifiedDomains } | ForEach-Object { $_.name })) { Stop-Lifecycle -Reason WrongTenant }

    $prefix = (Get-SafetyRule).Prefix
    $today = Get-LocalDay -Context $Context
    if ($Urgent) {
        # Only what the safety rules need, so that the block comes as early as possible.
        $Context.Resources['Present'] = @()
        $accounts = @(
            Get-LabAccount -Context $Context -Filter "startswith(userPrincipalName,'$prefix$Urgent@')"
            Get-LabAccount -Context $Context -Filter "employeeId eq '$Urgent'"
        ) | Sort-Object Id -Unique
        $employee = [pscustomobject]@{ Number = $Urgent; Name = ''; Department = ''; Manager = ''; FirstDay = $null; LastDay = $null }
        $people = @(Get-PersonPlan -Context $Context -Employee $employee -Accounts @($accounts) -Urgent)
        $noRow = @()
    }
    else {
        $Context.Resources['Present'] = @($Employees | Where-Object { $null -eq $_.LastDay -or $_.LastDay -ge $today } | ForEach-Object Number)
        $groups = Get-ManagedGroup -Context $Context
        $Context.Resources['GroupIds'] = @($groups.Values | ForEach-Object Id)
        $accounts = @(Get-LabAccount -Context $Context -Filter "startswith(userPrincipalName,'$prefix')")
        $people = @(foreach ($employee in $Employees) { Get-PersonPlan -Context $Context -Employee $employee -Accounts $accounts -Groups $groups })
        # A person missing from the file is not a departure: a cut file must remove nobody.
        $noRow = @($accounts | Where-Object { $_.IsOpen -and $_.Number -notin @($Employees | ForEach-Object Number) -and $_.Id -notin @($people | Where-Object Account | ForEach-Object { $_.Account.Id }) } |
                ForEach-Object { $_.Number -match '^E\d{4,15}$' ? $_.Number : $_.Id.Substring(0, 8) })
    }

    [pscustomobject]@{
        People = $people
        NoRow  = $noRow
        # Open accounts of the file before the run. Finished departures do not count.
        Open   = @($people | Where-Object { $_.Account -and $_.Account.IsOpen }).Count
    }
}
