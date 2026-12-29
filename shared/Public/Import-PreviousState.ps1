function Import-PreviousState {
    <#
    .SYNOPSIS
        Reads the state of the previous report. Returns nothing if there is none, or if it is damaged.
    #>
    [CmdletBinding()]
    param([AllowEmptyString()] [string] $Path)

    if (-not $Path -or -not (Test-Path -LiteralPath $Path -PathType Leaf)) { return }
    try {
        $state = Get-Content -LiteralPath $Path -Raw | ConvertFrom-Json
        if ((Get-Field $state 'version') -ne 1) { throw 'Unknown version' }
        $null = Get-Field $state 'date' -Required
        $state.items = @($state.items)
        $state
    }
    catch {
        Write-Host 'The previous report cannot be read. This report starts a new comparison.'
    }
}
