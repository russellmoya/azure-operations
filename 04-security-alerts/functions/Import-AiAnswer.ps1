function Import-AiAnswer {
    <#
    .SYNOPSIS
        Reads a saved AI answer. It can only add a text to an incident: every other field is ignored.
    .DESCRIPTION
        Texts holds the accepted texts by position in the report. A text is refused if its incident has
        changed, if it is too long, or if it holds a link or an address.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] [object] $Context,
        [Parameter(Mandatory)] [object] $Request,
        [AllowEmptyString()] [string] $Path
    )

    $texts = @{}
    if (-not $Path) {
        return [pscustomobject]@{ Texts = $texts; Message = Get-Text -Context $Context -Key 'Ai.Waiting' }
    }

    $entries = $null
    try { $entries = @(Get-Field (Get-Content -LiteralPath $Path -Raw | ConvertFrom-Json) 'summaries' -Required) }
    catch {
        # The message is dropped: it could repeat the content of the file.
        return [pscustomobject]@{ Texts = $texts; Message = Get-Text -Context $Context -Key 'Ai.Unreadable' }
    }

    $positions = @{}
    for ($i = 0; $i -lt $Request.incidents.Count; $i++) { $positions[$Request.incidents[$i].fingerprint] = $i + 1 }
    $refused = 0
    foreach ($entry in $entries) {
        $text = Get-Field $entry 'text'
        $position = $positions[[string](Get-Field $entry 'fingerprint')]
        $isSafe = $text -is [string] -and $text.Length -in 1..300 -and $text -notmatch '://|www\.|\]\(|@|\w\.\w{2,}|\d+\.\d+\.\d+|[\p{C}]'
        if ($position -and $isSafe -and -not $texts.ContainsKey($position)) { $texts[$position] = Protect-Text $text }
        else { $refused++ }
    }
    [pscustomobject]@{ Texts = $texts; Message = Get-Text -Context $Context -Key 'Ai.Shown' -Values $texts.Count, $refused }
}
