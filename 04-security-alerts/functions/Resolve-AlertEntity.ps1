function Resolve-AlertEntity {
    <#
    .SYNOPSIS
        Recognises the same user, device or address in several alerts, and gives each one a key.
    .DESCRIPTION
        Fills Users, Devices and Addresses of each alert. Returns the entities by key.
    #>
    [CmdletBinding()]
    [OutputType([hashtable])]
    param([object[]] $Alerts)

    $stronger = @{}
    foreach ($entity in $Alerts | ForEach-Object { $_.Entities } | Where-Object { $_.Ids.Count -gt 1 }) {
        for ($i = 1; $i -lt $entity.Ids.Count; $i++) {
            $id = "$($entity.Type)|$($entity.Ids[$i])"
            if (-not $stronger.ContainsKey($id)) { $stronger[$id] = @{} }
            $stronger[$id]["$($entity.Type)|$($entity.Ids[0])"] = $true
        }
    }

    $entities = @{}
    $alone = 0
    foreach ($alert in $Alerts) {
        $keys = foreach ($entity in $alert.Entities) {
            # Without any identifier, it is shown but it is nobody else.
            $key = if ($entity.Ids.Count) { Get-EntityRoot -Id "$($entity.Type)|$($entity.Ids[0])" -Stronger $stronger } else { $alone++; "$($entity.Type)|alone|$alone" }
            if (-not $entities.ContainsKey($key)) {
                $entities[$key] = [pscustomobject]@{ Key = $key; Type = $entity.Type; Links = $entity.Links; Names = @{}; Entra = @{}; Country = $null }
            }
            foreach ($name in $entity.Names | Where-Object { $_ }) { $entities[$key].Names[[string]$name] = $true }
            foreach ($id in $entity.Ids | Where-Object { $_ -like 'entra|*' }) { $entities[$key].Entra[$id.Substring(6)] = $true }
            if ($entity.Country) { $entities[$key].Country = $entity.Country }
            [pscustomobject]@{ Type = $entity.Type; Key = $key }
        }
        $alert.Users = @($keys | Where-Object Type -EQ 'User' | ForEach-Object Key | Sort-Object -Unique)
        $alert.Devices = @($keys | Where-Object Type -EQ 'Device' | ForEach-Object Key | Sort-Object -Unique)
        $alert.Addresses = @($keys | Where-Object Type -EQ 'Address' | ForEach-Object Key | Sort-Object -Unique)
    }
    $entities
}
