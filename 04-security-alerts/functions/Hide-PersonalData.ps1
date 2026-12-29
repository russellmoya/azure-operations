function Hide-PersonalData {
    <#
    .SYNOPSIS
        Makes the title of an alert safe for the report and for an AI: no name, address or link stays in it.
    .DESCRIPTION
        1. Known names become "User 1". 2. Every other word that is not in the list of known words is
        hidden: a name that we do not know is hidden too. 3. Markdown and HTML are neutralised.
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter(Mandatory)] [object] $Context,
        [AllowEmptyString()] [string] $Text,
        [Parameter(Mandatory)] [hashtable] $Aliases
    )

    $words = $Context.Settings.Rules.WordList
    # Invisible characters could cut a name in two. The marks below are ours: a title must not hold them.
    $safe = $Text -replace '\p{Cf}', '' -replace '[\p{C}\p{Z}]+', ' ' -replace '[⟦⟧]', ''

    $used = [System.Collections.Generic.List[string]]::new()
    foreach ($entry in $Aliases.Names) {
        if (-not $safe.Contains($entry.Name, 'OrdinalIgnoreCase')) { continue }
        $pattern = $entry.Name -replace '([^\p{L}\p{N}\s])', '\$1'
        $safe = $safe -replace "(?<![\p{L}\p{N}⟦])$pattern(?![\p{L}\p{N}⟧])", "⟦$($used.Count)⟧"
        $used.Add($entry.Alias)
    }

    $safe = $safe -replace '⟦\d+⟧|[^\s⟦⟧()\[\]{}"“”«»,;:!?]+', {
        $word = $_.Value
        if ($word[0] -eq '⟦') { return $word }
        # "sign-in" and "user/device" are several words. "evil.example" is one, and is not known.
        $parts = @($word.Trim('.') -split '[-/\u0027\u2019]' | Where-Object { $_ })
        $hidden = @($parts | Where-Object { $_ -match '[\p{L}\p{N}]' -and $_ -notmatch '^\d{1,3}$' -and -not $words.ContainsKey($_) })
        if ($hidden) { '(hidden)' } else { $word }
    }
    $safe = $safe -replace '\(hidden\)([\s:,;/]*\(hidden\))+', '(hidden)'
    $safe = Protect-Text $safe
    for ($i = 0; $i -lt $used.Count; $i++) { $safe = $safe.Replace("⟦$i⟧", $used[$i]) }
    # A long title is cut by Protect-Text, perhaps in the middle of a mark.
    $safe -replace '⟦\d*…?', '…' -replace '⟧', ''
}
