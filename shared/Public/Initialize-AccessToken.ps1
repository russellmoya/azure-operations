function Initialize-AccessToken {
    <#
    .SYNOPSIS
        Gets the access tokens once, at the start. The passwordless sign-in is only valid for a few minutes.
    .DESCRIPTION
        Uses the sign-in that already exists: the service connection in Azure DevOps,
        or "az login" on a computer. A failure is remembered, and each check that
        needs the token then reports that it cannot run.
        This is the only place that calls the Azure CLI, and only to read a token.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory)] [object] $Context)

    if ($Context.IsDemo) { return }

    $resources = [ordered]@{
        Azure       = 'https://management.azure.com/'
        KeyVault    = 'https://vault.azure.net'
        Graph       = 'https://graph.microsoft.com'
        AzureDevOps = '499b84ac-1321-427f-aa17-267ca6975798'
    }
    foreach ($service in $resources.Keys) {
        $value = $null
        if ($service -eq 'AzureDevOps' -and $env:SYSTEM_ACCESSTOKEN) {
            $value = $env:SYSTEM_ACCESSTOKEN
        }
        else {
            try {
                $value = az account get-access-token --resource $resources[$service] --query accessToken --output tsv 2>$null
                if ($LASTEXITCODE -ne 0) { $value = $null }
            }
            catch {
                $value = $null
            }
        }
        if ($value) {
            $Context.Tokens[$service] = [System.Net.NetworkCredential]::new('', ([string]$value).Trim()).SecurePassword
        }
        else {
            Write-Host "Sign-in failed for $service."
        }
    }
}
