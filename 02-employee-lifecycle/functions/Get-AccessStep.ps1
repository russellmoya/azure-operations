function Get-AccessStep {
    <#
    .SYNOPSIS
        The steps of an arrival or a role change: first what is missing, then what is too much.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] [object] $Context,
        [Parameter(Mandatory)] [object] $Person,
        [Parameter(Mandatory)] [hashtable] $Groups
    )

    $rule = Get-SafetyRule
    $settings = $Context.Settings
    $id = [string](Get-Field $Person 'Account.Id')
    $department = $settings.Departments[$Person.Employee.Department]
    $wanted = @(@($department.Group, $department.Licence) + @($department.Access) | Select-Object -Unique)
    $licences = @($settings.Departments.Values | ForEach-Object { $_.Licence })

    if (-not $id) { New-PlanStep -Person $Person -Name CreateAccount -Values "$($rule.Prefix)$($Person.Number)" }
    foreach ($name in $wanted | Where-Object { $id -notin $Groups[$_].Members }) {
        New-PlanStep -Person $Person -Name AddGroup -Target $Groups[$name].Id -Values $name
    }
    if ($id) {
        $tooMuch = @($Groups.Keys | Where-Object { $_ -notin $wanted -and $id -in $Groups[$_].Members } | Sort-Object { $_ -in $licences }, { $_ })
        foreach ($name in $tooMuch) {
            New-PlanStep -Person $Person -Name ($name -in $licences ? 'RemoveLicenceGroup' : 'RemoveGroup') -Target $Groups[$name].Id -Values $name
        }
    }

    # Around the first day only. A pass that was used or has expired is still in the list: there is never a second one.
    $today = Get-LocalDay -Context $Context
    if ($Person.Employee.FirstDay -ge $today.AddDays(-$rule.ArrivalDaysAfter)) {
        $passes = if ($id) { @(Invoke-ReadOnlyRequest -Context $Context -Service Graph -Uri "https://graph.microsoft.com/v1.0/users/$id/authentication/temporaryAccessPassMethods" -All) } else { @() }
        if (-not $passes) {
            $start = ConvertTo-UtcTime -Context $Context -Day $Person.Employee.FirstDay -Time $settings.PassStart
            New-PlanStep -Person $Person -Name CreatePass -Values (Format-ReportDate -Context $Context -Date $start)
        }
    }
}
