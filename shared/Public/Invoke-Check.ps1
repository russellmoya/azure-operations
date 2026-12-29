function Invoke-Check {
    <#
    .SYNOPSIS
        Runs one check. If it fails, keeps what it already found and adds a critical item.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] [object] $Context,
        [Parameter(Mandatory)] [string] $Name,
        [Parameter(Mandatory)] [string] $Path,
        [bool] $Enabled = $true
    )

    $items = [System.Collections.Generic.List[object]]::new()
    if ($Enabled) {
        try {
            & $Path -Context $Context | ForEach-Object {
                if ($_.PSObject.TypeNames -notcontains 'ReportItem') {
                    Stop-Check -Reason UnexpectedAnswer -Detail 'the check returned something that is not a report item'
                }
                $items.Add($_)
            }
        }
        catch {
            $items.Add((New-FailedCheckItem -Context $Context -Check $Name -ErrorRecord $_))
        }
    }

    $status = if (-not $Enabled) { 'Off' } elseif ($items | Where-Object { $_.CannotRun }) { 'Failed' } else { 'Done' }
    Write-Host "Check ${Name}: $status"
    [pscustomobject]@{
        Name   = $Name
        Status = $status
        Items  = $items.ToArray()
    }
}
