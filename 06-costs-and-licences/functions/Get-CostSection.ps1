function Get-CostSection {
    <#
    .SYNOPSIS
        Writes the cost tables of the report: this month, its forecast, the budget and the period before.
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param([Parameter(Mandatory)] [object] $Context)

    $cost = Get-SharedData -Context $Context -Name Costs
    $period = $cost.Period
    $all = Get-CostTable -Context $Context -By All | Select-Object -First 1
    $noBudget = Get-Text -Context $Context -Key 'Costs.NoBudget'
    $month = Format-Day $period.Month 'yyyy-MM'
    $budget = if ($all.Budget) { Format-Money -Context $Context -Amount $all.Budget -Currency $cost.Currency } else { $noBudget }
    $forecast = Format-Money -Context $Context -Amount $all.Forecast -Currency $cost.Currency

    "## $(Get-Text -Context $Context -Key 'Costs.Title')"
    ''
    if ($period.Days) { Get-Text -Context $Context -Key 'Costs.Month' -Values $month, $period.Days, (Format-Money -Context $Context -Amount $all.Month -Currency $cost.Currency), $forecast, $budget }
    else { Get-Text -Context $Context -Key 'Costs.NoDay' -Values $month, $forecast, $budget }
    $key = if ($period.LastIsFinal) { 'Costs.LastMonth' } else { 'Costs.LastNotFinal' }
    Get-Text -Context $Context -Key $key -Values (Format-Day $period.LastMonth 'yyyy-MM'), (Format-Money -Context $Context -Amount $all.LastMonth -Currency $cost.Currency)

    foreach ($by in 'Project', 'Service') {
        ''
        Get-Text -Context $Context -Key "Costs.${by}Header"
        '|---|---:|---:|---:|---:|' + $(if ($by -eq 'Project') { '---:|' })
        foreach ($row in Get-CostTable -Context $Context -By $by) {
            $name = if ($row.Name) { Protect-Text $row.Name } else { Get-Text -Context $Context -Key "Costs.No$by" }
            $cells = @($name) + @($row.Month, $row.Forecast | ForEach-Object { Format-Money -Context $Context -Amount $_ })
            if ($by -eq 'Project') { $cells += if ($row.Budget) { Format-Money -Context $Context -Amount $row.Budget } else { $noBudget } }
            $cells += $row.Before, $row.Now | ForEach-Object { Format-Money -Context $Context -Amount $_ }
            "| $($cells -join ' | ') |"
        }
    }
    ''
    Get-Text -Context $Context -Key 'Costs.Compare' -Values (Format-Day $period.Start), (Format-Day $period.End), (Format-Day $period.EarlierStart), (Format-Day $period.EarlierEnd), $cost.Currency
    ''
}
