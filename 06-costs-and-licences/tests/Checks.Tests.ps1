# Each check, with the sample data of the demo and one difference at a time.
BeforeAll {
    Import-Module "$PSScriptRoot/../../shared/Shared.psd1"
    Import-Module "$PSScriptRoot/../functions/Costs.psd1"
    . "$PSScriptRoot/helpers/New-CostTestContext.ps1"

    $root = '/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-demo-files'
    $graph = 'https://graph.microsoft.com/v1.0'

    function New-Reply($Url, $Value, $Status = 200) { @{ url = $Url; replies = @(@{ status = $Status; body = @{ value = @($Value) } }) } }
    function Get-Finding($Result) {
        # "Kind Id" of each item, easy to compare. The notes are tested apart.
        $Result.Items | Where-Object { (Get-Field $_ 'Kind') -ne 'Note' } | ForEach-Object { "$((Get-Field $_ 'Kind') ?? $_.Level) $($_.Id)" }
    }
    function Get-Note($Result) { $Result.Items | Where-Object { (Get-Field $_ 'Kind') -eq 'Note' } | ForEach-Object What }
    function New-List($Type, $Items) {
        # The list of one type, and the list of all resources, which agrees.
        New-Reply "*/${Type}?api-version*" $Items
        New-Reply '*/resources?api-version*' @($Items | ForEach-Object { @{ id = $_.id; name = $_.name; type = $Type } })
    }
    function New-Plan($Sku, $Capacity = 1, $Sites = 1, $Tier = 'Basic') {
        New-List 'Microsoft.Web/serverfarms' @{
            id = "$root/providers/Microsoft.Web/serverfarms/asp-test"; name = 'asp-test'; location = 'Canada Central'
            sku = @{ name = $Sku; tier = $Tier; capacity = $Capacity }; properties = @{ numberOfSites = $Sites; reserved = $true }
        }
    }
    function New-Load($Cpu = 20, $CpuMinute = 40, $Memory = 20, $MemoryMinute = 40, $Hours = 720) {
        @{ plan = 'asp-test'; cpu = $Cpu; cpuMinute = $CpuMinute; memory = $Memory; memoryMinute = $MemoryMinute; hours = $Hours }
    }
    function New-Cost($Type, $Name, $PerDay = 10) { @{ id = "$root/providers/$Type/$Name"; service = 'Test'; perDay = $PerDay } }
    function New-Disk($State = 'Unattached', $Since = '2026-10-01T00:00:00Z', $Options = @{}) {
        $disk = @{ id = "$root/providers/Microsoft.Compute/disks/disk-test"; name = 'disk-test'; sku = @{ name = 'Premium_LRS' }; properties = @{ diskState = $State; diskSizeGB = 64; timeCreated = '2026-01-01T00:00:00Z'; LastOwnershipUpdateTime = $Since } }
        foreach ($key in $Options.Keys) { $disk[$key] = $Options[$key] }
        New-List 'Microsoft.Compute/disks' $disk
    }
    function New-Tenant($Products, $Users, $SignIns = @(@{ id = 'someone'; signInActivity = @{ lastSuccessfulSignInDateTime = '2027-01-15T00:00:00Z' } })) {
        # Products: name = bought. Users: a list of @{ id; enabled; created; has = names; off = names with a service turned off }.
        New-Reply "$graph/subscribedSkus" @(
            foreach ($name in $Products.Keys) { @{ skuId = $name; skuPartNumber = $name; appliesTo = 'User'; prepaidUnits = @{ enabled = $Products[$name] }; consumedUnits = @($Users | Where-Object { $_.has -contains $name }).Count } }
        )
        New-Reply "$graph/directory/subscriptions" @(foreach ($name in $Products.Keys) { @{ skuId = $name; status = 'Enabled'; isTrial = $false; totalLicenses = $Products[$name]; nextLifecycleDateTime = '2027-03-14T00:00:00Z' } })
        New-Reply '*/users?$select=id,accountEnabled*' @(
            foreach ($user in $Users) {
                @{
                    id = $user.id; accountEnabled = $user['enabled'] ?? $true; createdDateTime = $user['created'] ?? '2025-01-01T00:00:00Z'
                    assignedLicenses = @(foreach ($name in $user.has) { @{ skuId = $name; disabledPlans = @(if ($name -in $user['off']) { 'a-service' }) } })
                }
            }
        )
        New-Reply '*/users?$select=id,signInActivity*' $SignIns
    }
}

