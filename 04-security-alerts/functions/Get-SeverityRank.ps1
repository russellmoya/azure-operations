function Get-SeverityRank {
    <#
    .SYNOPSIS
        Order of the severities, the most severe first. Unknown counts as medium.
    #>
    [CmdletBinding()]
    [OutputType([int])]
    param([Parameter(Mandatory)] [string] $Severity)

    switch ($Severity) { 'High' { 0 } 'Low' { 2 } 'Informational' { 3 } default { 1 } }
}
