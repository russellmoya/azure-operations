function Get-DepartureStep {
    <#
    .SYNOPSIS
        The steps of a departure, in order. Each one is there only if it is still needed.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] [object] $Context,
        [Parameter(Mandatory)] [object] $Person,
        [switch] $Urgent
    )

    $account = $Person.Account
    $today = Get-LocalDay -Context $Context
    # Sessions must be closed after the last day. An urgent departure has no last day: one day back.
    $closedAfter = if ($Urgent) { $Context.Now.AddDays(-1) } else { ConvertTo-UtcTime -Context $Context -Day $Person.Employee.LastDay.AddDays(1) }
    $direct = @($Person.Access.Groups | Where-Object Kind -EQ 'Direct' | Sort-Object Name)
    $licenceGroups = @($account.Licences | ForEach-Object { $_.Group })

    $first = @(
        if ($account.IsOpen) { New-PlanStep -Person $Person -Name BlockSignIn }
        if ($account.IsOpen -or $account.SessionsClosed -lt $closedAfter) { New-PlanStep -Person $Person -Name RevokeSessions }
        # Only roles given to this person. A role of a group belongs to everybody in it.
        foreach ($role in $Person.Access.AzureRoles | Where-Object { $_.PrincipalId -eq $account.Id }) {
            New-PlanStep -Person $Person -Name RemoveAzureRole -Target $role.Id -Values $role.Name
        }
        # A group that gives a licence waits until the end: without a licence, the mailbox is deleted after 30 days.
        foreach ($group in $direct | Where-Object { $_.Id -notin $licenceGroups }) {
            New-PlanStep -Person $Person -Name RemoveGroup -Target $group.Id -Values $group.Name
        }
    )
    $last = @(
        foreach ($group in $direct | Where-Object { $_.Id -in $licenceGroups }) {
            New-PlanStep -Person $Person -Name RemoveLicenceGroup -Target $group.Id -Values $group.Name
        }
        foreach ($licence in $account.Licences | Where-Object { -not $_.Group }) {
            New-PlanStep -Person $Person -Name RemoveLicence -Target $licence.Sku
        }
    )
    if (-not $first -and -not $last) { return }

    $manager = [string](Get-Field $Person 'Employee.Manager')
    if ($manager -notin $Context.Resources['Present']) { $manager = Get-Text -Context $Context -Key 'Transfer.ToDecide' }
    $first
    New-PlanStep -Person $Person -Name ListDevices
    if ($account.HasMailbox) { New-PlanStep -Person $Person -Name ListMailbox -Values $manager, $today.AddDays(30).ToString('yyyy-MM-dd') }
    if ($account.HasFiles) { New-PlanStep -Person $Person -Name ListFiles -Values $manager, $today.AddDays(60).ToString('yyyy-MM-dd') }
    $last
}
