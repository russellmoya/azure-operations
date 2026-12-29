function Get-DeviceText {
    <#
    .SYNOPSIS
        Lists the devices of a person: system, company or private, and a short id. A device name often holds
        a person's name, so it is never shown.
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter(Mandatory)] [object] $Context,
        [Parameter(Mandatory)] [string] $Id
    )

    # An application cannot read /users/{id}/ownedDevices, so the owners are read from the devices.
    $devices = Invoke-ReadOnlyRequest -Context $Context -Service Graph -Uri 'https://graph.microsoft.com/v1.0/devices?$expand=registeredOwners' -All
    $texts = foreach ($device in $devices | Where-Object { $Id -in @($_.registeredOwners | ForEach-Object { $_.id }) }) {
        $owner = if ((Get-Field $device 'trustType') -eq 'Workplace') { 'Device.Private' } else { 'Device.Company' }
        '{0}, {1} ({2})' -f (ConvertTo-SafeText (Get-Field $device 'operatingSystem')), (Get-Text -Context $Context -Key $owner), $device.id.Substring(0, 8)
    }
    if ($texts) { $texts -join '; ' } else { Get-Text -Context $Context -Key 'Device.None' }
}