Describe 'Every check' {
    It '<_> is critical when access is refused' -ForEach 'AzureCosts', 'AppServicePlans', 'UnattachedResources', 'MissingTags', 'Licences', 'InactiveAccounts' {
        $result = Invoke-CostCheck (New-CostTestContext -Replies (New-Reply '*' @() 403)) $_
        $result.Status | Should -Be 'Failed'
        $result.Items | Should -HaveCount 1
        $result.Items[0].Level | Should -Be 'Critical'
        $result.Items[0].Action | Should -Match 'Access was refused'
    }
    It '<_> is critical when the answer is empty: no data is not good news' -ForEach 'AzureCosts', 'AppServicePlans', 'UnattachedResources', 'MissingTags', 'Licences', 'InactiveAccounts' {
        $result = Invoke-CostCheck (New-CostTestContext -Replies (New-Reply '*' @())) $_
        $result.Status | Should -Be 'Failed'
        $result.Items[0].Action | Should -Match 'shows nothing'
    }
    It '<_> is critical when the answer changes shape' -ForEach 'AzureCosts', 'AppServicePlans', 'UnattachedResources', 'MissingTags', 'Licences', 'InactiveAccounts' {
        $result = Invoke-CostCheck (New-CostTestContext -Replies (New-Reply '*' @{ surprise = 1 })) $_
        $result.Status | Should -Be 'Failed'
        $result.Items[0].Action | Should -Match 'not in the expected format'
    }
    It '<Check>: when Azure forgets a resource of <Type> in its list, it is read alone' -ForEach @(
        @{ Check = 'AppServicePlans'; Type = 'Microsoft.Web/serverfarms'; Name = 'asp-demo-shop' }
        @{ Check = 'UnattachedResources'; Type = 'Microsoft.Compute/disks'; Name = 'disk-demo-files' }
        @{ Check = 'UnattachedResources'; Type = 'Microsoft.Network/publicIPAddresses'; Name = 'pip-demo-files' }
    ) {
        $empty = New-Reply "*/${Type}?api-version*" @()
        $refused = Invoke-CostCheck (New-CostTestContext -Replies $empty, (New-Reply "*/$Type/*" @() 403)) $Check
        $refused.Status | Should -Be 'Failed'
        $refused.Items[0].Action | Should -Match 'Access was refused'

        # "Not found" is an answer: the resource was just deleted. The report still says so.
        $deleted = Invoke-CostCheck (New-CostTestContext -Replies $empty, (New-Reply "*/$Type/*" @() 404)) $Check
        $deleted.Status | Should -Be 'Done'
        Get-Finding $deleted | Should -BeNullOrEmpty
        (Get-Note $deleted) -join ' ' | Should -Match "no longer exist: .*$Name"
    }
    It 'accepts an empty list when the subscription really has none' {
        $replies = (New-Reply '*/disks?api-version*' @()), (New-Reply '*/publicIPAddresses?api-version*' @()), (New-Reply '*/resources?api-version*' @{ id = "$root/providers/x/y/a"; name = 'a'; type = 'x/y' })
        $result = Invoke-CostCheck (New-CostTestContext -Replies $replies) UnattachedResources
        $result.Status | Should -Be 'Done'
        $result.Items | Should -BeNullOrEmpty
    }
    It '<_> names the setting that is missing' -ForEach 'AzureCosts', 'AppServicePlans', 'UnattachedResources', 'MissingTags' {
        $result = Invoke-CostCheck (New-CostTestContext -Settings @{ SubscriptionId = '' }) $_
        $result.Items[0].Action | Should -Be 'A value is missing in the settings (SubscriptionId). Complete the settings, or turn this check off.'
    }
    It '<_> finds nothing in the sample where all is fine' -ForEach 'AzureCosts', 'AppServicePlans', 'UnattachedResources', 'MissingTags', 'Licences', 'InactiveAccounts' {
        $result = Invoke-CostCheck (New-CostTestContext) $_
        $result.Status | Should -Be 'Done'
        Get-Finding $result | Should -BeNullOrEmpty
    }
}

