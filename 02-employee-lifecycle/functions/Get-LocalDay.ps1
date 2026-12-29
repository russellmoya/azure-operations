function Get-LocalDay {
    <#
    .SYNOPSIS
        Today, in the time zone of the settings. At 20:00 in Montreal it is already tomorrow in UTC.
    #>
    [CmdletBinding()]
    [OutputType([System.DateOnly])]
    param([Parameter(Mandatory)] [object] $Context)

    $zone = [System.TimeZoneInfo]::FindSystemTimeZoneById($Context.Settings.TimeZone)
    [System.DateOnly]::FromDateTime([System.TimeZoneInfo]::ConvertTimeFromUtc($Context.Now, $zone))
}
