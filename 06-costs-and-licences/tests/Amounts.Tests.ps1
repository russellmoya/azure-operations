# Every amount and every date rule, with numbers that can be checked by hand.
BeforeAll {
    Import-Module "$PSScriptRoot/../../shared/Shared.psd1"
    Import-Module "$PSScriptRoot/../functions/Costs.psd1"
    . "$PSScriptRoot/helpers/New-CostTestContext.ps1"

    $group = '/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-test'
    $id = "$group/providers/Microsoft.Compute/disks/disk-test"

    function New-Line($PerDay, $From, $To, $Options = @{}) {
        $line = @{ id = $id; service = 'Storage'; perDay = $PerDay }
        if ($From) { $line.from = $From }
        if ($To) { $line.to = $To }
        foreach ($key in $Options.Keys) { $line[$key] = $Options[$key] }
        $line
    }
    function New-Saving($Saving, $Target = 'a', $Currency = 'CAD', $Risk = 'Low', $Effort = 'Low', $Id = 'x') {
        [pscustomobject]@{ Id = $Id; Saving = $Saving; Target = $Target; Currency = $Currency; Risk = $Risk; Effort = $Effort }
    }
}

Describe 'Dates' {
    It 'on <Now>: <Start> to <End>, compared with <EarlierStart> to <EarlierEnd>' -ForEach @(
        @{ Now = '2027-01-18'; Days = 15; Start = '2027-01-01'; End = '2027-01-15'; EarlierStart = '2026-12-01'; EarlierEnd = '2026-12-15'; Final = $true }
        @{ Now = '2027-02-01'; Days = 0; Start = '2027-01-01'; End = '2027-01-29'; EarlierStart = '2026-12-01'; EarlierEnd = '2026-12-29'; Final = $false }
        @{ Now = '2027-02-08'; Days = 5; Start = '2027-01-01'; End = '2027-01-31'; EarlierStart = '2026-12-01'; EarlierEnd = '2026-12-31'; Final = $true }
        @{ Now = '2027-03-01'; Days = 0; Start = '2027-02-01'; End = '2027-02-26'; EarlierStart = '2027-01-01'; EarlierEnd = '2027-01-26'; Final = $false }
        @{ Now = '2027-03-15'; Days = 12; Start = '2027-03-01'; End = '2027-03-12'; EarlierStart = '2027-02-01'; EarlierEnd = '2027-02-12'; Final = $true }
        # March has more days than February: the comparison stops at the end of February.
        @{ Now = '2027-04-05'; Days = 2; Start = '2027-03-01'; End = '2027-03-31'; EarlierStart = '2027-02-01'; EarlierEnd = '2027-02-28'; Final = $false }
    ) {
        $period = Get-CostPeriod -Now "${Now}T09:20:00Z" -DelayDays 3
        $period.Days | Should -Be $Days
        "$(Format-Day $period.Start) $(Format-Day $period.End) $(Format-Day $period.EarlierStart) $(Format-Day $period.EarlierEnd)" | Should -Be "$Start $End $EarlierStart $EarlierEnd"
        $period.LastIsFinal | Should -Be $Final
    }
}

Describe 'Forecast' {
    It 'counts a monthly purchase once, before and after it comes (<_>)' -ForEach '2027-06-14', '2027-06-21' {
        # 30 days at 10, and one purchase of 300 on the 12th.
        $purchase = @{ id = "$group/support"; service = 'Support'; type = 'Purchase'; frequency = 'Recurring' }
        $costs = @((New-Line 10), (New-Line 300 '2027-05-12' '2027-05-12' $purchase), (New-Line 300 '2027-06-12' '2027-06-12' $purchase))
        $context = New-CostTestContext -Alone -Now "${_}T09:20:00Z" -Costs $costs
        (Get-CostTable -Context $context -By All).Forecast | Should -Be 600
    }
    It 'estimates the last days of a month that just ended, and warns about its budget' {
        # 26 days seen at 110, 2 days to estimate: 3,080 for a budget of 3,000.
        $context = New-CostTestContext -Alone -Now '2027-03-01T09:20:00Z' -Costs (New-Line 110) -Settings @{ Azure = @{ Budget = 3000; ProjectBudgets = @{} } }
        $what = (Invoke-CostCheck $context AzureCosts).Items.What
        $what | Should -Contain 'Forecast above the budget: whole subscription, 2027-02 (3,080.00 CAD for a budget of 3,000.00 CAD)'
    }
    It 'is critical when the budget is already exceeded, and not before' {
        $settings = @{ Azure = @{ Budget = 149; ProjectBudgets = @{} } }
        $over = Invoke-CostCheck (New-CostTestContext -Alone -Costs (New-Line 10) -Settings $settings) AzureCosts
        $over.Items | Where-Object Level -EQ 'Critical' | ForEach-Object What | Should -Be 'Budget exceeded: whole subscription, 2027-01 (150.00 CAD for a budget of 149.00 CAD)'
        $settings.Azure.Budget = 310
        (Invoke-CostCheck (New-CostTestContext -Alone -Costs (New-Line 10) -Settings $settings) AzureCosts).Items.What | Should -Not -Match 'budget'
    }
    It 'estimates the days without data, and says how many there are' {
        $costs = (New-Line 10 $null '2027-01-05'), (New-Line 10 '2027-01-08')
        $context = New-CostTestContext -Alone -Costs $costs -Settings @{ Azure = @{ ProjectBudgets = @{} } }
        (Get-CostTable -Context $context -By All).Forecast | Should -Be 310
        (Invoke-CostCheck $context AzureCosts).Items.What | Should -Contain 'Days without any Azure cost data: 2. The forecast uses the average for them.'
    }
    It 'shows a budget whose project has no cost: its name may be wrong' {
        $context = New-CostTestContext -Alone -Costs (New-Line 10) -Settings @{ Azure = @{ ProjectBudgets = @{ shpo = 100 } } }
        (Get-CostTable -Context $context -By Project).Name | Should -Contain 'shpo'
    }
}

