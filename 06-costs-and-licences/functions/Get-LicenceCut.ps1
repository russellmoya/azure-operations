function Get-LicenceCut {
    <#
    .SYNOPSIS
        Returns how many licences of a product can really be given back for one reason.
    .DESCRIPTION
        The reasons share one number: bought - assigned - reserve + freed, never below 0. Each reason takes its
        part in a fixed order, so the same licence is never counted twice. A refused reason frees nothing.
    #>
    [CmdletBinding()]
    [OutputType([int])]
    param(
        [Parameter(Mandatory)] [object] $Context,
        [Parameter(Mandatory)] [object] $Product,
        [Parameter(Mandatory)] [ValidateSet('Unassigned', 'Blocked', 'Duplicate', 'Inactive')] [string] $Reason
    )

    $free = $Product.Bought - $Product.Assigned - $Product.Spare
    if ($free -gt 0 -and (Test-NoAction -Context $Context -Id "licence-unassigned:$($Product.Sku)" -Quantity $free)) { $free = 0 }
    $given = 0
    foreach ($step in 'Unassigned', 'Blocked', 'Duplicate', 'Inactive') {
        if ($step -ne 'Unassigned') {
            $count = $Product.$step
            if ($count -and -not (Test-NoAction -Context $Context -Id "licence-${step}:$($Product.Sku)" -Quantity $count)) { $free += $count }
        }
        $possible = [Math]::Max(0, $free)
        if ($step -eq $Reason) { return $possible - $given }
        $given = $possible
    }
}
