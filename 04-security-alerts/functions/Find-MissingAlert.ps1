function Find-MissingAlert {
    <#
    .SYNOPSIS
        Compares the open alerts with the incidents. Returns those that are in no incident.
    #>
    [CmdletBinding()]
    param(
        [object[]] $Alerts,
        [object[]] $Incidents
    )

    $listed = @{}
    foreach ($alert in $Incidents | ForEach-Object { $_.Alerts }) { $listed["$($alert.Source)|$($alert.Id)"] = $true }
    $Alerts | Where-Object { -not $listed["$($_.Source)|$($_.Id)"] }
}
