function Get-ShortHash {
    <#
    .SYNOPSIS
        Returns a short fingerprint of a text. Tells two names apart without storing them.
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param([Parameter(Mandatory)] [string] $Value)

    $bytes = [System.Text.Encoding]::UTF8.GetBytes($Value.ToLowerInvariant())
    $hash = [System.Security.Cryptography.SHA256]::HashData($bytes)
    [System.BitConverter]::ToString($hash, 0, 6).Replace('-', '').ToLowerInvariant()
}
