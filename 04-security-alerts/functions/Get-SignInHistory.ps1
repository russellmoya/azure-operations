function Get-SignInHistory {
    <#
    .SYNOPSIS
        Reads the successful sign-ins of each user in the last 30 days: date, country and device number only.
    .DESCRIPTION
        Returns one object per user, only when all the pages of this user were read.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] [object] $Context,
        [string[]] $Users
    )

    # Entra keeps 30 days with a P1 or P2 licence.
    $since = $Context.Now.AddDays(-30).ToString('yyyy-MM-ddTHH:mm:ssZ', [cultureinfo]::InvariantCulture)
    foreach ($user in $Users) {
        $filter = "userId eq '$user' and createdDateTime ge $since and status/errorCode eq 0"
        $signIns = @(
            foreach ($signIn in Invoke-ReadOnlyRequest -Context $Context -Service Graph -Uri "https://graph.microsoft.com/v1.0/auditLogs/signIns?`$filter=$filter&`$top=1000" -All) {
                [pscustomobject]@{
                    Date    = ConvertTo-UtcDate (Get-Field $signIn 'createdDateTime' -Required)
                    Country = ([string](Get-Field $signIn 'location.countryOrRegion')).ToUpperInvariant() -replace '^UK$', 'GB'
                    Device  = ([string](Get-Field $signIn 'deviceDetail.deviceId')).ToLowerInvariant()
                }
            }
        )
        [pscustomobject]@{ User = $user; Entries = $signIns }
    }
}
