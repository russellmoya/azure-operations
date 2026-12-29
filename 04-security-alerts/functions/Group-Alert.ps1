function Group-Alert {
    <#
    .SYNOPSIS
        Groups the open alerts that share a user, a device or an address into incidents.
    .DESCRIPTION
        Two alerts are linked if the time between them is at most GroupHours, or if Defender gave
        them the same incident number. An entity seen with many others links only alerts with the
        same title: otherwise one shared computer would join everything, and hide a real problem.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] [object] $Context,
        [object[]] $Alerts,
        [Parameter(Mandatory)] [hashtable] $Entities
    )

    $limits = $Context.Settings.Limits
    $sorted = @($Alerts | Sort-Object Created, Id)

    # With how many users or devices was each entity seen?
    $seenWith = @{}
    foreach ($alert in $sorted) {
        foreach ($key in @($alert.Users) + @($alert.Devices) + @($alert.Addresses)) {
            if (-not $seenWith.ContainsKey($key)) { $seenWith[$key] = @{} }
            $others = switch ($Entities[$key].Type) { 'User' { $alert.Devices } 'Device' { $alert.Users } default { @($alert.Users) + @($alert.Devices) } }
            foreach ($other in $others) { $seenWith[$key][$other] = $true }
        }
    }

    # For each link, the positions of its alerts, in order of time
    $links = @{}
    $wide = @{}
    for ($i = 0; $i -lt $sorted.Count; $i++) {
        $alert = $sorted[$i]
        $names = @(
            foreach ($key in @($alert.Users) + @($alert.Devices) + @($alert.Addresses)) {
                if (-not $Entities[$key].Links) { continue }
                if ($seenWith[$key].Count -gt $limits.MaxLinked) {
                    $wide[$i] = $true
                    "$key|$($alert.Product)|$($alert.Detector)|$($alert.Title)"
                }
                else { $key }
            }
            if ($alert.IncidentNumber) { "incident|$($alert.IncidentNumber)" }
        )
        foreach ($name in $names) {
            if (-not $links.ContainsKey($name)) { $links[$name] = [System.Collections.Generic.List[int]]::new() }
            $links[$name].Add($i)
        }
    }

    # Each alert starts alone, then each link joins two groups.
    $parent = @{}
    for ($i = 0; $i -lt $sorted.Count; $i++) { $parent[$i] = $i }
    foreach ($name in $links.Keys) {
        $positions = $links[$name]
        for ($j = 1; $j -lt $positions.Count; $j++) {
            $hours = ($sorted[$positions[$j]].Created - $sorted[$positions[$j - 1]].Created).TotalHours
            if ($hours -gt $limits.GroupHours -and $name -notlike 'incident|*') { continue }
            $a = $positions[$j - 1]
            $b = $positions[$j]
            while ($parent[$a] -ne $a) { $a = $parent[$a] }
            while ($parent[$b] -ne $b) { $b = $parent[$b] }
            if ($a -ne $b) { $parent[$b] = $a }
        }
    }

    $groups = [ordered]@{}
    for ($i = 0; $i -lt $sorted.Count; $i++) {
        $root = $i
        while ($parent[$root] -ne $root) { $root = $parent[$root] }
        if (-not $groups.Contains("$root")) { $groups["$root"] = [System.Collections.Generic.List[int]]::new() }
        $groups["$root"].Add($i)
    }
    foreach ($group in $groups.Values) {
        New-Incident -Alerts @($group | ForEach-Object { $sorted[$_] }) -IsWide (@($group | Where-Object { $wide[$_] }).Count -gt 0)
    }
}
