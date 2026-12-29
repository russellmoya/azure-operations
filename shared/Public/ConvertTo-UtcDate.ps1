function ConvertTo-UtcDate {
    <#
    .SYNOPSIS
        Turns a date from an API (text, date or Unix seconds) into a UTC date. Returns nothing for an empty value.
    #>
    [CmdletBinding()]
    [OutputType([datetime])]
    param([Parameter(Position = 0)] [AllowNull()] [object] $Value)

    if ($null -eq $Value -or $Value -eq '') { return }
    if ($Value -is [datetime]) {
        if ($Value.Kind -eq [System.DateTimeKind]::Unspecified) {
            return [datetime]::SpecifyKind($Value, [System.DateTimeKind]::Utc)
        }
        return $Value.ToUniversalTime()
    }
    if ($Value -is [long] -or $Value -is [int]) {
        return [System.DateTimeOffset]::FromUnixTimeSeconds($Value).UtcDateTime
    }
    [System.DateTimeOffset]::Parse(
        [string]$Value,
        [cultureinfo]::InvariantCulture,
        [System.Globalization.DateTimeStyles]::AssumeUniversal
    ).UtcDateTime
}
