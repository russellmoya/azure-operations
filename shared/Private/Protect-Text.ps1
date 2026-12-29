function Protect-Text {
    <#
    .SYNOPSIS
        Makes a value from outside safe to show: hides addresses and tokens, neutralises Markdown and HTML.
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param([AllowNull()] [AllowEmptyString()] [object] $Value)

    $text = [string]$Value
    $text = $text -replace '[^\s<>"''()]+@[^\s<>"''()]+\.\w+', '(hidden)'
    $text = $text -replace 'eyJ[\w-]{10,}(\.[\w-]+)*', '(hidden)'
    $text = $text -replace '(?i)\b(sig|token|key|secret|password|pwd|code)=[^\s&;]+', '$1=(hidden)'
    $text = ($text -replace '\s+', ' ').Trim()
    if ($text.Length -gt 300) { $text = $text.Substring(0, 299) + '…' }
    $text = $text -replace '([\\`*\[\]|#])', '\$1'
    $text = $text -replace '(?<!\w)_|_(?!\w)', '\_'
    $text -replace '&', '&amp;' -replace '<', '&lt;' -replace '>', '&gt;'
}
