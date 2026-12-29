function Find-UnsafeCommand {
    <#
    .SYNOPSIS
        Reads PowerShell code without running it, and lists everything that is not known to be read-only.
    .DESCRIPTION
        Works with a list of what is allowed, not of what is forbidden: a new or unknown
        command fails until a person has looked at it and added it here.
    .PARAMETER Name
        File name of the code. Some commands are allowed in one file only.
    .PARAMETER Known
        Names of the functions defined in this repository.
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter(Mandatory)] [AllowEmptyString()] [string] $Code,
        [string] $Name = 'sample.ps1',
        [string[]] $Known = @()
    )

    $allowed = @(
        'ConvertFrom-Json', 'ConvertTo-Json', 'ForEach-Object', 'Get-ChildItem', 'Get-Content', 'Get-Date'
        'Group-Object', 'Import-Module', 'Import-PowerShellDataFile', 'Join-Path', 'Resolve-Path'
        'Select-Object', 'Set-StrictMode', 'Sort-Object', 'Start-Sleep', 'Test-Path', 'Where-Object', 'Write-Host'
    )
    $allowedInOneFile = @{
        'Invoke-WebRequest' = 'Invoke-HttpGet.ps1'
        'az'                = 'Initialize-AccessToken.ps1'
        'New-Item'          = 'Write-ReportFile.ps1'
        'Set-Content'       = 'Write-ReportFile.ps1'
    }
    $allowedTypes = @(
        'AllowEmptyString', 'AllowNull', 'bool', 'CmdletBinding', 'cultureinfo', 'datetime', 'double', 'guid', 'hashtable', 'int', 'long'
        'Math', 'object', 'ordered', 'OutputType', 'Parameter', 'pscustomobject', 'ref', 'securestring', 'string', 'switch', 'uri'
        'ValidatePattern', 'ValidateSet'
        'System.BitConverter', 'System.Collections.Generic.List', 'System.DateTimeKind', 'System.DateTimeOffset', 'System.Diagnostics.Stopwatch'
        'System.Globalization.DateTimeStyles', 'System.InvalidOperationException', 'System.Management.Automation.ErrorRecord'
        'System.Net.NetworkCredential', 'System.OperationCanceledException', 'System.Security.Cryptography.SHA256'
        'System.Text.Encoding', 'System.TimeoutException', 'System.TimeZoneInfo'
    )
    # Files that may run a script whose path is in a variable.
    $mayRunFiles = 'Invoke-Check.ps1', 'Shared.psm1', 'Start-DailyHealth.ps1'

    $tokens = $null
    $errors = $null
    $ast = [System.Management.Automation.Language.Parser]::ParseInput($Code, [ref]$tokens, [ref]$errors)
    if ($errors) { "$Name does not parse: $($errors[0].Message)" }

    foreach ($command in $ast.FindAll({ $args[0] -is [System.Management.Automation.Language.CommandAst] }, $true)) {
        $where = "${Name}:$($command.Extent.StartLineNumber)"
        $commandName = $command.GetCommandName()
        $text = $command.Extent.Text

        if (-not $commandName) {
            if ($Name -notin $mayRunFiles) { "$where runs a command chosen at run time: $text" }
        }
        elseif ($allowedInOneFile.ContainsKey($commandName)) {
            if ($Name -ne $allowedInOneFile[$commandName]) { "$where $commandName is not allowed in this file" }
            elseif ($commandName -eq 'Invoke-WebRequest') {
                $parameters = @($command.CommandElements | Where-Object { $_ -is [System.Management.Automation.Language.CommandParameterAst] } | ForEach-Object ParameterName)
                $permitted = 'Method', 'Uri', 'Authentication', 'Token', 'TimeoutSec', 'MaximumRedirection', 'SkipHttpErrorCheck', 'ErrorAction', 'Verbose', 'Debug'
                if ($text -cnotmatch '-Method Get -Uri ' -or @($parameters | Where-Object { $_ -notin $permitted }) -or $text -match '\s@\w') {
                    "$where only a plain GET is allowed: $text"
                }
            }
            elseif ($commandName -eq 'az' -and $text -notmatch '^az account get-access-token --resource \$resources\[\$service\] --query accessToken --output tsv') {
                "$where only 'az account get-access-token' is allowed: $text"
            }
        }
        elseif ($commandName -notin $allowed -and $commandName -notin $Known) {
            "$where $commandName is not in the list of read-only commands"
        }
    }

    $typeNames = @(
        $ast.FindAll({ $args[0] -is [System.Management.Automation.Language.TypeExpressionAst] -or $args[0] -is [System.Management.Automation.Language.TypeConstraintAst] -or $args[0] -is [System.Management.Automation.Language.AttributeAst] }, $true) | ForEach-Object TypeName
    )
    foreach ($type in $typeNames) {
        $short = if ($type -is [System.Management.Automation.Language.ArrayTypeName]) { $type.ElementType.FullName }
        elseif ($type -is [System.Management.Automation.Language.GenericTypeName]) { $type.TypeName.FullName }
        else { $type.FullName }
        if ($short -notin $allowedTypes) { "${Name}:$($type.Extent.StartLineNumber) the type [$short] is not in the list of safe types" }
    }

    foreach ($call in $ast.FindAll({ $args[0] -is [System.Management.Automation.Language.InvokeMemberExpressionAst] }, $true)) {
        if ($call.Member.Extent.Text -match '^(\$|")|^(Invoke|InvokeScript|InvokeReturnAsIs|InvokeWithContext|Create|Delete|Start)$') {
            "${Name}:$($call.Extent.StartLineNumber) the method $($call.Member.Extent.Text) is not allowed"
        }
    }
}
