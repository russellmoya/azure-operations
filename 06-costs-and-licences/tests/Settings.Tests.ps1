BeforeDiscovery {
    $checkNames = Get-ChildItem "$PSScriptRoot/../checks/*.ps1" | ForEach-Object BaseName
}

BeforeAll {
    Import-Module "$PSScriptRoot/../../shared/Shared.psd1"
    Import-Module "$PSScriptRoot/../functions/Costs.psd1"
    # A person changes the values of settings.psd1 and follow-up.psd1, so no test may depend on them.
    $demo = Get-Content "$PSScriptRoot/../demo/settings.psd1" -Raw

    function Test-Setting($Path) {
        try { $null = Import-CostSetting -Path $Path -ChecksFolder "$PSScriptRoot/../checks"; 'valid' }
        catch { $_.Exception.Message }
    }
    function Test-Change($From, $To) {
        $demo.Contains($From) | Should -BeTrue -Because "the demo settings must hold: $From"
        Set-Content "$TestDrive/settings.psd1" $demo.Replace($From, $To)
        Test-Setting "$TestDrive/settings.psd1"
    }
    function Test-Decision($Line) {
        Set-Content "$TestDrive/follow-up.psd1" "@{ Decisions = @(`n$Line`n) }"
        try { $null = Import-FollowUp -Path "$TestDrive/follow-up.psd1"; 'valid' }
        catch { $_.Exception.Message }
    }
}

Describe 'settings.psd1' {
    It 'is valid' { Test-Setting "$PSScriptRoot/../settings.psd1" | Should -Be 'valid' }
    It 'gives an example in its comments that works' {
        $text = Get-Content "$PSScriptRoot/../settings.psd1" -Raw
        $price = [regex]::Match($text, "# (@\{ Size = .*\})").Groups[1].Value
        $licence = [regex]::Match($text, "# (@\{ Sku = .*\})").Groups[1].Value
        Test-Change "@{ Size = 'B1'; System = 'Linux'; Region = 'canadacentral'; Price = 28.50; Date = '2027-01-05' }" $price | Should -Be 'valid'
        Test-Change "@{ Sku = 'SPE_E3'; Name = 'Microsoft 365 E3'; Price = 50.10; Date = '2026-11-02'; Spare = 2 }" $licence | Should -Be 'valid'
    }
    It '<_> holds no person and no secret' -ForEach 'settings.psd1', 'follow-up.psd1' {
        $text = Get-Content "$PSScriptRoot/../$_" -Raw
        $text | Should -Not -Match '[\w.]+@[\w-]+\.\w+'
        $text | Should -Not -Match '(?i)(password|clientsecret|accesstoken)\s*='
    }
}

Describe 'Import-CostSetting' {
    It 'accepts an empty <Case>' -ForEach @(
        @{ Case = 'subscription: only the checks that need it will stop'; From = "'00000000-0000-0000-0000-000000000000'"; To = "''" }
        @{ Case = 'budget'; From = '= 1500'; To = '= 0' }
        @{ Case = 'group of exceptions'; From = "'cccccccc-0000-0000-0000-000000000001'"; To = "''" }
    ) {
        Test-Change $From $To | Should -Be 'valid'
    }
    It 'refuses <Case>' -ForEach @(
        @{ Case = 'an unknown language'; From = "= 'en'"; To = "= 'de'"; Message = 'Language' }
        @{ Case = 'an unknown time zone'; From = "America/Toronto'"; To = "America/Nowhere'"; Message = 'TimeZone' }
        @{ Case = 'a missing part'; From = 'ProjectBudgets ='; To = 'ProjectBudget ='; Message = 'Azure.ProjectBudgets is missing' }
        @{ Case = 'a subscription that is not an identifier'; From = "'00000000-0000-0000-0000-000000000000'"; To = "'my-subscription'"; Message = 'SubscriptionId is not valid' }
        @{ Case = 'the name of a group in place of its identifier'; From = "'cccccccc-0000-0000-0000-000000000001'"; To = "'my-group'"; Message = 'ExceptionGroupId is not valid' }
        @{ Case = 'a price as text'; From = 'Price = 50.10'; To = "Price = '50,10'"; Message = 'price of the licence SPE_E3 must be a positive number' }
        @{ Case = 'a price without its date'; From = "Price = 50.10; Date = '2026-11-02'"; To = 'Price = 50.10'; Message = 'price of SPE_E3 needs a Date' }
        @{ Case = 'a price without a currency'; From = "Currency         = 'CAD'"; To = "Currency         = ''"; Message = 'Microsoft365.Currency must be a code' }
        @{ Case = 'a budget without a currency'; From = "Currency       = 'CAD'"; To = "Currency       = ''"; Message = 'Azure.Currency must be a code' }
        @{ Case = 'the same licence twice'; From = "'EXCHANGESTANDARD'"; To = "'SPE_E3'"; Message = 'SPE_E3 is there twice' }
        @{ Case = 'a check that is forgotten'; From = "@{ Name = 'MissingTags'; Enabled = `$true }"; To = ''; Message = 'MissingTags is not in the settings' }
        @{ Case = 'a check that does not exist'; From = "Name = 'MissingTags'"; To = "Name = 'MissingTag'"; Message = 'MissingTag has no file' }
        @{ Case = 'all checks off'; From = 'Enabled = $true'; To = 'Enabled = $false'; Message = 'All checks are off' }
    ) {
        Test-Change $From $To | Should -Match $Message
    }
}

