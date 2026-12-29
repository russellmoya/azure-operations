function Get-ReportState {
    <#
    .SYNOPSIS
        Returns what the next report needs: the items, and the usual level of each cost that increased.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] [object] $Context,
        [Parameter(Mandatory)] [object[]] $Results,
        [Parameter(Mandatory)] [object] $Comparison
    )

    $levels = [ordered]@{}
    if ($Results | Where-Object { $_.Name -eq 'AzureCosts' -and $_.Status -eq 'Done' }) {
        foreach ($item in $Results.Items | Where-Object { Get-Field $_ 'Usual' }) { $levels[$item.Id] = $item.Usual }
    }
    else {
        # The costs were not read this time: keep what we know.
        $before = Get-Field $Context.PreviousState 'usualLevels'
        if ($before) { foreach ($property in $before.PSObject.Properties) { $levels[$property.Name] = $property.Value } }
    }
    $state = $Comparison.State
    $state.usualLevels = $levels
    $state
}
