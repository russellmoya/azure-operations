<#
.SYNOPSIS
    5a. Expiry dates of Key Vault secrets and certificates. The lists hold names and dates, never values.
#>
[CmdletBinding()]
param([Parameter(Mandatory)] [object] $Context)

$check = 'KeyVaultExpirations'
if (-not $Context.Settings.ResourceGroups) { Stop-Check -Reason NothingConfigured }

$vaults = @()
$allGroupsRead = $true
foreach ($group in $Context.Settings.ResourceGroups) {
    try { $vaults += @(Get-GroupResource -Context $Context -Group $group -Type 'Microsoft.KeyVault/vaults') }
    catch {
        $allGroupsRead = $false
        New-FailedCheckItem -Context $Context -Check $check -ErrorRecord $_ -Target $group
    }
}
if (-not $vaults -and $allGroupsRead) {
    New-ReportItem -Context $Context -Check $check -Level Information -Id 'vault:none' -Text 'Vault.None' -Link 'https://portal.azure.com/#browse/Microsoft.KeyVault%2Fvaults'
}

foreach ($vault in $vaults) {
    $link = Get-PortalLink $vault.id
    $old = 0
    $noDate = 0
    try {
        foreach ($kind in 'secrets', 'certificates') {
            $uri = "https://$($vault.name).vault.azure.net/${kind}?api-version=7.4&maxresults=25"
            foreach ($entry in Invoke-ReadOnlyRequest -Context $Context -Service KeyVault -Uri $uri -All) {
                if ((Get-Field $entry 'attributes.enabled') -eq $false) { continue }
                # Each certificate also has a hidden secret. It would be counted twice.
                if ($kind -eq 'secrets' -and (Get-Field $entry 'managed')) { continue }

                $expires = ConvertTo-UtcDate (Get-Field $entry 'attributes.exp')
                if (-not $expires) { $noDate++; continue }

                $state = Get-ExpirationLevel -Context $Context -Expires $expires
                if ($state -eq 'None') { continue }
                if ($state -eq 'Old') { $old++; continue }

                $name = (Get-Field $entry 'id' -Required).Split('/')[4]
                $label = Get-Text -Context $Context -Key $(if ($kind -eq 'secrets') { 'Kind.Secret' } else { 'Kind.Certificate' })
                $date = Format-ReportDate -Context $Context -Date $expires -DayOnly
                $item = @{ Id = "vault:$($vault.name):${kind}:$name"; Link = $link }
                if ($state -eq 'Expired') {
                    New-ReportItem -Context $Context -Check $check -Level Critical -Text 'Vault.Expired' -Values $label, $name, $vault.name, $date -Since $expires @item
                }
                else {
                    $days = [Math]::Floor(($expires - $Context.Now).TotalDays)
                    $since = $expires.AddDays(- $Context.Settings.Limits.ExpirationDays)
                    New-ReportItem -Context $Context -Check $check -Level $state -Text 'Vault.Soon' -Values $label, $name, $vault.name, $date, $days -Since $since @item
                }
            }
        }
        if ($old) { New-ReportItem -Context $Context -Check $check -Level Information -Id "vault:$($vault.name):old" -Text 'Vault.Old' -Values $vault.name, $old -Link $link }
        if ($noDate) { New-ReportItem -Context $Context -Check $check -Level Information -Id "vault:$($vault.name):no-date" -Text 'Vault.NoDate' -Values $vault.name, $noDate -Link $link }
    }
    catch {
        New-FailedCheckItem -Context $Context -Check $check -ErrorRecord $_ -Target $vault.name -Link $link
    }
}
