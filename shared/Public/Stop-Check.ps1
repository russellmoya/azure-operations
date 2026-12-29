function Stop-Check {
    <#
    .SYNOPSIS
        Stops the current check with a known reason. The report turns it into a critical item.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [ValidateSet('AccessDenied', 'NotFound', 'Timeout', 'NoAnswer', 'ServiceError', 'UnexpectedAnswer', 'SignIn', 'NothingConfigured', 'NothingVisible')]
        [string] $Reason,
        [string] $Detail
    )

    $exception = [System.InvalidOperationException]::new("$Reason $Detail".Trim())
    $exception.Data['Reason'] = $Reason
    $exception.Data['Detail'] = $Detail
    throw $exception
}
