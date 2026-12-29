function Get-Decision {
    <#
    .SYNOPSIS
        Returns the current line of follow-up.psd1 for a recommendation. A confirmed line is history.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] [object] $Context,
        [Parameter(Mandatory)] [string] $Id
    )

    $Context.Resources['/decisions'] | Where-Object { $_ -and $_.Id -eq $Id -and $_.State -ne 'Confirmed' }
}
