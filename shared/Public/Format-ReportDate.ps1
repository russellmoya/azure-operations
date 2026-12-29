function Format-ReportDate {
    <#
    .SYNOPSIS
        Shows a UTC date in the time zone chosen in the settings.
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter(Mandatory)] [object] $Context,
        [Parameter(Mandatory)] [datetime] $Date,
        [switch] $DayOnly
    )

    $zone = [System.TimeZoneInfo]::FindSystemTimeZoneById($Context.Settings.TimeZone)
    $local = [System.TimeZoneInfo]::ConvertTimeFromUtc($Date.ToUniversalTime(), $zone)
    $format = if ($DayOnly) { 'yyyy-MM-dd' } else { 'yyyy-MM-dd HH:mm' }
    $local.ToString($format, [cultureinfo]::InvariantCulture)
}
