function Get-AlertLine {
    <#
    .SYNOPSIS
        Puts the duplicates of an incident on one line, with their count, dates and all their links.
    .DESCRIPTION
        Duplicates have the same title, severity, product, detector, users, devices and addresses.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] [object] $Context,
        [Parameter(Mandatory)] [object] $Incident,
        [Parameter(Mandatory)] [hashtable] $Aliases
    )

    $groups = [ordered]@{}
    foreach ($alert in $Incident.Alerts) {
        $key = "$($alert.IsCopy)|$($alert.Severity)|$($alert.Product)|$($alert.Detector)|$($alert.Title)|$(@($alert.Users) + @($alert.Devices) + @($alert.Addresses))"
        if (-not $groups.Contains($key)) { $groups[$key] = [System.Collections.Generic.List[object]]::new() }
        $groups[$key].Add($alert)
    }
    foreach ($group in $groups.Values) {
        $dates = @($group | ForEach-Object Created | Sort-Object)
        $product = $Context.Settings.Rules.Products[$group[0].Product]
        [pscustomobject]@{
            Title    = if ($group[0].Title) { Hide-PersonalData -Context $Context -Text $group[0].Title -Aliases $Aliases } else { Get-Text -Context $Context -Key 'Report.NoTitle' }
            Severity = $group[0].Severity
            Product  = if ($product) { $product.Name } else { Get-Text -Context $Context -Key 'Report.OtherProduct' }
            IsCopy   = $group[0].IsCopy
            Count    = $group.Count
            First    = $dates[0]
            Last     = $dates[-1]
            Links    = @($group | ForEach-Object Link)
        }
    }
}
