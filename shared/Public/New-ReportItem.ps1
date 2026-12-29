function New-ReportItem {
    <#
    .SYNOPSIS
        Builds one item of the report: what, since when, impact, action and link.
    .PARAMETER Id
        Stays the same from one day to the next. Used to compare with the previous report.
    .PARAMETER Text
        Name of the texts to use: "<Text>.What", "<Text>.Impact" and "<Text>.Action".
    .PARAMETER Values
        Values for the texts. They come from outside, so they are always cleaned.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] [object] $Context,
        [Parameter(Mandatory)] [string] $Check,
        [Parameter(Mandatory)] [ValidateSet('Critical', 'Attention', 'Information')] [string] $Level,
        [Parameter(Mandatory)] [string] $Id,
        [Parameter(Mandatory)] [string] $Text,
        [object[]] $Values = @(),
        [AllowNull()] [object] $Since,
        [AllowEmptyString()] [string] $Link
    )

    $safe = @($Values | ForEach-Object { Protect-Text $_ })
    # Only web links, and nothing that could end the Markdown link early.
    $safeLink = if ($Link -match '^https?://') { $Link -replace '\s', '%20' -replace '\(', '%28' -replace '\)', '%29' } else { '' }
    # The Id is saved for the next report. If a name holds an email address, keep a fingerprint instead.
    $safeId = if ($Id -match '\S@\S') { "${Check}:$(Get-ShortHash $Id)" } else { $Id }

    [pscustomobject]@{
        PSTypeName = 'ReportItem'
        Id         = $safeId.ToLowerInvariant()
        Check      = $Check
        Level      = $Level
        What       = Get-Text -Context $Context -Key "$Text.What" -Values $safe
        Impact     = Get-Text -Context $Context -Key "$Text.Impact" -Values $safe
        Action     = Get-Text -Context $Context -Key "$Text.Action" -Values $safe
        Since      = ConvertTo-UtcDate $Since
        Link       = $safeLink
        CannotRun  = $false
        Change     = $null
        FirstSeen  = $null
    }
}
