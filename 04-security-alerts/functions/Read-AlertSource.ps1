function Read-AlertSource {
    <#
    .SYNOPSIS
        Reads one source. If it fails, keeps what was already read and adds a critical item.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] [object] $Context,
        [Parameter(Mandatory)] [ValidateSet('Defender', 'Sentinel', 'Roles', 'EligibleRoles', 'SignIns', 'Changes')] [string] $Name,
        [string[]] $Users = @()
    )

    $data = [System.Collections.Generic.List[object]]::new()
    $status = 'Off'
    $item = $null
    if (@($Context.Settings.Sources | Where-Object { $_.Name -eq $Name -and $_.Enabled })) {
        try {
            switch ($Name) {
                'Defender' { Get-DefenderAlert -Context $Context | ForEach-Object { $data.Add($_) } }
                'Sentinel' { Get-SentinelAlert -Context $Context | ForEach-Object { $data.Add($_) } }
                'Roles' { Get-AdminAccount -Context $Context -List roleAssignments | ForEach-Object { $data.Add($_) } }
                'EligibleRoles' { Get-AdminAccount -Context $Context -List roleEligibilitySchedules | ForEach-Object { $data.Add($_) } }
                'SignIns' { Get-SignInHistory -Context $Context -Users $Users | ForEach-Object { $data.Add($_) } }
                'Changes' { Get-AccountChange -Context $Context -Users $Users | ForEach-Object { $data.Add($_) } }
            }
            # No alert at all in the whole period, open or closed, usually means that we do not see them.
            if ($Name -in 'Defender', 'Sentinel' -and $data.Count -eq 0) { Stop-Check -Reason NothingVisible }
            $status = 'Done'
        }
        catch {
            $status = 'Failed'
            $item = New-FailedCheckItem -Context $Context -Check $Name -ErrorRecord $_
        }
    }
    Write-Host "Source ${Name}: $status"
    [pscustomobject]@{ Name = $Name; Status = $status; Data = $data.ToArray(); Item = $item }
}
