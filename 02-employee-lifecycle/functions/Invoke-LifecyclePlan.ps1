function Invoke-LifecyclePlan {
    <#
    .SYNOPSIS
        Goes through the steps in order. Without CanChange, it only completes the lists of the report.
    .PARAMETER Approved
        Keys of the approved plan. Something else is never done.
    .DESCRIPTION
        Departure: every step is tried, even if one fails, and a change that is new since the approval is left
        for the next plan. So nobody can stop their own block by joining one more group.
        Arrival and role change: the first problem stops this person, before anything is removed.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] [object] $Context,
        [Parameter(Mandatory)] [object] $Plan,
        [AllowEmptyCollection()] [string[]] $Approved = @()
    )

    foreach ($kind in 'Departure', 'RoleChange', 'Arrival') {
        foreach ($person in $Plan.People | Where-Object Kind -EQ $kind) {
            $unknown = @($person.Steps | Where-Object { $_.IsChange -and $_.Key -notin $Approved })
            $isStopped = $false
            foreach ($step in $person.Steps) {
                if ($step.IsChange) {
                    if (-not $Context.CanChange) { continue }
                    if ($step -in $unknown -or ($unknown -and $kind -ne 'Departure')) { $step.State = 'NotApproved'; continue }
                    if ($isStopped) { $step.State = 'NotTried'; continue }
                }
                try {
                    if ($step.Name -eq 'ListDevices') { $step.Values = @(Get-DeviceText -Context $Context -Id $person.Account.Id) }
                    elseif ($step.IsChange) {
                        Send-Change -Context $Context -Person $person -Step $step
                        $step.State = 'Done'
                    }
                }
                catch {
                    $step.State = 'Failed'
                    $step.Problem = Get-StopText -Context $Context -ErrorRecord $_
                    $isStopped = $kind -ne 'Departure'
                }
            }
        }
    }
}
