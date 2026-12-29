function New-AlertRecord {
    <#
    .SYNOPSIS
        Builds one alert in the same form for Defender and Sentinel. Copies only the fields that are needed.
    .DESCRIPTION
        A missing field becomes "unknown": an alert that is not complete must stay in the list.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] [object] $Context,
        [Parameter(Mandatory)] [ValidateSet('Defender', 'Sentinel')] [string] $Source,
        [AllowNull()] [object] $Id,
        [AllowNull()] [object] $Title,
        [AllowNull()] [object] $Severity,
        [bool] $Open = $true,
        [AllowNull()] [object] $Verdict,
        [string] $Product,
        [AllowNull()] [object] $Detector,
        [object[]] $Categories = @(),
        [AllowNull()] [object] $Created,
        [AllowNull()] [object] $IncidentNumber,
        [bool] $IsCopy,
        [object[]] $Entities = @(),
        [AllowNull()] [object] $Link
    )

    $date = $null
    try { $date = ConvertTo-UtcDate $Created }
    catch { Write-Host 'An alert has a date that cannot be read. The time of this report is used.' }

    [pscustomobject]@{
        Source         = $Source
        Id             = [string]$Id
        Title          = [string]$Title
        Severity       = if ($Severity -in 'High', 'Medium', 'Low', 'Informational') { ([string]$Severity).Substring(0, 1).ToUpperInvariant() + ([string]$Severity).Substring(1).ToLowerInvariant() } else { 'Unknown' }
        Open           = $Open
        # Only a clear decision counts. "Closed" without a classification proves nothing.
        Verdict        = switch ($Verdict) {
            { $_ -in 'falsePositive', 'informationalExpectedActivity', 'benignPositive' } { 'Harmless'; break }
            'truePositive' { 'Real'; break }
            default { 'None' }
        }
        Product        = $Product
        Detector       = [string]$Detector
        Categories     = @($Categories | ForEach-Object { [string]$_ })
        Created        = $date ?? $Context.Now
        IncidentNumber = [string]$IncidentNumber
        IsCopy         = $IsCopy
        Entities       = @($Entities)
        # Filled by Resolve-AlertEntity: one key for each user, device and address
        Users          = @()
        Devices        = @()
        Addresses      = @()
        # Only the two Microsoft portals. A link comes from outside, like the rest.
        Link           = if ($Link -match '^https://(security\.microsoft\.com|portal\.azure\.com)/[^\s()<>"''@]*$') { [string]$Link } else { 'https://security.microsoft.com/alerts' }
    }
}
