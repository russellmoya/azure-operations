function ConvertTo-DecisionLine {
    <#
    .SYNOPSIS
        Writes one line for follow-up.psd1, ready to copy. Numbers always use a dot, in both languages.
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param([Parameter(Mandatory)] [object] $Fields)

    $parts = foreach ($name in $Fields.Keys) {
        $value = $Fields[$name]
        if ($null -eq $value) { continue }
        $text = if ($value -is [string]) { "'$($value.Replace("'", "''"))'" }
        elseif ($value -is [double]) { $value.ToString('0.00', [cultureinfo]::InvariantCulture) }
        else { "$value" }
        "$name = $text"
    }
    "@{ $($parts -join '; ') }"
}
