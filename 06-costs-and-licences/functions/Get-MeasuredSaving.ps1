function Get-MeasuredSaving {
    <#
    .SYNOPSIS
        Measures the real saving of an action marked as done. Amount is empty when it cannot be proven.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] [object] $Context,
        [Parameter(Mandatory)] [object] $Decision
    )

    $kind, $name = $Decision.Id.Split(':', 2)
    $answer = [pscustomobject]@{ Amount = $null; Text = Get-Text -Context $Context -Key 'Measure.Unknown' }
    if ($null -eq $Decision.Before) { return $answer }

    if ($kind -like 'licence-*') {
        # A failure is already a critical item of the check that reads the same data.
        try { $licences = Get-SharedData -Context $Context -Name Licences } catch { return $answer }
        $product = $licences.Products | Where-Object Sku -EQ $name
        $setting = $Context.Settings.Microsoft365.Licences | Where-Object { $_.Sku -eq $name }
        if (-not $setting) { return $answer }

        # Several actions, or arrivals and departures, can move the same number.
        $expected = 0
        $before = 0
        foreach ($line in $Context.Resources['/decisions'] | Where-Object { $_.State -eq 'Done' -and $_.Id -like "licence-*:$name" }) {
            $expected += $line.Fewer
            $before = [Math]::Max($before, $line.Before)
        }
        $counted = $before - $(if ($product) { $product.Bought } else { 0 })
        if ($counted -ne $expected) {
            $answer.Text = Get-Text -Context $Context -Key 'Measure.Separate' -Values $expected, $counted
            return $answer
        }
        $answer.Amount = $Decision.Fewer * $setting.Price
        $currency = $Context.Settings.Microsoft365.Currency
    }
    else {
        $types = @{ 'plan-empty' = 'Microsoft.Web/serverfarms'; 'plan-size' = 'Microsoft.Web/serverfarms'; 'disk' = 'Microsoft.Compute/disks'; 'address' = 'Microsoft.Network/publicIPAddresses' }
        if (-not $types[$kind]) { return $answer }
        try { $cost = Get-SharedData -Context $Context -Name Costs } catch { return $answer }
        if ($Decision.Date -ge $cost.Period.Through.AddDays(-6)) {
            $answer.Text = Get-Text -Context $Context -Key 'Measure.TooEarly'
            return $answer
        }
        $group, $resource = $name.Split('/', 2)
        $id = "/subscriptions/$($Context.Settings.SubscriptionId)/resourceGroups/$group/providers/$($types[$kind])/$resource"
        $now = Get-ResourceCost -Context $Context -ResourceId $id
        # No cost line after the change is what we expect of a deleted resource.
        $answer.Amount = $Decision.Before - $(if ($now.Month) { $now.Month } else { 0 })
        $currency = $cost.Currency
    }
    $answer.Text = Format-Money -Context $Context -Amount $answer.Amount -Currency $currency
    $answer
}
