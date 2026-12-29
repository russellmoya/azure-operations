<#
.SYNOPSIS
    4. Resources without a project tag, on themselves or on their group. One item per group.
#>
[CmdletBinding()]
param([Parameter(Mandatory)] [object] $Context)

$check = 'MissingTags'
Assert-Setting -Context $Context -Name SubscriptionId

$azure = Get-SharedData -Context $Context -Name Resources
foreach ($group in $azure.Resources.Values | Where-Object { -not $_.Project -and $_.Group } | Group-Object Group | Sort-Object Name) {
    $owner = $azure.Groups[$group.Name]
    if (-not $owner -or $owner.Project) { continue }
    $names = @($group.Group.Name | Sort-Object)
    $list = ($names | Select-Object -First 5) -join ', '
    if ($names.Count -gt 5) { $list += '...' }
    # A tag saves nothing by itself: it shows who can answer for the cost.
    New-Recommendation -Context $Context -Check $check -Id "tags:$($owner.Name)" -Text 'Tags' -Values $names.Count, $owner.Name, $Context.Settings.ProjectTag, $list -Risk Low -Effort Low -Saving 0 -Quantity $names.Count -Link (Get-PortalLink $owner.Id)
}
