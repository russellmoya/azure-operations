function Import-AlertSetting {
    <#
    .SYNOPSIS
        Reads the settings file and refuses it, with a clear list, if something is wrong.
    .PARAMETER AllowExample
        Accepts the example subscription. Used by the demo mode only.
    #>
    [CmdletBinding()]
    [OutputType([hashtable])]
    param(
        [Parameter(Mandatory)] [string] $Path,
        [switch] $AllowExample
    )

    $settings = Import-PowerShellDataFile -LiteralPath $Path
    $errors = [System.Collections.Generic.List[string]]::new()
    $names = 'Defender', 'Sentinel', 'Roles', 'EligibleRoles', 'SignIns', 'Changes'

    foreach ($key in 'Language', 'TimeZone', 'Sentinel', 'Sources', 'SensitiveAccounts', 'SharedAddresses', 'Limits', 'AiSummary') {
        if (-not $settings.ContainsKey($key)) { $errors.Add("$key is missing.") }
    }
    if ($errors.Count -eq 0) {
        if ($settings.Language -notin 'en', 'fr') { $errors.Add('Language must be en or fr.') }
        $zone = $null
        if (-not [System.TimeZoneInfo]::TryFindSystemTimeZoneById($settings.TimeZone, [ref]$zone)) { $errors.Add('TimeZone is unknown.') }
        if ($settings.AiSummary -isnot [bool]) { $errors.Add('AiSummary must be $true or $false.') }

        $listed = @($settings.Sources | ForEach-Object { $_['Name'] })
        foreach ($name in $names | Where-Object { $_ -notin $listed }) { $errors.Add("The source $name is not in the settings. Add it, on or off.") }
        foreach ($name in $listed | Where-Object { $_ -notin $names }) { $errors.Add("The source $name does not exist.") }
        foreach ($group in $listed | Group-Object | Where-Object Count -GT 1) { $errors.Add("The source $($group.Name) is there twice.") }
        foreach ($source in $settings.Sources) {
            if ($source['Enabled'] -isnot [bool]) { $errors.Add("Enabled must be `$true or `$false for $($source['Name']).") }
        }
        $on = @($settings.Sources | Where-Object { $_['Enabled'] -eq $true } | ForEach-Object { $_['Name'] })
        if ('Defender' -notin $on -and 'Sentinel' -notin $on) { $errors.Add('Defender and Sentinel are both off: the report would prove nothing.') }

        if ('Sentinel' -in $on) {
            $id = [guid]::Empty
            if (-not [guid]::TryParse($settings.Sentinel['SubscriptionId'], [ref]$id)) { $errors.Add('Sentinel.SubscriptionId is not valid.') }
            elseif ($id -eq [guid]::Empty -and -not $AllowExample) { $errors.Add('Sentinel.SubscriptionId still has the example value. Complete it, or turn the source Sentinel off.') }
            foreach ($key in 'ResourceGroup', 'Workspace') {
                if ($settings.Sentinel[$key] -notmatch '^[\w.()-]+$') { $errors.Add("Sentinel.$key is not valid.") }
            }
        }

        foreach ($account in $settings.SensitiveAccounts) {
            # The value is not repeated: it could be a name.
            if (-not (Test-Identifier $account)) { $errors.Add('SensitiveAccounts accepts only Entra object numbers, not names.') }
        }
        foreach ($address in $settings.SharedAddresses) {
            if ($address -notmatch '^[0-9a-fA-F:.]{3,}\*?$') { $errors.Add('SharedAddresses accepts addresses such as 203.0.113.10 or 203.0.113.*.') }
        }
        foreach ($key in 'HistoryDays', 'GroupHours', 'MaxLinked', 'MaxUsers') {
            if ($settings.Limits[$key] -isnot [int] -or $settings.Limits[$key] -lt 1) { $errors.Add("Limits.$key must be a whole number, 1 or more.") }
        }
    }

    if ($errors.Count) { throw "The settings are not valid:`n- $($errors -join "`n- ")" }
    $settings
}