Describe 'AzureCosts' {
    It 'stops when <Case>, instead of showing a wrong amount' -ForEach @(
        @{ Case = 'the bill has two currencies'; Currency = 'USD'; Setting = 'CAD'; Message = 'more than one currency' }
        @{ Case = 'the settings give another currency'; Currency = 'CAD'; Setting = 'EUR'; Message = 'Azure.Currency must be CAD' }
    ) {
        $costs = @{ id = "$root/other"; service = 'Test'; perDay = 1; currency = $Currency }
        $result = Invoke-CostCheck (New-CostTestContext -Costs $costs -Settings @{ Azure = @{ Currency = $Setting } }) AzureCosts
        $result.Status | Should -Be 'Failed'
        $result.Items[0].Action | Should -Match $Message
    }
    It 'never counts a day that Azure returns in the wrong month' {
        $line = @{ kind = 'legacy'; properties = @{ date = '2026-12-31T00:00:00Z'; cost = 999; billingCurrency = 'CAD'; resourceId = "$root/a"; chargeType = 'Usage'; meterDetails = @{ meterCategory = 'Test' } } }
        $good = @{ kind = 'legacy'; properties = @{ date = '2027-01-10T00:00:00Z'; cost = 5; billingCurrency = 'CAD'; resourceId = "$root/a"; chargeType = 'Usage'; meterDetails = @{ meterCategory = 'Test' } } }
        $context = New-CostTestContext -Alone -Replies (New-Reply "*/usageDetails*ge%20%272027-01-01%27*" $line, $good), (New-Reply '*/usageDetails*' @())
        $all = Get-CostTable -Context $context -By All
        "$($all.Month) $($all.LastMonth)" | Should -Be '5 0'
    }
    It 'stops when Azure ignores the dates of the request: last month would look free' {
        $line = @{ kind = 'modern'; properties = @{ date = '2027-01-10T00:00:00Z'; costInBillingCurrency = 5; billingCurrencyCode = 'CAD'; instanceName = "$root/a"; chargeType = 'Usage'; meterCategory = 'Test' } }
        $result = Invoke-CostCheck (New-CostTestContext -Replies (New-Reply '*/usageDetails*' $line)) AzureCosts
        $result.Status | Should -Be 'Failed'
        $result.Items[0].Action | Should -Match 'Azure ignored the dates'
    }
    It 'reads both formats of Azure: <Kind>' -ForEach @(
        @{ Kind = 'legacy'; Fields = @{ cost = 5; billingCurrency = 'CAD'; resourceId = '/subscriptions/0/resourceGroups/rg-a/providers/a/b/c'; meterDetails = @{ meterCategory = 'Test' } } }
        @{ Kind = 'modern'; Fields = @{ costInBillingCurrency = 5; billingCurrencyCode = 'CAD'; instanceName = '/subscriptions/0/resourceGroups/rg-a/providers/a/b/c'; meterCategory = 'Test' } }
    ) {
        $line = @{ kind = $Kind; properties = $Fields + @{ date = '2027-01-10T00:00:00Z'; chargeType = 'Usage' } }
        $context = New-CostTestContext -Alone -Replies (New-Reply "*/usageDetails*ge%20%272027-01-01%27*" $line), (New-Reply '*/usageDetails*' @())
        $row = @((Get-SharedData -Context $context -Name Costs).Rows)[0]
        "$($row.Cost) $($row.Service) $($row.Group) $($row.Name)" | Should -Be '5 Test rg-a c'
    }
    It 'names a group that is billed but not visible' {
        $context = New-CostTestContext -Costs @{ id = '/subscriptions/0/resourceGroups/rg-secret/providers/a/b/c'; service = 'Test'; perDay = 1 }
        Get-Finding (Invoke-CostCheck $context AzureCosts) | Should -Be 'Attention hidden:rg-secret'
    }
}