Describe 'Import-FollowUp' {
    It 'follow-up.psd1 is valid, and so is the example in its comments' {
        { Import-FollowUp -Path "$PSScriptRoot/../follow-up.psd1" } | Should -Not -Throw
        Test-Decision ([regex]::Match((Get-Content "$PSScriptRoot/../follow-up.psd1" -Raw), '# Example: (@\{.*\})').Groups[1].Value) | Should -Be 'valid'
    }
    It 'refuses <Case>' -ForEach @(
        @{ Case = 'an unknown Id'; Line = "@{ Id = 'server:a'; State = 'Done'; Date = '2027-01-05' }"; Message = 'is not known' }
        @{ Case = 'an unknown state'; Line = "@{ Id = 'disk:rg/a'; State = 'Finished'; Date = '2027-01-05' }"; Message = 'needs a State' }
        @{ Case = 'a line without a date'; Line = "@{ Id = 'disk:rg/a'; State = 'Done' }"; Message = 'needs a Date' }
        @{ Case = 'a refusal without an end'; Line = "@{ Id = 'disk:rg/a'; State = 'NoAction'; Date = '2027-01-05' }"; Message = 'needs a ReviewAfter' }
        @{ Case = 'a confirmed line without its real saving'; Line = "@{ Id = 'disk:rg/a'; State = 'Confirmed'; Date = '2027-01-05' }"; Message = 'Real is missing' }
        @{ Case = 'an amount as text'; Line = "@{ Id = 'disk:rg/a'; State = 'Done'; Date = '2027-01-05'; Before = '78 CAD' }"; Message = 'Before of disk:rg/a must be a number' }
        @{ Case = 'two open lines for one recommendation'; Line = "@{ Id = 'disk:rg/a'; State = 'Done'; Date = '2027-01-05' }`n@{ Id = 'disk:rg/a'; State = 'Accepted'; Date = '2027-01-05' }"; Message = 'has two open lines' }
    ) {
        Test-Decision $Line | Should -Match $Message
    }
    It 'refuses an email address, and does not repeat it' {
        $answer = Test-Decision "@{ Id = 'licence-blocked:jane.doe@example.com'; State = 'Done'; Date = '2027-01-05' }"
        $answer | Should -Match 'is not known'
        $answer | Should -Not -Match 'example\.com'
    }
}

Describe 'Texts' {
    BeforeAll {
        $en = Import-PowerShellDataFile "$PSScriptRoot/../text/en.psd1"
        $fr = Import-PowerShellDataFile "$PSScriptRoot/../text/fr.psd1"
        function Get-Place($Text) { @([regex]::Matches($Text, '\{\d\}').Value | Sort-Object -Unique) -join ' ' }
    }
    It 'exist in both languages, with the same values' {
        $fr.Keys | Sort-Object | Should -Be ($en.Keys | Sort-Object)
        foreach ($key in $en.Keys) { Get-Place $fr[$key] | Should -Be (Get-Place $en[$key]) -Because $key }
    }
    It 'are really translated' {
        $same = $en.Keys | Where-Object { $en[$_] -eq $fr[$_] -and $en[$_] -match '[a-z]{4}' }
        # The same word in both languages.
        $same | Should -Be 'Level.Attention'
    }
    It 'name the check <_>' -ForEach $checkNames { $en.Keys | Should -Contain "Check.$_" }
    It 'explain every reason for a check that cannot run' {
        $reasons = (Get-Command Stop-Check).Parameters.Reason.Attributes.ValidValues + 'Unknown'
        foreach ($reason in $reasons) { $en.Keys | Should -Contain "Reason.$reason"; $en.Keys | Should -Contain "Fix.$reason" }
    }
}

Describe 'README.md' {
    It 'says what <_> finds, and which permission it needs' -ForEach $checkNames {
        $name = (Import-PowerShellDataFile "$PSScriptRoot/../text/en.psd1")["Check.$_"]
        [regex]::Matches((Get-Content "$PSScriptRoot/../README.md" -Raw), "(?m)^\| $name \|").Count | Should -Be 2
    }
    It 'the interview demo gives the amounts of the sample report' {
        $demo = ((Get-Content "$PSScriptRoot/../README.md" -Raw) -split '## Interview demo')[1]
        $report = Get-Content "$PSScriptRoot/../demo/savings/expected.en.md" -Raw
        $amounts = [regex]::Matches($demo, '[\d,]+\.\d\d CAD').Value
        $amounts.Count | Should -BeGreaterThan 3
        foreach ($amount in $amounts) { $report.Contains($amount) | Should -BeTrue -Because $amount }
    }
    It 'gives the limits of settings.psd1' {
        $readme = Get-Content "$PSScriptRoot/../README.md" -Raw
        $limits = (Import-PowerShellDataFile "$PSScriptRoot/../demo/settings.psd1").Limits
        foreach ($text in "under $($limits.PlanPeakPercent) %", "for $($limits.DetachedDays) days", "$($limits.IncreasePercent) % and $($limits.IncreaseAmount) CAD", "the last $($limits.CostDelayDays) days", "$($limits.InactiveDays) to $($limits.LongInactiveDays - 1) days") { $readme | Should -Match $text }
    }
}
