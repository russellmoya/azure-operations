function New-AliasTable {
    <#
    .SYNOPSIS
        Gives each user, device and address a neutral name, such as "User 1", in the order of the report.
    .DESCRIPTION
        ByKey gives the alias of an entity. Names holds the real names, only in memory, to hide them in the titles.
    #>
    [CmdletBinding()]
    [OutputType([hashtable])]
    param(
        [Parameter(Mandatory)] [object] $Context,
        [object[]] $Incidents,
        [Parameter(Mandatory)] [hashtable] $Entities
    )

    $byKey = @{}
    $count = @{ User = 0; Device = 0; Address = 0 }
    $names = @(
        foreach ($key in $Incidents | ForEach-Object { @($_.Users) + @($_.Devices) + @($_.Addresses) }) {
            if ($byKey.ContainsKey($key)) { continue }
            $entity = $Entities[$key]
            $count[$entity.Type]++
            $byKey[$key] = Get-Text -Context $Context -Key "Alias.$($entity.Type)" -Values $count[$entity.Type]
            foreach ($name in $entity.Names.Keys | Where-Object { $_.Length -ge 3 }) { [pscustomobject]@{ Name = $name; Alias = $byKey[$key] } }
        }
    )
    @{
        ByKey = $byKey
        # The longest first: "maya.sample@example.com" before "maya.sample"
        Names = @($names | Sort-Object { - $_.Name.Length }, Name)
    }
}
