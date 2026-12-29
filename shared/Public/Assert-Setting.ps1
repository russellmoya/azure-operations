function Assert-Setting {
    <#
    .SYNOPSIS
        Stops the check if a setting that it needs is still empty. The other checks continue.
    .PARAMETER Name
        Names in the settings file. A dot goes one level down, such as AzureDevOps.Project.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] [object] $Context,
        [Parameter(Mandatory)] [string[]] $Name
    )

    $empty = foreach ($setting in $Name) {
        $value = $Context.Settings
        foreach ($part in $setting.Split('.')) { $value = $value[$part] }
        if (-not $value) { $setting }
    }
    if ($empty) { Stop-Check -Reason NothingConfigured -Detail ($empty -join ', ') }
}
