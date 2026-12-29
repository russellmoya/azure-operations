<#
.SYNOPSIS
    2. App Service plans without an app, and plans that are larger than their load.
#>
[CmdletBinding()]
param([Parameter(Mandatory)] [object] $Context)

$check = 'AppServicePlans'
Assert-Setting -Context $Context -Name SubscriptionId

$limits = $Context.Settings.Limits
$notMeasured = 0
$withPeak = 0

foreach ($plan in Get-AzureList -Context $Context -Type 'Microsoft.Web/serverfarms' -Version '2026-09-01&detailed=true') {
    # These have no fixed cost.
    if ((Get-Field $plan 'sku.tier' -Required) -in 'Free', 'Shared', 'Dynamic', 'FlexConsumption') { continue }
    $size = Get-Field $plan 'sku.name' -Required
    $apps = Get-Field $plan 'properties.numberOfSites' -Required
    $group = if ($plan.id -match '(?i)/resourceGroups/([^/]+)') { $Matches[1] }
    $item = @{ Context = $Context; Check = $check; Link = Get-PortalLink $plan.id; Target = $plan.id }

    if ($apps -eq 0) {
        # A number can be wrong. The list of apps is the proof.
        if (Invoke-ReadOnlyRequest -Context $Context -Service Azure -Uri "https://management.azure.com$($plan.id)/sites?api-version=2026-09-01" -All) { continue }
        $cost = Get-ResourceCost -Context $Context -ResourceId $plan.id
        $day = if ($cost.Day) { Format-Money -Context $Context -Amount $cost.Day -Currency $cost.Currency } else { Get-Text -Context $Context -Key 'Value.Unknown' }
        New-Recommendation -Id "plan-empty:$group/$($plan.name)" -Text 'PlanEmpty' -Values $plan.name, $size, $day -Risk Low -Effort Low -Saving $cost.Month -Currency $cost.Currency -Reason $cost.Reason -Before $cost.Month @item
        continue
    }

    $instances = [int](Get-Field $plan 'sku.capacity')
    $smaller = Get-SmallerPlanSize $size
    # Nothing to reduce, or a size that this check does not know.
    if ($instances -lt 2 -and -not $smaller) { continue }

    $load = Get-PlanLoad -Context $Context -PlanId $plan.id
    if (-not $load.IsMeasured) { $notMeasured++; continue }
    if ([Math]::Max($load.Cpu, $load.Memory) -ge $limits.PlanPeakPercent) { continue }
    if ([Math]::Max($load.CpuMinute, $load.MemoryMinute) -ge 80) { $withPeak++; continue }

    $cost = Get-ResourceCost -Context $Context -ResourceId $plan.id
    $saving = $null
    $reason = $cost.Reason
    $reasonValues = @()
    if ($instances -ge 2) {
        $change = Get-Text -Context $Context -Key 'PlanSize.Instances' -Values ($instances - 1)
        if ($cost.Month) { $saving = $cost.Month / $instances }
    }
    else {
        $change = $smaller
        $system = if (Get-Field $plan 'properties.reserved') { 'Linux' } else { 'Windows' }
        $region = ([string]$plan.location).Replace(' ', '')
        $price = $Context.Settings.Azure.PlanPrices | Where-Object { $_.Size -ceq $smaller -and $_.System -eq $system -and $_.Region.Replace(' ', '') -eq $region }
        if ($cost.Month -and $price -and $price.Price -lt $cost.Month) { $saving = $cost.Month - $price.Price }
        elseif ($cost.Month) { $reason = 'Unknown.NoPrice'; $reasonValues = "$smaller ($system, $region)" }
    }
    $values = @($plan.name, $size, $instances, $change) + @($load.Cpu, $load.Memory, $load.CpuMinute, $load.MemoryMinute | ForEach-Object { [Math]::Round($_) })
    New-Recommendation -Id "plan-size:$group/$($plan.name)" -Text 'PlanSize' -Values $values -Risk Medium -Effort Medium -Saving $saving -Currency $cost.Currency -Reason $reason -ReasonValues $reasonValues -Before $cost.Month @item
}

$gone = $Context.Resources['/gone/Microsoft.Web/serverfarms']
if ($gone) { New-ReportNote -Context $Context -Check $check -Text 'Gone' -Values ($gone -join ', ') }
if ($notMeasured) { New-ReportNote -Context $Context -Check $check -Text 'PlanNotMeasured' -Values $notMeasured }
if ($withPeak) { New-ReportNote -Context $Context -Check $check -Text 'PlanPeak' -Values $withPeak }