Describe 'Project of a cost' {
    It 'gives a cost to <Case>' -ForEach @(
        @{ Case = 'the tag of today, also for the days before the tag'; Own = 'new'; Tagged = @{ project = 'old' }; Expected = 'new' }
        @{ Case = 'the last known tag, when the resource is deleted'; Own = $null; Tagged = @{ project = 'old' }; Expected = 'old' }
        @{ Case = 'the tag of the group, when the resource has none'; Own = ''; Tagged = $null; Expected = 'from-group' }
    ) {
        $context = New-CostTestContext -Alone -Costs (New-Line 10 $null $null @{ tags = $Tagged })
        $context.Resources['/Resources'].Groups['rg-test'] = [pscustomobject]@{ Name = 'rg-test'; Id = $group; Project = 'from-group' }
        if ($null -ne $Own) { $context.Resources['/Resources'].Resources[$id.ToLowerInvariant()] = [pscustomobject]@{ Project = $Own } }
        (Get-CostTable -Context $context -By Project | Where-Object Now).Name | Should -Be $Expected
    }
}

Describe 'Unusual increase' {
    It '<Case>' -ForEach @(
        @{ Case = 'sees a sudden increase'; Before = 5; Now = 20; Usual = 35 }
        @{ Case = 'ignores a large increase in % of a very small cost'; Before = 0.1; Now = 1; Usual = $null }
        @{ Case = 'ignores a small increase in % of a large cost'; Before = 100; Now = 110; Usual = $null }
    ) {
        $context = New-CostTestContext -Alone -Costs (New-Line $Before $null '2027-01-08'), (New-Line $Now '2027-01-09')
        (Get-CostIncrease -Context $context).Usual | Should -Be $Usual
    }
    It 'sees a slow increase of 25 % every week' {
        # The last week starts on January 9. Weeks: 70, 87.5, 109.4, 136.7, 170.9.
        $costs = (New-Line 10 $null '2026-12-18'), (New-Line 12.5 '2026-12-19' '2026-12-25'), (New-Line 15.63 '2026-12-26' '2027-01-01'), (New-Line 19.53 '2027-01-02' '2027-01-08'), (New-Line 24.41 '2027-01-09')
        [Math]::Round((Get-CostIncrease -Context (New-CostTestContext -Alone -Costs $costs)).Usual) | Should -Be 70
    }
    It 'does not call a monthly charge an increase' {
        $costs = foreach ($month in '2026-11', '2026-12', '2027-01') { New-Line 300 "$month-12" "$month-12" }
        Get-CostIncrease -Context (New-CostTestContext -Alone -Costs ($costs + (New-Line 1))) | Should -BeNullOrEmpty
    }
    It 'says nothing with less than 6 weeks of data' {
        Get-CostIncrease -Context (New-CostTestContext -Alone -Costs (New-Line 5 '2026-12-20' '2027-01-08'), (New-Line 50 '2027-01-09')) | Should -BeNullOrEmpty
    }
    It 'stays open while the cost stays high, thanks to the usual level of the previous report' {
        $costs = (New-Line 5 $null '2026-12-18'), (New-Line 20 '2026-12-19')
        Get-CostIncrease -Context (New-CostTestContext -Alone -Costs $costs) | Should -BeNullOrEmpty
        $previous = [pscustomobject]@{ usualLevels = [pscustomobject]@{ 'cost-increase:/storage' = 35.0 } }
        (Get-CostIncrease -Context (New-CostTestContext -Alone -Costs $costs -PreviousState $previous)).Usual | Should -Be 35
    }
    It 'accepts a new normal level, and warns again only above it' {
        $decision = @{ Id = 'cost-increase:/storage'; State = 'NoAction'; Quantity = 140; ReviewAfter = [datetime]'2027-07-01' }
        $same = New-CostTestContext -Alone -Costs (New-Line 5 $null '2027-01-08'), (New-Line 20 '2027-01-09') -Decisions $decision
        Get-CostIncrease -Context $same | Should -BeNullOrEmpty
        $more = New-CostTestContext -Alone -Costs (New-Line 5 $null '2027-01-08'), (New-Line 30 '2027-01-09') -Decisions $decision
        (Get-CostIncrease -Context $more).Usual | Should -Be 140
    }
}

