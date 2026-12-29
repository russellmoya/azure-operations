<#
.SYNOPSIS
    Place kept for a short summary written by an AI. Off by default, connected to nothing.
.DESCRIPTION
    Returns the text to show under the conclusion, or nothing.

    To connect a service one day:
    - Send only $Results.Items: What, Impact and Action. No identifiers and no links.
    - Keep the full report below the summary: an AI can make mistakes.
    - A failure here must never hide the report, or change a level.
    - A POST request will be needed. Put it in its own file and accept it in the
      read-only test on purpose, for that file only.
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)] [object] $Context,
    [Parameter(Mandatory)] [object[]] $Results
)

if (-not $Context.Settings.AiSummary) { return }

Write-Host "AI summary: on, but no service is connected ($($Results.Count) checks ready)."
Get-Text -Context $Context -Key 'Summary.NotConnected'
