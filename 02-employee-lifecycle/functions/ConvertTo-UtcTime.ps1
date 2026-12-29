function ConvertTo-UtcTime {
    <#
    .SYNOPSIS
        A day and an hour in the time zone of the settings, as a UTC date.
    #>
    [CmdletBinding()]
    [OutputType([datetime])]
    param(
        [Parameter(Mandatory)] [object] $Context,
        [Parameter(Mandatory)] [System.DateOnly] $Day,
        [string] $Time = '00:00'
    )

    $zone = [System.TimeZoneInfo]::FindSystemTimeZoneById($Context.Settings.TimeZone)
    $local = $Day.ToDateTime([System.TimeOnly]::ParseExact($Time, 'HH:mm', [cultureinfo]::InvariantCulture))
    [System.TimeZoneInfo]::ConvertTimeToUtc($local, $zone)
}
