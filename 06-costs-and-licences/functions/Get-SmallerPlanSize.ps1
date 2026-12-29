function Get-SmallerPlanSize {
    <#
    .SYNOPSIS
        Returns the next smaller size of the same family, with half the processors and memory. Nothing if there is none.
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param([Parameter(Mandatory)] [string] $Size)

    if ($Size -cnotmatch '^(B|S|P|I)(\d)(m?v\d)?$') { return }
    $family, $number, $version = $Matches[1], [int]$Matches[2], [string]$Matches[3]
    $smallest = if ($family -eq 'P' -and $version -in 'v3', 'v4') { 0 } else { 1 }
    if ($number -gt $smallest) { "$family$($number - 1)$version" }
}