Describe 'AppServicePlans' {
    It '<Case>' -ForEach @(
        @{ Case = 'finds a plan without an app'; Sku = 'S1'; Sites = 0; Expected = 'Recommendation plan-empty:rg-demo-files/asp-test'; Saving = 300 }
        @{ Case = 'proposes one instance less'; Sku = 'S1'; Capacity = 3; Expected = 'Recommendation plan-size:rg-demo-files/asp-test'; Saving = 100 }
        @{ Case = 'proposes the smaller size, with its price'; Sku = 'B2'; Expected = 'Recommendation plan-size:rg-demo-files/asp-test'; Saving = 271.5 }
        @{ Case = 'proposes the smaller size without an amount when its price is missing'; Sku = 'S2'; Expected = 'Recommendation plan-size:rg-demo-files/asp-test'; Saving = $null }
        @{ Case = 'proposes nothing under the smallest size'; Sku = 'B1'; Expected = $null }
        @{ Case = 'leaves out a plan without a fixed cost'; Sku = 'Y1'; Tier = 'Dynamic'; Sites = 0; Expected = $null }
    ) {
        $replies = (New-Plan $Sku ($Capacity ?? 1) ($Sites ?? 1) ($Tier ?? 'Basic')), (New-Reply '*/asp-test/sites?*' @())
        $result = Invoke-CostCheck (New-CostTestContext -Replies $replies -Loads (New-Load) -Costs (New-Cost 'Microsoft.Web/serverfarms' 'asp-test')) AppServicePlans
        $result.Status | Should -Be 'Done'
        Get-Finding $result | Should -Be $Expected
        if ($Expected) { @($result.Items)[0].Saving | Should -Be $Saving }
    }
    It 'finds a plan that is missing in <Case>' -ForEach @(
        @{ Case = 'an empty list'; Listed = @() }
        @{ Case = 'an incomplete list'; Listed = @('asp-other') }
    ) {
        $plans = foreach ($name in 'asp-other', 'asp-test') {
            @{ id = "$root/providers/Microsoft.Web/serverfarms/$name"; name = $name; location = 'Canada Central'; sku = @{ name = 'B1'; tier = 'Basic'; capacity = 1 }; properties = @{ numberOfSites = [int]($name -eq 'asp-other') } }
        }
        $replies = @(
            New-Reply '*/Microsoft.Web/serverfarms?api-version*' @($plans | Where-Object { $_.name -in $Listed })
            New-Reply '*/resources?api-version*' @($plans | ForEach-Object { @{ id = $_.id; name = $_.name; type = 'Microsoft.Web/serverFarms' } })
            New-Reply '*/asp-test/sites?*' @()
            foreach ($plan in $plans) { @{ url = "*/serverfarms/$($plan.name)?api-version*"; replies = @(@{ status = 200; body = $plan }) } }
        )
        $result = Invoke-CostCheck (New-CostTestContext -Replies $replies) AppServicePlans
        $result.Status | Should -Be 'Done'
        Get-Finding $result | Should -Be 'Recommendation plan-empty:rg-demo-files/asp-test'
        Get-Note $result | Should -BeNullOrEmpty
    }
    It 'does not trust the number of apps alone' {
        $context = New-CostTestContext -Replies (New-Plan S1 1 0), (New-Reply '*/asp-test/sites?*' @{ name = 'app-hidden' })
        Get-Finding (Invoke-CostCheck $context AppServicePlans) | Should -BeNullOrEmpty
    }
    It 'proposes nothing when <Case>' -ForEach @(
        @{ Case = 'the processor is busy'; Load = @{ Cpu = 41 }; Note = $null }
        @{ Case = 'the memory is busy'; Load = @{ Memory = 41 }; Note = $null }
        @{ Case = 'there are short peaks'; Load = @{ CpuMinute = 95 }; Note = 'short peaks' }
        @{ Case = 'the plan has less than 28 days of measures'; Load = @{ Hours = 600 }; Note = 'less than 28 days' }
    ) {
        $result = Invoke-CostCheck (New-CostTestContext -Replies (New-Plan S1 3) -Loads (New-Load @Load)) AppServicePlans
        Get-Finding $result | Should -BeNullOrEmpty
        if ($Note) { (Get-Note $result) -join ' ' | Should -Match $Note } else { Get-Note $result | Should -BeNullOrEmpty }
    }
}

