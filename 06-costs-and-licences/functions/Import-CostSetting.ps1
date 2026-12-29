function Import-CostSetting {
    <#
    .SYNOPSIS
        Reads the settings of the costs report and refuses them, with a clear list, if something is wrong.
        An empty value is accepted: it only stops the checks that need it.
    #>
    [CmdletBinding()]
    [OutputType([hashtable])]
    param(
        [Parameter(Mandatory)] [string] $Path,
        [Parameter(Mandatory)] [string] $ChecksFolder
    )

    $settings = Import-PowerShellDataFile -LiteralPath $Path
    $errors = [System.Collections.Generic.List[string]]::new()
    $parts = @{
        ''           = 'Language', 'TimeZone', 'SubscriptionId', 'ProjectTag', 'Azure', 'Microsoft365', 'Limits', 'Checks'
        Azure        = 'Currency', 'Budget', 'ProjectBudgets', 'PlanPrices'
        Microsoft365 = 'Currency', 'ExceptionGroupId', 'Licences'
        Limits       = 'CostDelayDays', 'IncreasePercent', 'IncreaseAmount', 'PlanPeakPercent', 'DetachedDays', 'InactiveDays', 'LongInactiveDays', 'PriceMaxAgeDays'
    }
    foreach ($part in $parts.Keys | Sort-Object) {
        $table = if ($part) { $settings[$part] } else { $settings }
        foreach ($key in $parts[$part]) {
            if ($table -isnot [hashtable] -or -not $table.ContainsKey($key)) { $errors.Add("$part.$key is missing.".TrimStart('.')) }
        }
    }
    if ($errors.Count -eq 0) {
        $azure = $settings.Azure
        $licences = @($settings.Microsoft365.Licences)
        if ($settings.Language -notin 'en', 'fr') { $errors.Add('Language must be en or fr.') }
        $zone = $null
        if (-not [System.TimeZoneInfo]::TryFindSystemTimeZoneById($settings.TimeZone, [ref]$zone)) { $errors.Add('TimeZone is unknown.') }
        if (-not $settings.ProjectTag) { $errors.Add('ProjectTag is empty.') }
        $id = [guid]::Empty
        if ($settings.SubscriptionId -and -not [guid]::TryParse($settings.SubscriptionId, [ref]$id)) { $errors.Add('SubscriptionId is not valid.') }
        $group = $settings.Microsoft365.ExceptionGroupId
        if ($group -and -not [guid]::TryParse($group, [ref]$id)) { $errors.Add('ExceptionGroupId is not valid: give the object ID of the group.') }

        $numbers = @{ 'Azure.Budget' = $azure.Budget }
        foreach ($key in $settings.Limits.Keys) { $numbers["Limits.$key"] = $settings.Limits[$key] }
        foreach ($key in $azure.ProjectBudgets.Keys) { $numbers["The budget of $key"] = $azure.ProjectBudgets[$key] }
        foreach ($line in $azure.PlanPrices) { $numbers["The price of the plan $($line['Size'])"] = $line['Price'] }
        foreach ($line in $licences) { $numbers["The price of the licence $($line['Sku'])"] = $line['Price'] }
        foreach ($key in $numbers.Keys | Sort-Object) {
            if ($numbers[$key] -isnot [int] -and $numbers[$key] -isnot [double] -or $numbers[$key] -lt 0) { $errors.Add("$key must be a positive number.") }
        }

        # A price without its date cannot be trusted.
        foreach ($line in @($azure.PlanPrices) + $licences) {
            $date = [datetime]::MinValue
            $name = $line['Size'] ?? $line['Sku']
            if (-not [datetime]::TryParseExact([string]$line['Date'], 'yyyy-MM-dd', [cultureinfo]::InvariantCulture, 'None', [ref]$date)) { $errors.Add("The price of $name needs a Date, such as '2027-01-05'.") }
        }
        foreach ($line in $azure.PlanPrices) { if (-not $line['Size'] -or $line['System'] -notin 'Linux', 'Windows' -or -not $line['Region']) { $errors.Add('Each price of a plan needs a Size, a System (Linux or Windows) and a Region.') } }
        foreach ($line in $licences) { if (-not $line['Sku'] -or -not $line['Name'] -or [int]$line['Spare'] -lt 0) { $errors.Add('Each licence needs a Sku and a Name. Spare cannot be negative.') } }
        foreach ($double in $licences | Group-Object { $_['Sku'] } | Where-Object Count -GT 1) { $errors.Add("The licence $($double.Name) is there twice.") }

        foreach ($part in 'Azure', 'Microsoft365') {
            $currency = $settings[$part].Currency
            $isNeeded = if ($part -eq 'Azure') { $azure.Budget -or $azure.ProjectBudgets.Count -or @($azure.PlanPrices).Count } else { @($licences | Where-Object { $_['Price'] }).Count }
            if ($currency -and $currency -cnotmatch '^[A-Z]{3}$' -or $isNeeded -and -not $currency) { $errors.Add("$part.Currency must be a code such as CAD, because there is a budget or a price.") }
        }

        $files = @(Get-ChildItem -LiteralPath $ChecksFolder -Filter '*.ps1' | ForEach-Object BaseName)
        $listed = @($settings.Checks | ForEach-Object { $_['Name'] })
        foreach ($name in $files | Where-Object { $_ -notin $listed }) { $errors.Add("The check $name is not in the settings. Add it, on or off.") }
        foreach ($name in $listed | Where-Object { $_ -notin $files }) { $errors.Add("The check $name has no file.") }
        foreach ($double in $listed | Group-Object | Where-Object Count -GT 1) { $errors.Add("The check $($double.Name) is there twice.") }
        foreach ($check in $settings.Checks) { if ($check['Enabled'] -isnot [bool]) { $errors.Add("Enabled must be `$true or `$false for $($check['Name']).") } }
        if (-not @($settings.Checks | Where-Object { $_['Enabled'] -eq $true })) { $errors.Add('All checks are off: the report would prove nothing.') }
    }

    if ($errors.Count) { throw "The settings are not valid:`n- $($errors -join "`n- ")" }
    $settings
}
