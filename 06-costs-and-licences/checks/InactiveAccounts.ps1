<#
.SYNOPSIS
    6. Accounts with a licence and without a recent sign-in. Always a question, never a proof.
.NOTES
    Only the last successful sign-in counts. The other fields of Graph also count failed attempts, so an
    attack would look like activity. This data needs Entra ID P1 or P2.
#>
[CmdletBinding()]
param([Parameter(Mandatory)] [object] $Context)

$check = 'InactiveAccounts'
$limits = $Context.Settings.Limits
$settings = $Context.Settings.Microsoft365
$data = Get-SharedData -Context $Context -Name Licences

$last = @{}
$users = Invoke-ReadOnlyRequest -Context $Context -Service Graph -Uri 'https://graph.microsoft.com/v1.0/users?$select=id,signInActivity&$top=500' -All
foreach ($user in $users) {
    $date = ConvertTo-UtcDate (Get-Field $user 'signInActivity.lastSuccessfulSignInDateTime')
    if ($date) { $last[(Get-Field $user 'id' -Required)] = $date }
}
# Nobody at all signed in: this is a missing permission, not an empty office.
if (-not $last.Count) { Stop-Check -Reason NothingVisible -Detail 'signInActivity' }

$long = @{}
foreach ($account in $data.Accounts) {
    # An account that never signed in counts from the day when it was created.
    $since = $last[$account.Id] ?? $account.Created
    if (-not $since) { continue }
    $days = ($Context.Now - $since).TotalDays
    if ($days -lt $limits.InactiveDays) { continue }
    foreach ($product in $account.Products) {
        $product.Inactive++
        if ($days -ge $limits.LongInactiveDays) { $long[$product.Sku]++ }
    }
}

foreach ($product in $data.Products | Where-Object Inactive) {
    $fewer = Get-LicenceCut -Context $Context -Product $product -Reason Inactive
    $item = @{
        Values   = $product.Name, $product.Inactive, ($product.Inactive - $long[$product.Sku]), [int]$long[$product.Sku], $limits.InactiveDays, ($limits.LongInactiveDays - 1), $limits.LongInactiveDays, (Format-Day $Context.Now.AddDays(- $limits.InactiveDays))
        Quantity = $product.Inactive; Fewer = $fewer; Before = $product.Bought
        Saving   = if ($null -ne $product.Price) { $fewer * $product.Price }
        Currency = $settings.Currency; Reason = 'Unknown.NoPrice'; ReasonValues = $product.Sku
    }
    New-Recommendation -Context $Context -Check $check -Id "licence-inactive:$($product.Sku)" -Text 'LicenceInactive' -Risk Medium -Effort Medium -Question -Link 'https://entra.microsoft.com/#view/Microsoft_AAD_UsersAndTenants/UserManagementMenuBlade' @item
}
New-ReportNote -Context $Context -Check $check -Text 'SignIn'