Describe 'UnattachedResources' {
    It '<Case>' -ForEach @(
        @{ Case = 'finds a disk without a machine'; Disk = @{}; Expected = 'Recommendation disk:rg-demo-files/disk-test'; What = 'Disk without a machine: disk-test (64 GB, Premium_LRS)' }
        @{ Case = 'leaves the disk of a stopped machine'; Disk = @{ State = 'Reserved' }; Expected = $null }
        @{ Case = 'only counts a disk detached this week'; Disk = @{ Since = '2027-01-12T00:00:00Z' }; Expected = $null; Note = 'less than 14 days ago' }
        @{ Case = 'only asks about a disk made by Kubernetes'; Disk = @{ Options = @{ tags = @{ 'kubernetes.io-created-for-pvc-name' = 'data' } } }; Expected = 'Question disk:rg-demo-files/disk-test'; What = 'Detached disk, made by a tool: disk-test (64 GB, Premium_LRS)' }
    ) {
        $result = Invoke-CostCheck (New-CostTestContext -Replies (New-Disk @Disk) -Costs (New-Cost 'Microsoft.Compute/disks' 'disk-test')) UnattachedResources
        Get-Finding $result | Should -Be $Expected
        if ($Note) { (Get-Note $result) -join ' ' | Should -Match $Note }
        if ($What) { $result.Items[0].What | Should -Be $What }
    }
    It 'finds a public address that nothing uses, and leaves <Case>' -ForEach @(
        @{ Case = 'the one of a network card'; Properties = @{ ipConfiguration = @{ id = 'nic' } } }
        @{ Case = 'the one of a NAT gateway'; Properties = @{ natGateway = @{ id = 'nat' } } }
    ) {
        $address = @{ id = "$root/providers/Microsoft.Network/publicIPAddresses/pip-test"; name = 'pip-test'; sku = @{ name = 'Standard' }; properties = @{} }
        $used = @{ id = "$root/providers/Microsoft.Network/publicIPAddresses/pip-used"; name = 'pip-used'; sku = @{ name = 'Standard' }; properties = $Properties }
        $context = New-CostTestContext -Replies (New-List 'Microsoft.Network/publicIPAddresses' @($address, $used))
        Get-Finding (Invoke-CostCheck $context UnattachedResources) | Should -Be 'Recommendation address:rg-demo-files/pip-test'
    }
    It 'proposes nothing more after a decision, until its date' -ForEach @(
        @{ Until = '2027-07-01'; Expected = 'NoAction disk:rg-demo-files/disk-test' }
        @{ Until = '2027-01-10'; Expected = 'Recommendation disk:rg-demo-files/disk-test' }
    ) {
        $decision = @{ Id = 'disk:rg-demo-files/disk-test'; State = 'NoAction'; ReviewAfter = [datetime]$Until }
        Get-Finding (Invoke-CostCheck (New-CostTestContext -Replies (New-Disk) -Decisions $decision) UnattachedResources) | Should -Be $Expected
    }
}

