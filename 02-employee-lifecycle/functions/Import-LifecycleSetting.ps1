function Import-LifecycleSetting {
    <#
    .SYNOPSIS
        Reads the settings file and refuses it, with a clear list, if something is wrong.
        An empty value is accepted here. Assert-Setting stops the run that needs it.
    #>
    [CmdletBinding()]
    [OutputType([hashtable])]
    param([Parameter(Mandatory)] [string] $Path)

    $settings = Import-PowerShellDataFile -LiteralPath $Path
    $errors = [System.Collections.Generic.List[string]]::new()
    $needed = 'Language', 'TimeZone', 'Domain', 'UsageLocation', 'Subscriptions', 'PassVault', 'PassStart', 'PassMinutes', 'Departments'
    foreach ($key in $needed) { if (-not $settings.ContainsKey($key)) { $errors.Add("$key is missing.") } }

    if (-not $errors) {
        if ($settings.Language -notin 'en', 'fr') { $errors.Add('Language must be en or fr.') }
        $zone = $null
        if (-not [System.TimeZoneInfo]::TryFindSystemTimeZoneById($settings.TimeZone, [ref]$zone)) { $errors.Add('TimeZone is unknown.') }
        if ($settings.Domain -and $settings.Domain -notmatch '^[a-z0-9-]+(\.[a-z0-9-]+)+$') { $errors.Add('Domain is not valid.') }
        if ($settings.UsageLocation -and $settings.UsageLocation -cnotmatch '^[A-Z]{2}$') { $errors.Add('UsageLocation must be two capital letters.') }
        if ($settings.PassVault -and $settings.PassVault -notmatch '^[a-z0-9-]{3,24}$') { $errors.Add('PassVault must be the name of a Key Vault, not its address.') }
        if ($settings.PassStart -notmatch '^([01]\d|2[0-3]):[0-5]\d$') { $errors.Add('PassStart must look like 08:00.') }
        if ($settings.PassMinutes -isnot [int] -or $settings.PassMinutes -lt 10 -or $settings.PassMinutes -gt 43200) { $errors.Add('PassMinutes must be between 10 and 43200.') }
        foreach ($subscription in $settings.Subscriptions) {
            $id = [guid]::Empty
            if (-not [guid]::TryParse($subscription, [ref]$id)) { $errors.Add('Subscriptions holds a value that is not valid.') }
        }

        $prefix = (Get-SafetyRule).Prefix
        foreach ($name in $settings.Departments.Keys) {
            $department = $settings.Departments[$name]
            foreach ($key in 'Group', 'Licence', 'Access') { if (-not $department[$key]) { $errors.Add("Departments.$name.$key is empty.") } }
            foreach ($group in @($department['Group'], $department['Licence']) + @($department['Access']) | Where-Object { $_ }) {
                if ($group -notlike "$prefix*") { $errors.Add("Departments.${name}: the group $group must start with $prefix.") }
            }
        }
        # An empty table is "true" in PowerShell. Assert-Setting must see it as empty.
        if (-not $settings.Departments.Count) { $settings.Departments = $null }
    }
    if ($errors) { throw "The settings are not valid:`n- $($errors -join "`n- ")" }
    $settings
}
