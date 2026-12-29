function Compare-Report {
    <#
    .SYNOPSIS
        Compares with the previous report: new, still open, solved, or not verified.
    .DESCRIPTION
        Only critical and attention items can be new, open or solved. For information items,
        only the first date is kept. An item that is gone counts as solved only if its check
        ran completely. Otherwise it is kept as "not verified".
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

    $items = @($Results | ForEach-Object { $_.Items })
    $openIds = @($items | Where-Object { $_.Level -ne 'Information' } | ForEach-Object { $_.Id })
    $state = [System.Collections.Generic.List[object]]::new()
    foreach ($item in $items) {
        $before = $previous[$item.Id]
        $item.FirstSeen = if ($before) { ConvertTo-UtcDate $before.firstSeen } else { $Context.Now }
        if ($Context.PreviousState -and $item.Level -ne 'Information') {
            $item.Change = if ($before -and $before.level -ne 'Information') { 'Open' } else { 'New' }
        }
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
    $gone = @($previous.Values | Where-Object { $_.level -ne 'Information' -and $_.id -notin $openIds } | Sort-Object id)
    $solved = @($gone | Where-Object { $_.check -in $completed })
    # A check that could not run and is now off has nothing left to verify.
    $unknown = @($gone | Where-Object { $_.check -notin $completed -and -not $_.cannotRun })
    foreach ($item in $unknown) { $state.Add($item) }

    # When each check last ran completely. The next run looks back to that date.
    $checks = [ordered]@{}
    foreach ($result in $Results) {
        $date = if ($result.Status -eq 'Done') { $Context.Now } else { Get-Field $Context.PreviousState "checks.$($result.Name)" }
        if ($date) { $checks[$result.Name] = $date }
    }

    [pscustomobject]@{
        Solved  = $solved
        Unknown = $unknown
        State   = [ordered]@{
            version = 1
            date    = $Context.Now
            checks  = $checks
            items   = $state.ToArray()
        }
    }
}
