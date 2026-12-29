<#
.SYNOPSIS
    1. Azure costs: budgets, forecast, unusual increases, and groups that the report cannot see.
#>
[CmdletBinding()]
param([Parameter(Mandatory)] [object] $Context)

$check = 'AzureCosts'
Assert-Setting -Context $Context -Name SubscriptionId

$cost = Get-SharedData -Context $Context -Name Costs
$period = $cost.Period
$link = 'https://portal.azure.com/#view/Microsoft_Azure_CostManagement/Menu/~/costanalysis'

foreach ($row in @(Get-CostTable -Context $Context -By All) + @(Get-CostTable -Context $Context -By Project)) {
    if (-not $row.Budget) { continue }
    $name = if ($row.Name) { $row.Name } else { Get-Text -Context $Context -Key 'Budget.All' }
    $months = @(@{ Month = $period.Month; Cost = $row.Month; Forecast = $row.Forecast })
    # At the start of a month, the end of the last one can still bring a bad surprise.
    if ($period.Days -lt 7) { $months += @{ Month = $period.LastMonth; Cost = $row.LastMonth; Forecast = $row.LastForecast } }

    foreach ($one in $months) {
        $month = Format-Day $one.Month 'yyyy-MM'
        $budget = Format-Money -Context $Context -Amount $row.Budget -Currency $cost.Currency
        $item = @{ Id = "budget:${month}:$($row.Name)"; Link = $link }
        if ($one.Cost -gt $row.Budget) {
            New-ReportItem -Context $Context -Check $check -Level Critical -Text 'Budget.Exceeded' -Values $name, $month, (Format-Money -Context $Context -Amount $one.Cost -Currency $cost.Currency), $budget @item
        }
        elseif ($one.Forecast -gt $row.Budget) {
            New-ReportItem -Context $Context -Check $check -Level Attention -Text 'Budget.Risk' -Values $name, $month, (Format-Money -Context $Context -Amount $one.Forecast -Currency $cost.Currency), $budget @item
        }
    }
}

foreach ($increase in Get-CostIncrease -Context $Context) {
    $values = @(
        if ($increase.Project) { $increase.Project } else { Get-Text -Context $Context -Key 'Costs.NoProject' }
        if ($increase.Service) { $increase.Service } else { Get-Text -Context $Context -Key 'Costs.NoService' }
        Format-Money -Context $Context -Amount $increase.Now -Currency $cost.Currency
        Format-Money -Context $Context -Amount $increase.Usual -Currency $cost.Currency
        if ($increase.Resource) { $increase.Resource } else { Get-Text -Context $Context -Key 'Costs.NoService' }
        Format-Money -Context $Context -Amount (($increase.Now - $increase.Usual) / 7 * 30) -Currency $cost.Currency
    )
    $item = New-ReportItem -Context $Context -Check $check -Level Attention -Id $increase.Id -Text 'Increase' -Values $values -Link $link
    Add-ItemField -Item $item -Fields @{ Kind = 'Problem'; Usual = $increase.Usual; Now = $increase.Now }
}

# A group that is billed on the last complete day, but that this report cannot see.
$visible = (Get-SharedData -Context $Context -Name Resources).Groups
foreach ($group in $cost.Rows | Where-Object { $_.Date -eq $period.Through -and $_.Group -and -not $visible[$_.Group] } | Group-Object Group) {
    New-ReportItem -Context $Context -Check $check -Level Attention -Id "hidden:$($group.Name)" -Text 'Hidden' -Values $group.Name -Link 'https://portal.azure.com/#browse/resourcegroups'
}

if ($cost.Missing) { New-ReportNote -Context $Context -Check $check -Text 'Missing' -Values $cost.Missing.Count }
