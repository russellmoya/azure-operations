function ConvertTo-SafeText {
    <#
    .SYNOPSIS
        Makes a name from outside safe to show: hides email addresses and removes Markdown signs.
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param([Parameter(Position = 0)] [AllowNull()] [object] $Value)

    $text = [string]$Value -replace '[^\s<>()]+@[^\s<>()]+', '(hidden)' -replace '[\\`*\[\]|#<>]', '' -replace '\s+', ' '
    if ($text.Length -gt 200) { $text.Substring(0, 200) } else { $text.Trim() }
}