Describe 'Cost of one resource' {
    It 'uses the days since its creation: <Case>' -ForEach @(
        @{ Case = 'old'; From = $null; Month = 300; Reason = '' }
        @{ Case = '3 days old'; From = '2027-01-13'; Month = 300; Reason = '' }
    ) {
        $cost = Get-ResourceCost -Context (New-CostTestContext -Alone -Costs (New-Line 10 $From)) -ResourceId $id.ToUpperInvariant()
        $cost.Month | Should -Be $Month
        $cost.Currency | Should -Be 'CAD'
    }
    It 'gives no amount when <Case>' -ForEach @(
        @{ Case = 'its cost is 0, as with a reservation'; PerDay = 0; Name = 'disk-test'; Reason = 'Unknown.ZeroCost' }
        @{ Case = 'Azure shows no cost for it'; PerDay = 10; Name = 'disk-other'; Reason = 'Unknown.NoCostLine' }
    ) {
        $cost = Get-ResourceCost -Context (New-CostTestContext -Alone -Costs (New-Line $PerDay)) -ResourceId "$group/providers/Microsoft.Compute/disks/$Name"
        $cost.Month | Should -BeNullOrEmpty
        $cost.Reason | Should -Be $Reason
    }
}

Describe 'Total of the savings' {
    BeforeAll { $context = New-CostTestContext }
    It '<Case>' -ForEach @(
        @{ Case = 'counts the same target once, with its highest saving'; Items = @(@(30, 'a'), @(50, 'a'), @(20, 'b')); Expected = '70.00 CAD' }
        @{ Case = 'says "at least" when one saving is not known'; Items = @(@(30, 'a'), @($null, 'b')); Expected = 'at least 30.00 CAD' }
        @{ Case = 'never adds two currencies'; Items = @(@(30, 'a'), @(5, 'b', 'USD')); Expected = '30.00 CAD + 5.00 USD' }
        @{ Case = 'gives no total without any amount'; Items = @(, @($null, 'a')); Expected = $null }
        @{ Case = 'gives no total when nothing saves money directly'; Items = @(, @(0, 'a')); Expected = $null }
    ) {
        $list = foreach ($one in $Items) { New-Saving @one }
        Get-SavingTotal -Context $context -Items $list | Should -Be $Expected
    }
    It 'sorts by saving, risk and effort. Not known comes later, and no direct saving comes last' {
        $list = @(
            New-Saving 0 -Id 'none'
            New-Saving $null -Risk High -Id 'a risk, unknown'
            New-Saving $null -Id 'unknown'
            New-Saving 90 -Risk High -Effort High -Id 'large but hard'
            New-Saving 50 -Risk Medium -Id 'medium'
            New-Saving 30 -Id 'small but easy'
        )
        (Get-RankedItem -Items $list).Id | Should -Be 'small but easy', 'medium', 'large but hard', 'unknown', 'a risk, unknown', 'none'
    }
    It 'sorts an empty list' { Get-RankedItem -Items @() | Should -BeNullOrEmpty }
}

Describe 'Licences that can be given back' {
    It '<Case>: <Expected>' -ForEach @(
        @{ Case = 'adds up without counting one twice'; Bought = 13; Assigned = 9; Spare = 2; Blocked = 2; Duplicate = 1; Inactive = 3; Expected = 2, 2, 1, 3 }
        @{ Case = 'fills the reserve first'; Bought = 100; Assigned = 98; Spare = 5; Blocked = 4; Duplicate = 0; Inactive = 2; Expected = 0, 1, 0, 2 }
        @{ Case = 'gives nothing back with more assigned than bought'; Bought = 5; Assigned = 7; Spare = 0; Blocked = 1; Duplicate = 1; Inactive = 0; Expected = 0, 0, 0, 0 }
    ) {
        $product = [pscustomobject]@{ Sku = 'SPE_E3'; Bought = $Bought; Assigned = $Assigned; Spare = $Spare; Blocked = $Blocked; Duplicate = $Duplicate; Inactive = $Inactive }
        $context = New-CostTestContext
        $cut = foreach ($reason in 'Unassigned', 'Blocked', 'Duplicate', 'Inactive') { Get-LicenceCut -Context $context -Product $product -Reason $reason }
        $cut | Should -Be $Expected
    }
    It 'counts nothing for a reason that a person refused' {
        $product = [pscustomobject]@{ Sku = 'SPE_E3'; Bought = 13; Assigned = 9; Spare = 2; Blocked = 2; Duplicate = 0; Inactive = 0 }
        $context = New-CostTestContext -Decisions @{ Id = 'licence-unassigned:SPE_E3'; State = 'NoAction'; Quantity = 2; ReviewAfter = [datetime]'2027-07-01' }
        Get-LicenceCut -Context $context -Product $product -Reason Unassigned | Should -Be 0
        Get-LicenceCut -Context $context -Product $product -Reason Blocked | Should -Be 2
    }
}

