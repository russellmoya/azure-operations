function Test-Identifier {
    <#
    .SYNOPSIS
        Says if a value is a real object number (GUID). Only these are used in the address of a request.
    #>
    [CmdletBinding()]
    [OutputType([bool])]
    param([Parameter(Position = 0)] [AllowNull()] [object] $Value)

    $id = [guid]::Empty
    $Value -is [string] -and $Value -match '^[0-9a-fA-F-]{36}$' -and [guid]::TryParse($Value, [ref]$id) -and $id -ne [guid]::Empty
}
