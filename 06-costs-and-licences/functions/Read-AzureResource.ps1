function Read-AzureResource {
    <#
    .SYNOPSIS
        Lists the resource groups and the resources of the subscription, with their project tag.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory)] [object] $Context)

    $base = "https://management.azure.com/subscriptions/$($Context.Settings.SubscriptionId)"
    $tag = $Context.Settings.ProjectTag

    $groups = @{}
    foreach ($group in Invoke-ReadOnlyRequest -Context $Context -Service Azure -Uri "$base/resourcegroups?api-version=2021-04-01" -All) {
        $name = Get-Field $group 'name' -Required
        $groups[$name] = [pscustomobject]@{ Name = $name; Id = Get-Field $group 'id' -Required; Project = Get-ProjectTag $group $tag }
    }
    # Without access, Azure can answer with an empty list. A subscription in use has at least one group.
    if (-not $groups.Count) { Stop-Check -Reason NothingVisible -Detail 'resource groups' }

    $resources = @{}
    foreach ($resource in Invoke-ReadOnlyRequest -Context $Context -Service Azure -Uri "$base/resources?api-version=2021-04-01" -All) {
        $id = Get-Field $resource 'id' -Required
        $resources[$id.ToLowerInvariant()] = [pscustomobject]@{
            Id      = $id
            Name    = Get-Field $resource 'name' -Required
            Type    = Get-Field $resource 'type' -Required
            Group   = if ($id -match '/resourceGroups/([^/]+)') { $Matches[1] } else { '' }
            Project = Get-ProjectTag $resource $tag
        }
    }
    [pscustomobject]@{ Groups = $groups; Resources = $resources }
}
