<#
.SYNOPSIS
    5b. Expiry dates of the secrets and certificates of Entra app registrations.
.NOTES
    Do not add $select to this request. With "keyCredentials" in $select, Graph also
    returns the keys. Graph always returns the first characters of a secret ("hint"):
    this check reads only the name, the identifiers and the end date.
#>
[CmdletBinding()]
param([Parameter(Mandatory)] [object] $Context)

$check = 'EntraCredentials'
$old = 0

foreach ($app in Invoke-ReadOnlyRequest -Context $Context -Service Graph -Uri 'https://graph.microsoft.com/v1.0/applications?$top=100' -All) {
    $appId = Get-Field $app 'appId' -Required
    $credentials = @(
        foreach ($kind in @{ Field = 'passwordCredentials'; Label = 'Kind.Secret' }, @{ Field = 'keyCredentials'; Label = 'Kind.Certificate' }) {
            foreach ($credential in Get-Field $app $kind.Field) {
                $expires = ConvertTo-UtcDate (Get-Field $credential 'endDateTime' -Required)
                [pscustomobject]@{
                    Id      = Get-Field $credential 'keyId' -Required
                    Label   = Get-Text -Context $Context -Key $kind.Label
                    Expires = $expires
                    State   = Get-ExpirationLevel -Context $Context -Expires $expires
                }
            }
        }
    )
    $hasValid = @($credentials | Where-Object { $_.State -notin 'Expired', 'Old' }).Count -gt 0

    foreach ($credential in $credentials) {
        if ($credential.State -eq 'None') { continue }
        # An expired credential that was replaced, or forgotten long ago, is not urgent.
        if ($credential.State -eq 'Old' -or ($credential.State -eq 'Expired' -and $hasValid)) { $old++; continue }

        $name = (Get-Field $app 'displayName') ?? $appId
        $date = Format-ReportDate -Context $Context -Date $credential.Expires -DayOnly
        $item = @{
            Id   = "entra:${appId}:$($credential.Id)"
            Link = "https://entra.microsoft.com/#view/Microsoft_AAD_RegisteredApps/ApplicationMenuBlade/~/Credentials/appId/$appId"
        }
        if ($credential.State -eq 'Expired') {
            New-ReportItem -Context $Context -Check $check -Level Critical -Text 'Entra.Expired' -Values $credential.Label, $name, $date -Since $credential.Expires @item
        }
        else {
            $days = [Math]::Floor(($credential.Expires - $Context.Now).TotalDays)
            $since = $credential.Expires.AddDays(- $Context.Settings.Limits.ExpirationDays)
            New-ReportItem -Context $Context -Check $check -Level $credential.State -Text 'Entra.Soon' -Values $credential.Label, $name, $date, $days -Since $since @item
        }
    }
}

if ($old) {
    New-ReportItem -Context $Context -Check $check -Level Information -Id 'entra:old' -Text 'Entra.Old' -Values $old -Link 'https://entra.microsoft.com/#view/Microsoft_AAD_RegisteredApps/ApplicationsListBlade'
}