Describe 'MissingTags' {
    It 'gives one item per group, and accepts the tag of the group' {
        $groups = New-Reply '*/resourcegroups?api-version*' @{ id = $root; name = 'rg-demo-files' }, @{ id = $root.Replace('files', 'shop'); name = 'rg-demo-shop'; tags = @{ project = 'shop' } }
        $resources = New-Reply '*/resources?api-version*' @(
            foreach ($name in 'a', 'b') { @{ id = "$root/providers/x/y/$name"; name = $name; type = 'x/y' } }
            @{ id = "$root/providers/x/y/c"; name = 'c'; type = 'x/y'; tags = @{ project = 'files' } }
            @{ id = "$($root.Replace('files', 'shop'))/providers/x/y/d"; name = 'd'; type = 'x/y' }
        )
        $result = Invoke-CostCheck (New-CostTestContext -Replies $groups, $resources) MissingTags
        $result.Items | Should -HaveCount 1
        $result.Items[0].What | Should -Be 'Resources without a project: 2, in rg-demo-files'
        $result.Items[0].Proof | Should -Match ': a, b\.$'
    }
}

Describe 'Licences' {
    It '<Case>' -ForEach @(
        @{ Case = 'finds licences that are not assigned, after the reserve'; Bought = @{ SPE_E3 = 5 }; Users = @(@{ id = 'a'; has = 'SPE_E3' }); Expected = 'Recommendation licence-unassigned:spe_e3'; Saving = 100.2 }
        @{ Case = 'finds licences on blocked accounts'; Bought = @{ EXCHANGESTANDARD = 1 }; Users = @(@{ id = 'a'; enabled = $false; has = 'EXCHANGESTANDARD' }); Expected = 'Recommendation licence-blocked:exchangestandard'; Saving = 5.5 }
        @{ Case = 'finds a licence that is included in another one'; Bought = @{ SPE_E3 = 1; EXCHANGESTANDARD = 1 }; Users = @(@{ id = 'a'; has = 'SPE_E3', 'EXCHANGESTANDARD' }); Expected = 'Recommendation licence-duplicate:exchangestandard'; Saving = 5.5 }
        @{ Case = 'leaves out a free product'; Bought = @{ FLOW_FREE = 10000 }; Users = @(@{ id = 'a'; has = 'FLOW_FREE' }); Expected = $null }
        @{ Case = 'gives no amount without a price'; Bought = @{ VISIOCLIENT = 2 }; Users = @(@{ id = 'a'; has = 'VISIOCLIENT' }); Expected = 'Recommendation licence-unassigned:visioclient'; Saving = $null; Note = 'No price in the settings for: VISIOCLIENT' }
    ) {
        $result = Invoke-CostCheck (New-CostTestContext -Replies (New-Tenant $Bought $Users)) Licences
        Get-Finding $result | Should -Be $Expected
        if ($Expected) { @($result.Items)[0].Saving | Should -Be $Saving }
        if ($Note) { (Get-Note $result) -join ' ' | Should -Match $Note }
    }
    It 'does not count a duplicate when a service of the larger licence is off, and says so' {
        $users = @(@{ id = 'a'; has = 'SPE_E3', 'EXCHANGESTANDARD'; off = @('SPE_E3') })
        $result = Invoke-CostCheck (New-CostTestContext -Replies (New-Tenant @{ SPE_E3 = 1; EXCHANGESTANDARD = 1 } $users)) Licences
        Get-Finding $result | Should -BeNullOrEmpty
        Get-Note $result | Should -Contain 'Possible duplicates not counted, because a service of the larger licence is turned off: 1.'
    }
    It 'leaves out the accounts of the exceptions group, and says how many' {
        $replies = (New-Tenant @{ EXCHANGESTANDARD = 1 } @(@{ id = 'shared'; enabled = $false; has = 'EXCHANGESTANDARD' })), (New-Reply '*/transitiveMembers*' @{ id = 'shared' })
        $result = Invoke-CostCheck (New-CostTestContext -Replies $replies) Licences
        Get-Finding $result | Should -BeNullOrEmpty
        Get-Note $result | Should -Contain 'Accounts left out because they are in the exceptions group: 1.'
    }
    It 'stops when the exceptions group cannot be read: a wrong advice is worse than none' {
        $result = Invoke-CostCheck (New-CostTestContext -Replies (New-Reply '*/transitiveMembers*' @() 404)) Licences
        $result.Status | Should -Be 'Failed'
    }
    It 'leaves out a trial, and asks to check an old price' {
        $trial = New-Reply "$graph/directory/subscriptions" @{ skuId = 'EXCHANGESTANDARD'; status = 'Enabled'; isTrial = $true; totalLicenses = 25; nextLifecycleDateTime = $null }
        $tenant = New-Tenant @{ EXCHANGESTANDARD = 25; SPE_E3 = 1 } @(@{ id = 'a'; has = 'SPE_E3' })
        $old = @{ Microsoft365 = @{ Licences = @(@{ Sku = 'SPE_E3'; Name = 'E3'; Price = 50; Date = '2025-01-01' }) } }
        $result = Invoke-CostCheck (New-CostTestContext -Replies $trial, $tenant -Settings $old) Licences
        Get-Finding $result | Should -BeNullOrEmpty
        Get-Note $result | Should -Contain 'Trial licences, left out: EXCHANGESTANDARD.'
        Get-Note $result | Should -Contain 'Prices of more than 365 days, to check: SPE_E3.'
    }
}