Describe 'Products included in another one' {
    BeforeAll { $pairs = (Import-PowerShellDataFile "$PSScriptRoot/../included-licences.psd1").Included }
    It 'finds <Small> in <Large>: <Expected>' -ForEach @(
        @{ Small = 'EXCHANGESTANDARD'; Large = 'STANDARDPACK'; Expected = $true }
        @{ Small = 'EXCHANGESTANDARD'; Large = 'SPE_E5'; Expected = $true }
        @{ Small = 'SPE_E5'; Large = 'EXCHANGESTANDARD'; Expected = $false }
        @{ Small = 'UNKNOWN'; Large = 'SPE_E5'; Expected = $false }
    ) {
        Test-IncludedLicence -Pairs $pairs -Small $Small -Large $Large | Should -Be $Expected
    }
    It 'has no loop: two products never remove each other' {
        foreach ($name in $pairs.Keys) { Test-IncludedLicence -Pairs $pairs -Small $name -Large $name | Should -BeFalse -Because $name }
    }
}

Describe 'Real saving' {
    It 'of a deleted disk: <Case>' -ForEach @(
        @{ Case = 'the cost before'; To = '2026-12-14'; Date = '2026-12-14'; Amount = 300; Text = '300.00 CAD' }
        @{ Case = 'zero, when it still costs the same'; To = $null; Date = '2026-12-14'; Amount = 0; Text = '0.00 CAD' }
        @{ Case = 'too early in the first days'; To = '2027-01-11'; Date = '2027-01-11'; Amount = $null; Text = 'too early: 7 complete days are needed' }
    ) {
        $context = New-CostTestContext -Alone -Costs (New-Line 10 $null $To), (New-Line 1 $null $null @{ id = "$group/other" })
        $context.Resources['/decisions'] = @()
        $answer = Get-MeasuredSaving -Context $context -Decision ([pscustomobject]@{ Id = 'disk:rg-test/disk-test'; Date = [datetime]$Date; Before = 300 })
        $answer.Amount | Should -Be $Amount
        $answer.Text | Should -Be $Text
    }
    It 'of licences: <Case>' -ForEach @(
        @{ Case = 'proven by the number bought'; Before = 13; Amount = 100.2; Text = '100.20 CAD' }
        @{ Case = 'not given when another change moved the number'; Before = 12; Amount = $null; Text = 'cannot be separated from other changes (expected: 2 fewer, counted: 1 fewer)' }
    ) {
        # The sample data holds 11 licences now.
        $context = New-CostTestContext -Decisions @{ Id = 'licence-unassigned:SPE_E3'; State = 'Done'; Fewer = 2; Before = $Before }
        $answer = Get-MeasuredSaving -Context $context -Decision $context.Resources['/decisions'][0]
        $answer.Amount | Should -Be $Amount
        $answer.Text | Should -Be $Text
    }
    It 'is not known without the value from before' {
        $answer = Get-MeasuredSaving -Context (New-CostTestContext) -Decision ([pscustomobject]@{ Id = 'disk:rg/a'; Date = [datetime]'2026-12-01'; Before = $null })
        $answer.Amount | Should -BeNullOrEmpty
    }
}

Describe 'Amounts as text' {
    It 'shows <Amount> in <Language> as "<Expected>"' -ForEach @(
        @{ Amount = 1234.5; Language = 'en'; Expected = '1,234.50 CAD' }
        @{ Amount = 1234.5; Language = 'fr'; Expected = '1 234,50 CAD' }
    ) {
        Format-Money -Context (New-CostTestContext -Language $Language) -Amount $Amount -Currency CAD | Should -Be $Expected
    }
    It 'writes a decision with a dot, also in French' {
        ConvertTo-DecisionLine ([ordered]@{ Id = "disk:a/it's"; Saving = 78.5; Quantity = 1; Before = $null }) | Should -Be "@{ Id = 'disk:a/it''s'; Saving = 78.50; Quantity = 1 }"
    }
}
