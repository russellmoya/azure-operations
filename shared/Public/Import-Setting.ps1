function Import-Setting {
    <#
    .SYNOPSIS
        Reads the settings file and refuses it, with a clear list, if something is wrong.
    .PARAMETER ChecksFolder
        Folder of the checks. Each check must be in the settings, on or off, so none is forgotten silently.
    .PARAMETER AllowExample
        Accepts the example subscription. Used by the demo mode only.
    #>
    [CmdletBinding()]
    [OutputType([hashtable])]
    param(
        [Parameter(Mandatory)] [string] $Path,
        [Parameter(Mandatory)] [string] $ChecksFolder,
        [switch] $AllowExample
    )

    $settings = Import-PowerShellDataFile -LiteralPath $Path
    $errors = [System.Collections.Generic.List[string]]::new()

    foreach ($key in 'Language', 'TimeZone', 'SubscriptionId', 'ResourceGroups', 'Regions', 'Apps', 'AzureDevOps', 'Microsoft365', 'Limits', 'AiSummary', 'Checks') {
        if (-not $settings.ContainsKey($key)) { $errors.Add("$key is missing.") }
    }
    if ($errors.Count -eq 0) {
        if ($settings.Language -notin 'en', 'fr') { $errors.Add('Language must be en or fr.') }
        $zone = $null
        if (-not [System.TimeZoneInfo]::TryFindSystemTimeZoneById($settings.TimeZone, [ref]$zone)) { $errors.Add('TimeZone is unknown.') }

        $id = [guid]::Empty
        if (-not [guid]::TryParse($settings.SubscriptionId, [ref]$id)) { $errors.Add('SubscriptionId is not valid.') }
        elseif ($id -eq [guid]::Empty -and -not $AllowExample) { $errors.Add('SubscriptionId still has the example value.') }

        foreach ($key in 'ExpirationDays', 'ExpirationCriticalDays', 'OldExpiredDays', 'AppMaxSeconds', 'SecondTryWaitSeconds') {
            $limit = $settings.Limits[$key]
            if ($limit -isnot [int] -and $limit -isnot [double] -or $limit -lt 0) { $errors.Add("Limits.$key must be a positive number.") }
        }
        foreach ($key in 'OrganizationUrl', 'Project') {
            if (-not $settings.AzureDevOps[$key]) { $errors.Add("AzureDevOps.$key is missing.") }
        }

        foreach ($app in $settings.Apps) {
            $address = $app['Address'] -as [uri]
            if (-not $app['Name'] -or -not $address -or -not $address.IsAbsoluteUri -or $address.Scheme -notin 'https', 'http') {
                $errors.Add('Each app needs a Name and a full Address.')
            }
            elseif ($address.UserInfo -or $address.Query) {
                $errors.Add("The address of $($app.Name) must not hold a user, a password or a query: these can hide a secret.")
            }
        }

        foreach ($group in @($settings.Apps; $settings.Checks) | Group-Object { $_['Name'] } | Where-Object Count -GT 1) {
            $errors.Add("The name $($group.Name) is used twice.")
        }

        $files = @(Get-ChildItem -LiteralPath $ChecksFolder -Filter '*.ps1' | ForEach-Object BaseName)
        $listed = @($settings.Checks | ForEach-Object { $_['Name'] })
        foreach ($name in $files | Where-Object { $_ -notin $listed }) { $errors.Add("The check $name is not in the settings. Add it, on or off.") }
        foreach ($name in $listed | Where-Object { $_ -notin $files }) { $errors.Add("The check $name has no file.") }
        foreach ($check in $settings.Checks) {
            if ($check['Enabled'] -isnot [bool]) { $errors.Add("Enabled must be `$true or `$false for $($check['Name']).") }
        }
        if (-not @($settings.Checks | Where-Object { $_['Enabled'] -eq $true })) { $errors.Add('All checks are off: the report would prove nothing.') }
    }

    if ($errors.Count) { throw "The settings are not valid:`n- $($errors -join "`n- ")" }
    $settings
}
