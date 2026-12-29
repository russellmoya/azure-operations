function Get-AlertEntity {
    <#
    .SYNOPSIS
        Reads the users, devices and addresses in the evidence of a Defender alert.
    .DESCRIPTION
        Ids go from the strongest to the weakest. A name chosen by its owner is always last.
        Links is $false when the entity proves nothing in common between two alerts.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] [object] $Context,
        [AllowNull()] [object[]] $Evidence
    )

    foreach ($entry in $Evidence) {
        $type = Get-ODataType $entry

        $account = Get-Field $entry 'userAccount'
        $mailbox = if ($type -eq 'mailboxEvidence') { (Get-Field $entry 'upn') ?? (Get-Field $entry 'primaryAddress') }
        elseif ($type -eq 'analyzedMessageEvidence') { Get-Field $entry 'recipientEmailAddress' }
        if ($account -or $mailbox) {
            $entra = Get-Field $account 'azureAdUserId'
            $sid = [string](Get-Field $account 'userSid')
            # Accounts of Windows itself, by number. A name could be chosen to look like one of them.
            if ($sid -match '^S-1-5-(18|19|20|80|90|96)(-|$)') { continue }

            $login = (Get-Field $account 'userPrincipalName') ?? $mailbox
            $short = Get-Field $account 'accountName'
            $domain = Get-Field $account 'domainName'
            $ids = @(
                if (Test-Identifier $entra) { "entra|$entra" }
                if ($sid -match '^S-1-[\d-]{5,}$') { "sid|$sid" }
                if ($login -match '^\S+@\S+$') { "name|$login" }
                elseif ($short -and $domain) { "name|$domain\$short" }
            )
            [pscustomobject]@{
                Type    = 'User'
                Ids     = @($ids | ForEach-Object { $_.ToLowerInvariant() })
                Names   = @($login, $mailbox, $short, (Get-Field $account 'displayName'), (Get-Field $entry 'displayName'), $(if ($login) { ([string]$login).Split('@')[0] }), $entra, $sid)
                Country = $null
                Links   = $ids.Count -gt 0
            }
        }
        elseif ($type -eq 'deviceEvidence') {
            $defender = [string](Get-Field $entry 'mdeDeviceId')
            $entra = Get-Field $entry 'azureAdDeviceId'
            $dns = Get-Field $entry 'deviceDnsName'
            $ids = @(
                if ($defender -match '^[0-9a-fA-F-]{32,}$' -and $defender -notmatch '^[0-]+$') { "defender|$defender" }
                if (Test-Identifier $entra) { "entra|$entra" }
                if ($dns) { "name|$dns" }
            )
            [pscustomobject]@{
                Type    = 'Device'
                Ids     = @($ids | ForEach-Object { $_.ToLowerInvariant() })
                Names   = @($dns, (Get-Field $entry 'hostName'), $(if ($dns) { ([string]$dns).Split('.')[0] }), $defender, $entra)
                Country = $null
                Links   = $ids.Count -gt 0
            }
        }
        elseif ($type -eq 'ipEvidence') {
            $address = ([string](Get-Field $entry 'ipAddress')).Trim().ToLowerInvariant() -replace '^::ffff:(?=\d+\.)', ''
            if (-not $address) { continue }
            # Two homes can both use 192.168.1.10. Company addresses are used by everyone.
            $private = $address -match '^(0|10|127|169\.254|192\.168|172\.(1[6-9]|2\d|3[01])|100\.(6[4-9]|[7-9]\d|1[01]\d|12[0-7]))\.|^::1?$|^f[cd][0-9a-f]{2}:|^fe[89ab][0-9a-f]:'
            $company = @($Context.Settings.SharedAddresses | Where-Object { $address -like $_ }).Count -gt 0
            $country = ([string](Get-Field $entry 'countryLetterCode')).ToUpperInvariant()
            [pscustomobject]@{
                Type    = 'Address'
                Ids     = @("address|$address")
                Names   = @($address)
                Country = if ($country -notmatch '^[A-Z]{2}$') { $null } elseif ($country -eq 'UK') { 'GB' } else { $country }
                Links   = -not ($private -or $company)
            }
        }
    }
}
