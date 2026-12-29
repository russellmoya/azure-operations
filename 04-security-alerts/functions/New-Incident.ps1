function New-Incident {
    <#
    .SYNOPSIS
        Builds an incident from its alerts, the most severe first.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] [object[]] $Alerts,
        [bool] $IsWide
    )

    $dates = @($Alerts | ForEach-Object Created | Sort-Object)
    [pscustomobject]@{
        Alerts    = @($Alerts | Sort-Object { Get-SeverityRank $_.Severity }, IsCopy, Created, Id)
        Users     = @($Alerts | ForEach-Object { $_.Users } | Sort-Object -Unique)
        Devices   = @($Alerts | ForEach-Object { $_.Devices } | Sort-Object -Unique)
        Addresses = @($Alerts | ForEach-Object { $_.Addresses } | Sort-Object -Unique)
        First     = $dates[0]
        Last      = $dates[-1]
        # Holds a user, device or address seen with many others
        IsWide    = $IsWide
        Change    = $null
        Facts     = $null
        Kind      = 'Other'
        Score     = 0
        Level     = 'Attention'
        Reasons   = @()
    }
}
