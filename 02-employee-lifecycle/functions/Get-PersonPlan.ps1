function Get-PersonPlan {
    <#
    .SYNOPSIS
        Compares one row of the HR file with Entra ID. Any doubt gives "Refused", without a step.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] [object] $Context,
        [Parameter(Mandatory)] [object] $Employee,
        [Parameter(Mandatory)] [AllowEmptyCollection()] [object[]] $Accounts,
        [hashtable] $Groups = @{},
        [switch] $Urgent
    )

    $rule = Get-SafetyRule
    $today = Get-LocalDay -Context $Context
    $number = $Employee.Number
    $login = "$($rule.Prefix)$number@$($Context.Settings.Domain)"
    $found = @($Accounts | Where-Object { $_.Login -eq $login -or $_.Number -eq $number })
    $account = if ($found) { $found[0] } else { $null }
    $hasLeft = $Urgent -or ($null -ne $Employee.LastDay -and $Employee.LastDay -lt $today)

    $person = [pscustomobject]@{
        Number          = $number
        Employee        = $Employee
        Kind            = 'None'
        Reason          = ''
        Account         = $account
        Access          = $null
        IsAdministrator = $null
        StillOpen       = [bool]($hasLeft -and ($found | Where-Object IsOpen))
        Steps           = @()
    }

    # The name, the number and the account must agree. Otherwise another person could be changed.
    $reason = if ($found.Count -gt 1 -or ($account -and ($account.Login -ne $login -or $account.Number -ne $number))) { 'WrongAccount' }
    elseif ($account -and $Employee.Name -and $account.Name.Normalize() -ne $Employee.Name.Normalize()) { 'NameDiffers' }
    elseif ($account -and -not $account.IsOpen -and -not $hasLeft) { 'BlockedButActive' }
    elseif (-not $account -and $Urgent) { 'NoAccount' }
    elseif (-not $account -and $hasLeft) { $person.Kind = 'Gone'; return $person }
    elseif (-not $account -and $Employee.FirstDay -gt $today.AddDays($rule.ArrivalDaysBefore)) { $person.Kind = 'Later'; return $person }
    elseif (-not $account -and $Employee.FirstDay -lt $today.AddDays(-$rule.ArrivalDaysAfter)) { 'OldRow' }
    elseif (-not $account -and (Get-LabAccount -Context $Context -Filter "employeeId eq '$number'")) { 'WrongAccount' }

    if (-not $reason) {
        if ($hasLeft) {
            $kind = 'Departure'
            $person.Access = Get-PersonAccess -Context $Context -Id $account.Id
            $steps = @(Get-DepartureStep -Context $Context -Person $person -Urgent:$Urgent)
        }
        else {
            $steps = @(Get-AccessStep -Context $Context -Person $person -Groups $Groups)
            $kind = if (-not $account -or ($steps | Where-Object Name -EQ 'CreatePass')) { 'Arrival' } else { 'RoleChange' }
            if ($steps -and $account) { $person.Access = Get-PersonAccess -Context $Context -Id $account.Id }
        }
        if (-not $steps) { return $person }

        # An account that does not exist yet has no role.
        $person.IsAdministrator = if ($account) { [bool]$person.Access.IsAdministrator } else { $false }
        if ($person.IsAdministrator) { $reason = 'Administrator' }
        elseif ($account -and $account.IsSynced) { $reason = 'Synchronised' }
    }

    if ($reason) {
        $person.Kind = 'Refused'
        $person.Reason = $reason
    }
    else {
        $person.Kind = $kind
        $person.Steps = $steps
    }
    $person
}
