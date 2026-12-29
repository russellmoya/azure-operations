<#
.SYNOPSIS
    5. Microsoft 365 licences that are not assigned, on blocked accounts, or already included in another one.
#>
[CmdletBinding()]
param([Parameter(Mandatory)] [object] $Context)

$check = 'Licences'
$settings = $Context.Settings.Microsoft365
$data = Get-SharedData -Context $Context -Name Licences
$oldest = Format-Day $Context.Now.AddDays(- $Context.Settings.Limits.PriceMaxAgeDays)
$links = @{
    Unassigned = 'https://admin.microsoft.com/#/subscriptions'
    Blocked    = 'https://admin.microsoft.com/#/users'
    Duplicate  = 'https://admin.microsoft.com/#/users'
}
$risks = @{ Unassigned = 'Low'; Blocked = 'High'; Duplicate = 'Medium' }
$efforts = @{ Unassigned = 'Low'; Blocked = 'Medium'; Duplicate = 'Medium' }

$paid = @($data.Products | Where-Object { -not $_.IsTrial -and -not $_.IsFree })
foreach ($product in $paid) {
    $renewal = if ($product.Renewal) { Format-Day $product.Renewal } else { Get-Text -Context $Context -Key 'Value.Unknown' }
    $price = if ($null -eq $product.Price) { Get-Text -Context $Context -Key 'Value.Unknown' } else { "$(Format-Money -Context $Context -Amount $product.Price -Currency $settings.Currency) ($($product.PriceDate))" }

    foreach ($reason in 'Unassigned', 'Blocked', 'Duplicate') {
        $count = if ($reason -eq 'Unassigned') { $product.Bought - $product.Assigned - $product.Spare } else { $product.$reason }
        if ($count -le 0) { continue }
        # The reserve and the other reasons come first: the same licence is never counted twice.
        $fewer = Get-LicenceCut -Context $Context -Product $product -Reason $reason
        $item = @{
            Id = "licence-${reason}:$($product.Sku)"; Text = "Licence$reason"; Quantity = $count; Fewer = $fewer; Before = $product.Bought
            Risk = $risks[$reason]; Effort = $efforts[$reason]; Link = $links[$reason]; Currency = $settings.Currency
            Values = $product.Name, $count, $fewer, $price, $renewal, $product.Bought, $product.Assigned, $product.Spare, $Context.Resources['/included'].Checked
            Saving = if ($null -ne $product.Price) { $fewer * $product.Price }
            Reason = 'Unknown.NoPrice'; ReasonValues = $product.Sku
        }
        New-Recommendation -Context $Context -Check $check @item
    }
}

New-ReportNote -Context $Context -Check $check -Text 'Pairs' -Values $Context.Resources['/included'].Checked
if ($data.LeftOut) { New-ReportNote -Context $Context -Check $check -Text 'Exceptions' -Values $data.LeftOut }
if ($data.Unsure) { New-ReportNote -Context $Context -Check $check -Text 'Unsure' -Values $data.Unsure }
$lists = @{
    NoPrice  = @($paid | Where-Object { $null -eq $_.Price })
    OldPrice = @($paid | Where-Object { $_.PriceDate -and $_.PriceDate -lt $oldest })
    Trial    = @($data.Products | Where-Object IsTrial)
}
foreach ($name in $lists.Keys | Sort-Object) {
    if ($lists[$name]) { New-ReportNote -Context $Context -Check $check -Text $name -Values ($lists[$name].Sku -join ', '), $Context.Settings.Limits.PriceMaxAgeDays }
}
