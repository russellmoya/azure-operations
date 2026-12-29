function Read-CostData {
    <#
    .SYNOPSIS
        Reads the daily costs of the current month and of the two months before, up to the last complete day.
    .NOTES
        "usageDetails" is the cost API that works with GET. Microsoft will retire it one day. When it
        stops, the check becomes critical. See PLAN.md, section 10.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory)] [object] $Context)

    $azure = Get-SharedData -Context $Context -Name Resources
    $period = Get-CostPeriod -Now $Context.Now -DelayDays $Context.Settings.Limits.CostDelayDays
    $base = "https://management.azure.com/subscriptions/$($Context.Settings.SubscriptionId)/providers/Microsoft.Consumption/usageDetails"
    $rows = [System.Collections.Generic.List[object]]::new()
    $lastTag = @{}
    $currencies = @{}
    $days = @{}

    for ($month = $period.First; $month -le $period.Through; $month = $month.AddMonths(1)) {
        $next = $month.AddMonths(1)
        $filter = [uri]::EscapeDataString("properties/usageStart ge '$(Format-Day $month)' and properties/usageEnd le '$(Format-Day $next)'")
        $uri = "${base}?api-version=2019-10-01&`$expand=properties/meterDetails&`$filter=$filter&`$top=1000"
        foreach ($line in Invoke-ReadOnlyRequest -Context $Context -Service Azure -Uri $uri -All) {
            if ((Get-Field $line 'kind' -Required) -notin 'legacy', 'modern') { Stop-Check -Reason UnexpectedAnswer -Detail 'kind' }
            $data = $line.properties
            $date = (ConvertTo-UtcDate (Get-Field $data 'date' -Required)).Date
            # If Azure ignored the dates of the request, last month would look free without any warning.
            if ($date -lt $month.AddDays(-1) -or $date -gt $next) { Stop-Check -Reason UnexpectedAnswer -Detail 'Azure ignored the dates' }
            # The filter is never trusted: a day outside this month could be counted twice.
            if ($date -lt $month -or $date -ge $next -or $date -gt $period.Through) { continue }

            $amount = (Get-Field $data 'cost') ?? (Get-Field $data 'costInBillingCurrency')
            $currency = (Get-Field $data 'billingCurrency') ?? (Get-Field $data 'billingCurrencyCode')
            if ($null -eq $amount -or -not $currency) { Stop-Check -Reason UnexpectedAnswer -Detail 'cost' }
            $currencies[$currency] = $true
            $days[$date] = $true

            $id = ([string]((Get-Field $data 'resourceId') ?? (Get-Field $data 'instanceName'))).ToLowerInvariant()
            $tag = Get-ProjectTag $line $Context.Settings.ProjectTag
            if ($tag -and (-not $lastTag[$id] -or $lastTag[$id].Date -le $date)) { $lastTag[$id] = @{ Date = $date; Project = $tag } }
            $type = (Get-Field $data 'chargeType') ?? 'Usage'
            $isMonthly = $type -eq 'Purchase' -and (Get-Field $data 'frequency') -in 'Recurring', 'Monthly'
            $rows.Add([pscustomobject]@{
                    Date      = $date
                    Id        = $id
                    Name      = $id.Split('/')[-1]
                    Group     = if ($id -match '/resourcegroups/([^/]+)') { $Matches[1] } else { '' }
                    Service   = [string]((Get-Field $data 'meterDetails.meterCategory') ?? (Get-Field $data 'meterCategory') ?? (Get-Field $data 'consumedService'))
                    Project   = ''
                    Cost      = [double]$amount
                    IsUsage   = $type -eq 'Usage'
                    IsMonthly = $isMonthly
                })
        }
    }

    if (-not $rows.Count) { Stop-Check -Reason NothingVisible -Detail 'costs' }
    if ($currencies.Count -gt 1) { Stop-Check -Reason UnexpectedAnswer -Detail 'more than one currency' }
    $currency = @($currencies.Keys)[0]
    $wanted = $Context.Settings.Azure.Currency
    if ($wanted -and $wanted -ne $currency) { Stop-Check -Reason NothingConfigured -Detail "Azure.Currency must be $currency" }

    # The project of a resource is its tag of today, for every day: a new tag must not look like a new cost.
    # A deleted resource keeps its last tag. Without its own tag, the resource takes the tag of its group.
    $byResource = @{}
    foreach ($row in $rows) {
        $known = $azure.Resources[$row.Id]
        $own = if ($known) { $known.Project } elseif ($lastTag[$row.Id]) { $lastTag[$row.Id].Project }
        $group = $azure.Groups[$row.Group]
        $row.Project = if ($own) { $own } elseif ($group) { $group.Project } else { '' }
        if (-not $byResource[$row.Id]) { $byResource[$row.Id] = [System.Collections.Generic.List[object]]::new() }
        $byResource[$row.Id].Add($row)
    }

    $firstDay = @($days.Keys | Sort-Object)[0]
    $missing = @(for ($day = $firstDay; $day -le $period.Through; $day = $day.AddDays(1)) { if (-not $days[$day]) { $day } })
    [pscustomobject]@{
        Period     = $period
        Currency   = $currency
        Rows       = $rows.ToArray()
        ByResource = $byResource
        FirstDay   = $firstDay
        Missing    = $missing
    }
}
