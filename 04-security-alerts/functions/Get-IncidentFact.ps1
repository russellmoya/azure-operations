function Get-IncidentFact {
    <#
    .SYNOPSIS
        Adds the context of an incident: sensitive account, country, device, recent change, similar past alerts.
    .DESCRIPTION
        "NotVerified" means that we do not know. It is shown, and it forbids any lower score.
    .PARAMETER Sources
        The results of Read-AlertSource, by name.
    .PARAMETER History
        The alerts that are closed.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] [object] $Context,
        [Parameter(Mandatory)] [object] $Incident,
        [Parameter(Mandatory)] [hashtable] $Entities,
        [Parameter(Mandatory)] [hashtable] $Sources,
        [object[]] $History
    )

    $limits = $Context.Settings.Rules.Limits
    $hasUsers = $Incident.Users.Count -gt 0

    # 1. Sensitive account
    $sensitive = 'NotApplicable'
    if ($hasUsers) {
        $admins = @($Sources.Roles.Data) + @($Sources.EligibleRoles.Data) + @($Context.Settings.SensitiveAccounts)
        $ids = @($Incident.Users | ForEach-Object { $Entities[$_].Entra.Keys })
        $unknown = @($Incident.Users | Where-Object { $Entities[$_].Entra.Count -eq 0 })
        $sensitive = if ($ids | Where-Object { $_ -in $admins }) { 'Yes' }
        elseif ($unknown -or $Sources.Roles.Status -ne 'Done' -or $Sources.EligibleRoles.Status -eq 'Failed') { 'NotVerified' }
        else { 'No' }
    }

    # What was usual for each user, well before the first alert
    $usual = @{}
    foreach ($key in $Incident.Users) {
        $before = @(
            foreach ($signIns in $Sources.SignIns.Data | Where-Object { $Entities[$key].Entra.ContainsKey($_.User) }) {
                $signIns.Entries | Where-Object { $_.Date -lt $Incident.First.AddDays(- $limits.UsualGapDays) }
            }
        )
        $usual[$key] = @{
            IsKnown   = @($before | ForEach-Object { $_.Date.Date } | Sort-Object -Unique).Count -ge $limits.UsualDays
            Countries = @($before | Where-Object Country | Group-Object Country | Where-Object { @($_.Group | ForEach-Object { $_.Date.Date } | Sort-Object -Unique).Count -ge $limits.UsualDays } | ForEach-Object Name)
            Devices   = @($before | Where-Object Device | ForEach-Object Device | Sort-Object -Unique)
        }
    }

    # 2. Usual country, and 3. known device: each alert compares its own users with its own addresses and devices
    $countries = @()
    $devices = @()
    foreach ($alert in $Incident.Alerts) {
        foreach ($address in $alert.Addresses | ForEach-Object { $Entities[$_] }) {
            # A company or private address without a country says nothing.
            if (-not $address.Country -and -not $address.Links) { continue }
            $countries += foreach ($key in $alert.Users) {
                if (-not $address.Country -or -not $usual[$key].IsKnown) { 'NotVerified' }
                elseif ($address.Country -in $usual[$key].Countries) { 'Usual' }
                else { 'Unusual' }
            }
        }
        if (-not $alert.Users) { continue }
        $devices += foreach ($device in $alert.Devices | ForEach-Object { $Entities[$_] }) {
            $known = @(foreach ($key in $alert.Users) { $device.Entra.Keys | Where-Object { $_ -in $usual[$key].Devices } })
            if ($known) { 'Known' }
            elseif ($device.Entra.Count -eq 0 -or @($alert.Users | Where-Object { -not $usual[$_].IsKnown })) { 'NotVerified' }
            else { 'New' }
        }
    }
    $country = if (-not $countries) { 'NotApplicable' } else { @('Unusual', 'NotVerified', 'Usual' | Where-Object { $_ -in $countries })[0] }
    $device = if (-not $devices) { 'NotApplicable' } else { @('New', 'NotVerified', 'Known' | Where-Object { $_ -in $devices })[0] }

    # 4. Recent change, until now: an attacker often changes something after the first alert.
    $change = 'NotApplicable'
    $changeKinds = @()
    if ($hasUsers) {
        $from = $Incident.First.AddDays(- $limits.ChangeDays)
        $ids = @($Incident.Users | ForEach-Object { $Entities[$_].Entra.Keys })
        $read = @($Sources.Changes.Data | Where-Object { $_.User -in $ids })
        $changeKinds = @($read | ForEach-Object { $_.Entries } | Where-Object { $_.Date -ge $from } | ForEach-Object Kind | Sort-Object -Unique)
        # Entra keeps 30 days. Before that, "no change" would be a guess.
        $change = if ($changeKinds) { 'Recent' }
        elseif ($unknown -or $read.Count -lt $ids.Count -or $from -lt $Context.Now.AddDays(-30)) { 'NotVerified' }
        else { 'None' }
    }

    # 5. Similar past alerts: same product, detector and title, and a user or a device in common
    $originals = @($Incident.Alerts | Where-Object { -not $_.IsCopy })
    $harmlessCount = 0
    $realCount = 0
    # If the alerts were not read completely, a real attack may be missing from the history.
    $allHarmless = $originals.Count -gt 0 -and 'Failed' -notin $Sources.Defender.Status, $Sources.Sentinel.Status
    $checked = @{}
    foreach ($alert in $originals) {
        $signature = "$($alert.Product)|$($alert.Detector)|$($alert.Title)|$($alert.Users + $alert.Devices + $alert.Addresses)"
        if ($checked.ContainsKey($signature)) { continue }
        $checked[$signature] = $true
        $similar = @(
            $History | Where-Object {
                $alert.Title -and $_.Title -ceq $alert.Title -and $_.Product -eq $alert.Product -and $_.Detector -eq $alert.Detector -and
                @(@($_.Users) + @($_.Devices) | Where-Object { $_ -in $alert.Users -or $_ -in $alert.Devices })
            }
        )
        $harmless = @($similar | Where-Object Verdict -EQ 'Harmless')
        $harmlessCount += $harmless.Count
        $realCount += @($similar | Where-Object Verdict -EQ 'Real').Count

        $days = @($harmless | ForEach-Object { $_.Created.Date } | Sort-Object -Unique).Count
        $places = @($harmless | ForEach-Object { @($_.Users) + @($_.Devices) + @($_.Addresses) })
        $new = @(@($alert.Users) + @($alert.Devices) + @($alert.Addresses | Where-Object { $Entities[$_].Links }) | Where-Object { $_ -notin $places })
        if ($days -lt $limits.HarmlessDays -or $new) { $allHarmless = $false }
    }
    $past = if ($realCount) { 'Real' } elseif ($allHarmless) { 'Harmless' } elseif ($harmlessCount) { 'Some' } else { 'None' }

    [pscustomobject]@{
        Sensitive   = $sensitive
        Country     = $country
        Device      = $device
        Change      = $change
        ChangeKinds = $changeKinds
        Past        = $past
        PastCounts  = @($harmlessCount, $realCount)
    }
}
