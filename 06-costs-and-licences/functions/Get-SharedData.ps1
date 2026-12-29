function Get-SharedData {
    <#
    .SYNOPSIS
        Reads data that several checks need, once only. If it cannot be read, each of these checks stops.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] [object] $Context,
        [Parameter(Mandatory)] [ValidateSet('Resources', 'Costs', 'Licences')] [string] $Name
    )

    $data = $Context.Resources["/$Name"]
    if ($null -eq $data) {
        try {
            $data = switch ($Name) {
                'Resources' { Read-AzureResource -Context $Context }
                'Costs' { Read-CostData -Context $Context }
                'Licences' { Read-Licence -Context $Context }
            }
        }
        catch { $data = $_.Exception }
        $Context.Resources["/$Name"] = $data
    }
    if ($data -is [System.Exception]) { throw $data }
    $data
}
