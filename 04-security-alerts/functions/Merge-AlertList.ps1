function Merge-AlertList {
    <#
    .SYNOPSIS
        Removes the alerts received twice under the same number. Gives a number to those without one.
    #>
    [CmdletBinding()]
    param([object[]] $Alerts)

    $seen = @{}
    $missing = 0
    foreach ($alert in $Alerts) {
        if (-not $alert.Id) { $missing++; $alert.Id = "no-number-$missing" }
        $key = "$($alert.Source)|$($alert.Id)"
        if ($seen.ContainsKey($key)) { continue }
        $seen[$key] = $true
        $alert
    }
}
