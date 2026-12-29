function Get-ManagedGroup {
    <#
    .SYNOPSIS
        Reads the groups of the settings with their members. A group that could make an administrator stops the run.
    #>
    [CmdletBinding()]
    [OutputType([hashtable])]
    param([Parameter(Mandatory)] [object] $Context)

    $base = 'https://graph.microsoft.com/v1.0/groups'
    $prefix = (Get-SafetyRule).Prefix
    $all = @(Invoke-ReadOnlyRequest -Context $Context -Service Graph -Uri "$base`?`$filter=startswith(displayName,'$prefix')" -All)
    $names = @(foreach ($department in $Context.Settings.Departments.Values) { $department.Group; $department.Licence; $department.Access }) | Sort-Object -Unique

    $groups = @{}
    foreach ($name in $names) {
        $found = @($all | Where-Object { $_.displayName -eq $name })
        if ($found.Count -ne 1) { Stop-Lifecycle -Reason GroupNotFound -Detail $name }
        $id = Get-Field $found[0] 'id' -Required
        $holdsRole = (Get-Field $found[0] 'isAssignableToRole') -or $id -in (Get-RoleHolder -Context $Context) -or
            @(Get-AzureRole -Context $Context -Filter "principalId eq '$id'" | Where-Object IsPrivileged).Count
        if ($holdsRole -or (Get-GroupKind $found[0]) -ne 'Direct') { Stop-Lifecycle -Reason GroupNotAllowed -Detail $name }
        $groups[$name] = [pscustomobject]@{
            Id      = $id
            Members = @(Invoke-ReadOnlyRequest -Context $Context -Service Graph -Uri "$base/$id/members?`$select=id" -All | ForEach-Object { $_.id })
        }
    }
    $groups
}
