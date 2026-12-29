function Get-GroupResource {
    <#
    .SYNOPSIS
        Lists the resources of one resource group. Stops the check if the group cannot be read.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] [object] $Context,
        [Parameter(Mandatory)] [string] $Group,
        [string] $Type
    )

    # Three checks use this list. A group that cannot be read is not asked for again.
    if ($Context.Resources[$Group] -is [System.Exception]) { throw $Context.Resources[$Group] }

    if (-not $Context.Resources.ContainsKey($Group)) {
        $base = "https://management.azure.com/subscriptions/$($Context.Settings.SubscriptionId)/resourceGroups/$([uri]::EscapeDataString($Group))"
        try {
            # Without access, Azure can return an empty list. Reading the group itself proves access.
            $null = Invoke-ReadOnlyRequest -Context $Context -Service Azure -Uri "${base}?api-version=2021-04-01"
            $Context.Resources[$Group] = @(Invoke-ReadOnlyRequest -Context $Context -Service Azure -Uri "$base/resources?api-version=2021-04-01" -All)
        }
        catch {
            $Context.Resources[$Group] = $_.Exception
            throw
        }
    }
    $Context.Resources[$Group] | Where-Object { -not $Type -or $_.type -eq $Type }
}
