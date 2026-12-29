function Get-StopText {
    <#
    .SYNOPSIS
        Explains an error with our own texts. An unknown message is never shown: it could hold private data.
    .PARAMETER Short
        Only the reason, for the log.
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter(Mandatory)] [object] $Context,
        [Parameter(Mandatory)] [System.Management.Automation.ErrorRecord] $ErrorRecord,
        [switch] $Short
    )

    $reason = [string]$ErrorRecord.Exception.Data['Reason']
    $detail = [string]$ErrorRecord.Exception.Data['Detail']
    if (-not $reason) {
        $reason = 'Unknown'
        $detail = $ErrorRecord.Exception.GetType().Name
    }
    $text = Get-Text -Context $Context -Key "Reason.$reason"
    if ($Short) { return $text }
    if ($detail) { $text = "$text ($(ConvertTo-SafeText $detail))" }
    "$text. $(Get-Text -Context $Context -Key "Fix.$reason")"
}
