function Get-UserToVerify {
    <#
    .SYNOPSIS
        Returns the Entra numbers of the users in open alerts, the most severe alerts first.
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [object[]] $Alerts,
        [Parameter(Mandatory)] [hashtable] $Entities
    )

    $seen = @{}
    foreach ($alert in $Alerts | Sort-Object { Get-SeverityRank $_.Severity }, Created, Id) {
        foreach ($id in $alert.Users | ForEach-Object { $Entities[$_].Entra.Keys } | Sort-Object) {
            if (-not $seen.ContainsKey($id)) { $seen[$id] = $true; $id }
        }
    }
}
