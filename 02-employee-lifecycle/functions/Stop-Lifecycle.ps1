function Stop-Lifecycle {
    <#
    .SYNOPSIS
        Stops with a known reason: "Reason.<Reason>" and "Fix.<Reason>" in the texts.
    .PARAMETER Detail
        Shown in the report. Never a name or a value from the employee file.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] [string] $Reason,
        [string] $Detail
    )

    $exception = [System.InvalidOperationException]::new($Reason)
    $exception.Data['Reason'] = $Reason
    $exception.Data['Detail'] = $Detail
    throw $exception
}
