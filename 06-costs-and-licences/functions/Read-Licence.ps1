function Read-Licence {
    <#
    .SYNOPSIS
        Reads the licence products, and counts the licences on blocked accounts and the duplicates.
    .NOTES
        An account identifier is used in memory only. It is never part of an item, a log or a file.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory)] [object] $Context)

    $graph = 'https://graph.microsoft.com/v1.0'
    $settings = $Context.Settings.Microsoft365
    $skus = @(Invoke-ReadOnlyRequest -Context $Context -Service Graph -Uri "$graph/subscribedSkus" -All)
    if (-not $skus) { Stop-Check -Reason NothingVisible -Detail 'licences' }
    $subscriptions = @(Invoke-ReadOnlyRequest -Context $Context -Service Graph -Uri "$graph/directory/subscriptions" -All)

    $products = @{}
    foreach ($sku in $skus | Where-Object { (Get-Field $_ 'appliesTo' -Required) -eq 'User' }) {
        $id = Get-Field $sku 'skuId' -Required
        $part = Get-Field $sku 'skuPartNumber' -Required
        $setting = $settings.Licences | Where-Object { $_.Sku -eq $part }
        $active = @($subscriptions | Where-Object { (Get-Field $_ 'skuId') -eq $id -and (Get-Field $_ 'status' -Required) -eq 'Enabled' })
        $paid = @($active | Where-Object { -not (Get-Field $_ 'isTrial') })
        # A trial costs nothing, so it is never counted as bought.
        $bought = 0
        foreach ($subscription in $paid) { $bought += [int](Get-Field $subscription 'totalLicenses' -Required) }
        if (-not $active) { $bought = [int](Get-Field $sku 'prepaidUnits.enabled' -Required) }

        $products[$id] = [pscustomobject]@{
            Sku       = $part
            Name      = if ($setting) { $setting.Name } else { $part }
            Price     = if ($setting) { $setting.Price }
            PriceDate = if ($setting) { $setting.Date } else { '' }
            Spare     = if ($setting) { [int]$setting['Spare'] } else { 0 }
            Bought    = $bought
            Assigned  = [int](Get-Field $sku 'consumedUnits' -Required)
            Renewal   = $paid | ForEach-Object { ConvertTo-UtcDate (Get-Field $_ 'nextLifecycleDateTime') } | Sort-Object | Select-Object -First 1
            IsTrial   = $active -and -not $paid
            IsFree    = $setting -and $setting.Price -eq 0
            Blocked   = 0
            Duplicate = 0
            Inactive  = 0
        }
    }

    # Shared accounts and people on leave. If the group cannot be read, the checks stop: a wrong advice is worse than none.
    $exceptions = @{}
    if ($settings.ExceptionGroupId) {
        $uri = "$graph/groups/$($settings.ExceptionGroupId)/transitiveMembers?`$select=id&`$top=999"
        foreach ($member in Invoke-ReadOnlyRequest -Context $Context -Service Graph -Uri $uri -All) { $exceptions[(Get-Field $member 'id' -Required)] = $true }
    }

    $users = @(Invoke-ReadOnlyRequest -Context $Context -Service Graph -Uri "$graph/users?`$select=id,accountEnabled,createdDateTime,assignedLicenses&`$top=999" -All)
    if (-not $users) { Stop-Check -Reason NothingVisible -Detail 'accounts' }
    $pairs = $Context.Resources['/included'].Included
    $accounts = [System.Collections.Generic.List[object]]::new()
    $leftOut = 0
    $unsure = 0
    foreach ($user in $users) {
        $held = @(Get-Field $user 'assignedLicenses' | Where-Object { $_ -and $products[$_.skuId] -and -not $products[$_.skuId].IsFree -and -not $products[$_.skuId].IsTrial })
        if (-not $held) { continue }
        $id = Get-Field $user 'id' -Required
        if ($exceptions[$id]) { $leftOut++; continue }
        if (-not (Get-Field $user 'accountEnabled' -Required)) {
            foreach ($licence in $held) { $products[$licence.skuId].Blocked++ }
            continue
        }

        # Each licence of an account gets one reason only: blocked, or else duplicate, or else maybe inactive.
        $kept = foreach ($licence in $held) {
            $product = $products[$licence.skuId]
            $larger = @($held | Where-Object { Test-IncludedLicence -Pairs $pairs -Small $product.Sku -Large $products[$_.skuId].Sku })
            if ($larger | Where-Object { -not (Get-Field $_ 'disabledPlans') }) { $product.Duplicate++; continue }
            # With a service turned off in the larger licence, the smaller one may be needed.
            if ($larger) { $unsure++ }
            $product
        }
        $accounts.Add([pscustomobject]@{ Id = $id; Created = ConvertTo-UtcDate (Get-Field $user 'createdDateTime'); Products = @($kept) })
    }

    [pscustomobject]@{
        Products = @($products.Values | Sort-Object Sku)
        Accounts = $accounts.ToArray()
        LeftOut  = $leftOut
        Unsure   = $unsure
    }
}
