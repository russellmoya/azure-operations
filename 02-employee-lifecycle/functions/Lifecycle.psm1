Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
# With this preference, PowerShell prints whole objects by itself, names included. Here, only CanChange decides.
$WhatIfPreference = $false

Import-Module (Join-Path $PSScriptRoot '../../shared/Shared.psd1')
foreach ($file in Get-ChildItem -Path $PSScriptRoot -Filter '*.ps1') {
    . $file.FullName
}
