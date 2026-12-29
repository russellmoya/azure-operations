function Get-AzureList {
    <#
    .SYNOPSIS
        Lists the resources of one type with their details.
    .DESCRIPTION
        Azure can forget a resource here, or answer with an empty list. So this list is compared with the list of
        all resources, read a moment before, and each missing one is read alone. "Not found" then means that it
        was just deleted: the check says so in a note. Any other error stops the check.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] [object] $Context,
        [Parameter(Mandatory)] [string] $Type,
        [Parameter(Mandatory)] [string] $Version
    )

    $known = Get-SharedData -Context $Context -Name Resources
    $base = 'https://management.azure.com'
    $seen = @{}
    foreach ($resource in Invoke-ReadOnlyRequest -Context $Context -Service Azure -Uri "$base/subscriptions/$($Context.Settings.SubscriptionId)/providers/${Type}?api-version=$Version" -All) {
        $seen[(Get-Field $resource 'id' -Required)] = $true
        $resource
    }

    $gone = @()
    foreach ($missing in $known.Resources.Values | Where-Object { $_.Type -eq $Type -and -not $seen[$_.Id] } | Sort-Object Id) {
        try { Invoke-ReadOnlyRequest -Context $Context -Service Azure -Uri "$base$($missing.Id)?api-version=$($Version.Split('&')[0])" }
        catch {
            if ($_.Exception.Data['Reason'] -ne 'NotFound') { throw }
            $gone += $missing.Name
        }
    }
    $Context.Resources["/gone/$Type"] = $gone
}
