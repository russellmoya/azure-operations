function Get-AzureList {
    <#
    .SYNOPSIS
        Lists the resources of one type with their details.
    .DESCRIPTION
        An empty list must agree with the list of all resources, read a moment before. Old costs are
        not used for that: they would punish the person who just deleted the last disk.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] [object] $Context,
        [Parameter(Mandatory)] [string] $Type,
        [Parameter(Mandatory)] [string] $Version
    )

    $known = Get-SharedData -Context $Context -Name Resources
    $uri = "https://management.azure.com/subscriptions/$($Context.Settings.SubscriptionId)/providers/${Type}?api-version=$Version"
    $list = @(Invoke-ReadOnlyRequest -Context $Context -Service Azure -Uri $uri -All)
    if (-not $list -and ($known.Resources.Values | Where-Object Type -EQ $Type)) {
        Stop-Check -Reason NothingVisible -Detail $Type
    }
    $list
}