Describe 'InactiveAccounts' {
    It 'asks a question about <Case>' -ForEach @(
        @{ Case = '60 days without a sign-in'; Last = '2026-11-15T00:00:00Z'; Created = '2025-01-01T00:00:00Z'; Expected = '60 to 89 days: 1. For 90 days or more, or never: 0' }
        @{ Case = '90 days without a sign-in'; Last = '2026-10-01T00:00:00Z'; Created = '2025-01-01T00:00:00Z'; Expected = '60 to 89 days: 0. For 90 days or more, or never: 1' }
        @{ Case = 'an old account that never signed in'; Last = $null; Created = '2025-01-01T00:00:00Z'; Expected = 'or never: 1' }
        @{ Case = 'nobody, when the account is new'; Last = $null; Created = '2027-01-10T00:00:00Z'; Expected = $null }
        @{ Case = 'nobody, when the sign-in is recent'; Last = '2027-01-10T00:00:00Z'; Created = '2025-01-01T00:00:00Z'; Expected = $null }
    ) {
        $signIns = @(@{ id = 'someone'; signInActivity = @{ lastSuccessfulSignInDateTime = '2027-01-15T00:00:00Z' } }, @{ id = 'a'; signInActivity = @{ lastSuccessfulSignInDateTime = $Last } })
        $context = New-CostTestContext -Replies (New-Tenant @{ EXCHANGESTANDARD = 1 } @(@{ id = 'a'; created = $Created; has = 'EXCHANGESTANDARD' }) $signIns)
        $result = Invoke-CostCheck $context InactiveAccounts
        if ($Expected) {
            Get-Finding $result | Should -Be 'Question licence-inactive:exchangestandard'
            $result.Items[0].Proof | Should -Match $Expected
            $result.Items[0].Level | Should -Be 'Information'
        }
        else { Get-Finding $result | Should -BeNullOrEmpty }
    }
    It 'does not count failed sign-ins as activity' {
        $signIns = @(@{ id = 'someone'; signInActivity = @{ lastSuccessfulSignInDateTime = '2027-01-15T00:00:00Z' } }, @{ id = 'a'; signInActivity = @{ lastSignInDateTime = '2027-01-15T00:00:00Z' } })
        $context = New-CostTestContext -Replies (New-Tenant @{ EXCHANGESTANDARD = 1 } @(@{ id = 'a'; has = 'EXCHANGESTANDARD' }) $signIns)
        Get-Finding (Invoke-CostCheck $context InactiveAccounts) | Should -Be 'Question licence-inactive:exchangestandard'
    }
    It 'cannot run when nobody at all has a sign-in: a permission is missing' {
        $context = New-CostTestContext -Replies (New-Tenant @{ EXCHANGESTANDARD = 1 } @(@{ id = 'a'; has = 'EXCHANGESTANDARD' }) @(@{ id = 'a' }))
        (Invoke-CostCheck $context InactiveAccounts).Items[0].Action | Should -Match 'shows nothing \(signInActivity\)'
    }
}
