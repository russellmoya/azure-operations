function New-FailedCheckItem {
    <#
    .SYNOPSIS
        Builds the critical item of a check that cannot run, or of one part of it.
    .PARAMETER Target
        The part that failed, such as a vault name, when the rest of the check can continue.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] [object] $Context,
        [Parameter(Mandatory)] [string] $Check,
        [Parameter(Mandatory)] [System.Management.Automation.ErrorRecord] $ErrorRecord,
        [string] $Target,
        [string] $Link
    )

    # Only reasons written by us are shown. An unknown message could hold private data.
    $reason = [string]$ErrorRecord.Exception.Data['Reason']
    $detail = [string]$ErrorRecord.Exception.Data['Detail']
    if (-not $reason) {
        $reason = 'Unknown'
        $detail = $ErrorRecord.Exception.GetType().Name
    }
    Write-Host "Check $Check cannot run: $reason ($detail)"

    $name = Get-Text -Context $Context -Key "Check.$Check"
    if ($Target) { $name = "$name, $Target" }
    $because = Get-Text -Context $Context -Key "Reason.$reason"
    if ($detail) { $because = "$because ($detail)" }
    $values = $name, $because, (Get-Text -Context $Context -Key "Fix.$reason")

    if (-not $Link) {
        # Nothing precise to open: show where the missing setting is, or the public status page of the service.
        $Link = switch -Regex ("$reason $detail") {
            '^NothingConfigured AzureDevOps' { 'https://dev.azure.com/'; break }
            '^NothingConfigured' { 'https://portal.azure.com/#browse/resourcegroups'; break }
            'graph' { 'https://status.cloud.microsoft/'; break }
            'dev\.azure|visualstudio|AzureDevOps' { 'https://status.dev.azure.com/'; break }
            default { 'https://azure.status.microsoft/' }
        }
    }

    $id = if ($Target) { "cannot-run:${Check}:$Target" } else { "cannot-run:$Check" }
    $item = New-ReportItem -Context $Context -Check $Check -Level Critical -Id $id -Text 'CannotRun' -Values $values -Link $Link
    $item.CannotRun = $true
    $item
}
