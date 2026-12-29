<#
.SYNOPSIS
    3. Disks without a machine, and public IP addresses that nothing uses.
#>
[CmdletBinding()]
param([Parameter(Mandatory)] [object] $Context)

$check = 'UnattachedResources'
Assert-Setting -Context $Context -Name SubscriptionId
$recent = 0

foreach ($disk in Get-AzureList -Context $Context -Type 'Microsoft.Compute/disks' -Version '2026-03-02') {
    # "Reserved" is the disk of a stopped machine: it is used.
    if ((Get-Field $disk 'properties.diskState' -Required) -ne 'Unattached') { continue }
    $since = ConvertTo-UtcDate ((Get-Field $disk 'properties.LastOwnershipUpdateTime') ?? (Get-Field $disk 'properties.timeCreated' -Required))
    if ($since -gt $Context.Now.AddDays(- $Context.Settings.Limits.DetachedDays)) { $recent++; continue }

    $group = if ($disk.id -match '(?i)/resourceGroups/([^/]+)') { $Matches[1] }
    # Kubernetes and Site Recovery detach disks on purpose. That is a question, not a recommendation.
    $tags = Get-Field $disk 'tags'
    $names = "$($disk.name) $(if ($tags) { $tags.PSObject.Properties.Name })"
    $isTool = $names -match 'kubernetes\.io|k8s-azure|ASR-?Replica|asrseeddisk|ms-asr'
    $cost = Get-ResourceCost -Context $Context -ResourceId $disk.id
    $item = @{
        Values = $disk.name, (Get-Field $disk 'properties.diskSizeGB'), (Get-Field $disk 'sku.name'), (Format-Day $since), $(if ($cost.Day) { Format-Money -Context $Context -Amount $cost.Day -Currency $cost.Currency } else { Get-Text -Context $Context -Key 'Value.Unknown' })
        Saving = $cost.Month; Currency = $cost.Currency; Reason = $cost.Reason; Before = $cost.Month; Target = $disk.id; Link = Get-PortalLink $disk.id
    }
    New-Recommendation -Context $Context -Check $check -Id "disk:$group/$($disk.name)" -Text $(if ($isTool) { 'DiskTool' } else { 'Disk' }) -Risk High -Effort Low -Question:$isTool @item
}

foreach ($address in Get-AzureList -Context $Context -Type 'Microsoft.Network/publicIPAddresses' -Version '2026-03-01') {
    if ((Get-Field $address 'properties.ipConfiguration') -or (Get-Field $address 'properties.natGateway')) { continue }
    $group = if ($address.id -match '(?i)/resourceGroups/([^/]+)') { $Matches[1] }
    $cost = Get-ResourceCost -Context $Context -ResourceId $address.id
    $item = @{
        Values = $address.name, (Get-Field $address 'sku.name'), $(if ($cost.Day) { Format-Money -Context $Context -Amount $cost.Day -Currency $cost.Currency } else { Get-Text -Context $Context -Key 'Value.Unknown' })
        Saving = $cost.Month; Currency = $cost.Currency; Reason = $cost.Reason; Before = $cost.Month; Target = $address.id; Link = Get-PortalLink $address.id
    }
    New-Recommendation -Context $Context -Check $check -Id "address:$group/$($address.name)" -Text 'Address' -Risk Medium -Effort Low @item
}

$gone = @($Context.Resources['/gone/Microsoft.Compute/disks']) + @($Context.Resources['/gone/Microsoft.Network/publicIPAddresses'])
if ($gone) { New-ReportNote -Context $Context -Check $check -Text 'Gone' -Values ($gone -join ', ') }
if ($recent) { New-ReportNote -Context $Context -Check $check -Text 'RecentDisk' -Values $recent, $Context.Settings.Limits.DetachedDays }
