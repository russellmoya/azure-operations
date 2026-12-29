function Wait-Licence {
    <#
    .SYNOPSIS
        Waits until the licence of the new group is active. Otherwise the old one is kept: a group licence
        comes later, and can fail in silence if no licence is free.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] [object] $Context,
        [Parameter(Mandatory)] [object] $Person
    )

    $name = $Context.Settings.Departments[$Person.Employee.Department].Licence
    $id = @($Person.Steps | Where-Object { $_.Name -eq 'AddGroup' -and $_.Values -contains $name } | ForEach-Object Target)
    # No new licence group: the person is already in it.
    if (-not $id) { return }
    foreach ($try in 1..10) {
        $account = @(Get-LabAccount -Context $Context -Filter "employeeId eq '$($Person.Number)'")[0]
        if ($account.Licences | Where-Object { $_.Group -in $id -and $_.State -eq 'Active' }) { return }
        if (-not $Context.IsDemo -and $try -lt 10) { Start-Sleep -Seconds 15 }
    }
    Stop-Lifecycle -Reason LicenceNotReady -Detail $name
}
