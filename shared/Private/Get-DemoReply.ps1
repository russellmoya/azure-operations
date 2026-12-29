function Get-DemoReply {
    <#
    .SYNOPSIS
        Returns a sample answer. An address without sample data is an error, never a real request.
    .DESCRIPTION
        The first entry whose "url" pattern matches wins. When an entry has several
        replies, each call gets the next one and the last one repeats.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] [object] $Context,
        [Parameter(Mandatory)] [uri] $Uri
    )

    foreach ($entry in $Context.DemoReplies) {
        if ($Uri.AbsoluteUri -notlike $entry.url) { continue }

        $calls = [int]$Context.DemoCalls[$entry.url]
        $Context.DemoCalls[$entry.url] = $calls + 1
        $replies = @($entry.replies)
        $reply = $replies[[Math]::Min($calls, $replies.Count - 1)]

        $body = Get-Field $reply 'body'
        $duration = Get-Field $reply 'durationMs'
        $headers = @{}
        $token = Get-Field $reply 'continuationToken'
        if ($token) { $headers['x-ms-continuationtoken'] = @($token) }

        return [pscustomobject]@{
            Status     = [int](Get-Field $reply 'status')
            Content    = if ($body -is [string]) { $body } elseif ($null -ne $body) { ConvertTo-Json $body -Depth 20 } else { '' }
            Headers    = $headers
            DurationMs = if ($duration) { [int]$duration } else { 100 }
            Problem    = Get-Field $reply 'problem'
        }
    }
    throw "No sample data for $($Uri.AbsolutePath)"
}
