function Get-SafeId {
    <#
    .SYNOPSIS
        Makes an Id that a person can copy into follow-up.psd1: simple characters only, and never an email address.
        An address becomes a fingerprint, so the same name always gives the same Id.
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param([Parameter(Mandatory)] [string] $Id)

    $hidden = $Id.ToLowerInvariant() -replace '[^\s/:]*@[^\s/:]*', { Get-ShortHash $_.Value }
    $hidden -replace '[^\w:./() -]', '_'
}
