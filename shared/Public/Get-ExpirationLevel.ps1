function Get-ExpirationLevel {
    <#
    .SYNOPSIS
        Classifies an expiry date: None, Attention, Critical, Expired, or Old (expired long ago, probably unused).
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter(Mandatory)] [object] $Context,
        [Parameter(Mandatory)] [datetime] $Expires
    )

    $limits = $Context.Settings.Limits
    $days = ($Expires - $Context.Now).TotalDays
    if ($days -le - $limits.OldExpiredDays) { 'Old' }
    elseif ($days -le 0) { 'Expired' }
    elseif ($days -le $limits.ExpirationCriticalDays) { 'Critical' }
    elseif ($days -le $limits.ExpirationDays) { 'Attention' }
    else { 'None' }
}
