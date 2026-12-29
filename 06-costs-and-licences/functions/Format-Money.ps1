function Format-Money {
    <#
    .SYNOPSIS
        Shows an amount in the style of the language: 1,234.50 CAD or 1 234,50 CAD.
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter(Mandatory)] [object] $Context,
        [Parameter(Mandatory)] [double] $Amount,
        [string] $Currency
    )

    $text = $Amount.ToString('N2', [cultureinfo]::InvariantCulture)
    if ($Context.Settings.Language -eq 'fr') { $text = $text.Replace(',', ' ').Replace('.', ',') }
    "$text $Currency".Trim()
}
