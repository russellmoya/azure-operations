function Compare-Report {
    <#
    .SYNOPSIS
        Compares with the previous report: new, still open, solved, or not verified.
    .DESCRIPTION
        Only critical and attention items are followed. An item that is gone counts as solved
        only if its check ran completely. Otherwise it is kept as "not verified".
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] [object] $Context,
        [Parameter(Mandatory)] [object[]] $Results
    )

    $previous = @{}
    if ($Context.PreviousState) {
        foreach ($item in $Context.PreviousState.items) { $previous[$item.id] = $item }
    }

    $followed = @($Results | ForEach-Object { $_.Items } | Where-Object { $_.Level -ne 'Information' })
    $followedIds = @($followed | ForEach-Object { $_.Id })
    $state = [System.Collections.Generic.List[object]]::new()
    foreach ($item in $followed) {
        $before = $previous[$item.Id]
        $item.FirstSeen = if ($before) { ConvertTo-UtcDate $before.firstSeen } else { $Context.Now }
        if ($Context.PreviousState) { $item.Change = if ($before) { 'Open' } else { 'New' } }
        $state.Add([ordered]@{
                id        = $item.Id
                check     = $item.Check
                level     = $item.Level
                what      = $item.What
                since     = $item.Since
                firstSeen = $item.FirstSeen
                cannotRun = $item.CannotRun
            })
    }

    $completed = @($Results | Where-Object Status -EQ 'Done' | ForEach-Object Name)
    $gone = @($previous.Values | Where-Object { $_.id -notin $followedIds } | Sort-Object id)
    $solved = @($gone | Where-Object { $_.check -in $completed })
    # A check that could not run and is now off has nothing left to verify.
    $unknown = @($gone | Where-Object { $_.check -notin $completed -and -not $_.cannotRun })
    foreach ($item in $unknown) { $state.Add($item) }

    [pscustomobject]@{
        Solved  = $solved
        Unknown = $unknown
        State   = [ordered]@{
            version = 1
            date    = $Context.Now
            items   = $state.ToArray()
        }
    }
}
