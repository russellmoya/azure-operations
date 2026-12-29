Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$shared = Join-Path $PSScriptRoot '../../shared'
Import-Module (Join-Path $shared 'Shared.psd1')

# Protect-Text is private in the shared module. It is read here as it is, not copied.
$files = @(Get-ChildItem -Path $PSScriptRoot -Filter '*.ps1') + @(Get-ChildItem -Path (Join-Path $shared 'Private') -Filter 'Protect-Text.ps1')
foreach ($file in $files) {
    . $file.FullName
}
