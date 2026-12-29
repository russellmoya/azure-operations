function Write-ReportFile {
    <#
    .SYNOPSIS
        Saves a report file on this computer. The only function in this repository that writes a file.
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter(Mandatory)] [string] $Folder,
        [Parameter(Mandatory)] [ValidatePattern('^[\w-]+\.(md|json)$')] [string] $Name,
        [Parameter(Mandatory)] [string] $Content
    )

    $null = New-Item -Path $Folder -ItemType Directory -Force
    $path = Join-Path (Resolve-Path -LiteralPath $Folder).ProviderPath $Name
    Set-Content -LiteralPath $path -Value $Content -Encoding utf8NoBOM -NoNewline
    $path
}
