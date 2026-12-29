BeforeAll {
    Import-Module "$PSScriptRoot/../../shared/Shared.psd1"
    Import-Module "$PSScriptRoot/../functions/SecurityAlerts.psm1"
    $original = Get-Content "$PSScriptRoot/../settings.psd1" -Raw

    function Test-Change($From, $To, [switch] $NoExample) {
        # Changes one value of the real file, so that a renamed setting is noticed.
        $original.Contains($From) | Should -BeTrue
        Set-Content "$TestDrive/settings.psd1" $original.Replace($From, $To)
        try { $null = Import-AlertSetting -Path "$TestDrive/settings.psd1" -AllowExample:(-not $NoExample); 'valid' }
        catch { $_.Exception.Message }
    }
}

Describe 'Settings' {
    It 'the file is valid' { Test-Change 'en' 'en' | Should -Be 'valid' }
    It 'the example workspace is refused for a real run, unless Sentinel is off' {
        Test-Change 'en' 'en' -NoExample | Should -Match 'still has the example value'
        Test-Change "'Sentinel'; Enabled = `$true" "'Sentinel'; Enabled = `$false" -NoExample | Should -Be 'valid'
    }
    It 'refuses <Case>' -ForEach @(
        @{ Case = 'an unknown language'; From = "= 'en'"; To = "= 'de'"; Message = 'Language' }
        @{ Case = 'an unknown time zone'; From = "'America/Toronto'"; To = "'America/Nowhere'"; Message = 'TimeZone' }
        @{ Case = 'a missing part'; From = 'SharedAddresses   ='; To = 'SharedAddress     ='; Message = 'SharedAddresses is missing' }
        @{ Case = 'a limit that is not a number'; From = 'MaxUsers    = 50'; To = "MaxUsers    = 'x'"; Message = 'MaxUsers' }
        @{ Case = 'a name as a sensitive account'; From = 'SensitiveAccounts = @()'; To = "SensitiveAccounts = @('jane@example.com')"; Message = 'only Entra object numbers' }
        @{ Case = 'a shared address that matches everything'; From = 'SharedAddresses   = @()'; To = "SharedAddresses   = @('*')"; Message = 'SharedAddresses' }
        @{ Case = 'a source that is forgotten'; From = "@{ Name = 'Roles'; Enabled = `$true }"; To = ''; Message = 'Roles is not in the settings' }
        @{ Case = 'a source that does not exist'; From = "Name = 'Changes'"; To = "Name = 'Change'"; Message = 'Change does not exist' }
        @{ Case = 'both alert sources off'; From = 'Enabled = $true'; To = 'Enabled = $false'; Message = 'would prove nothing' }
    ) { Test-Change $From $To | Should -Match $Message }
    It 'does not repeat a name in its message' {
        Test-Change 'SensitiveAccounts = @()' "SensitiveAccounts = @('jane@example.com')" | Should -Not -Match 'jane'
    }
    It 'holds no person and no secret' {
        $original | Should -Not -Match '[\w.]+@[\w-]+\.\w+'
        $original | Should -Not -Match '(?i)(password|clientsecret|accesstoken)\s*='
    }
}

Describe 'Rules' {
    BeforeAll { $rules = Import-PowerShellDataFile "$PSScriptRoot/../rules.psd1" }
    It 'the lowering rule can never take a high alert below "to look at"' {
        $rules.Severity.High + $rules.Lower.Points | Should -BeGreaterOrEqual $rules.Levels.Attention
        $rules.Raise.Points | ForEach-Object { $_ | Should -BeGreaterThan 0 }
    }
    It 'the list of known words holds none of the fictional names' {
        $words = $rules.KnownWords -split '\s+'
        foreach ($name in 'maya', 'leo', 'nora', 'omar', 'ines', 'paul', 'rosa', 'hugo', 'lena', 'theo', 'zoe', 'adam', 'sample', 'jane', 'doe') { $words | Should -Not -Contain $name }
    }
}

Describe 'Texts' {
    BeforeAll {
        $en = Import-PowerShellDataFile "$PSScriptRoot/../text/en.psd1"
        $fr = Import-PowerShellDataFile "$PSScriptRoot/../text/fr.psd1"
        $rules = Import-PowerShellDataFile "$PSScriptRoot/../rules.psd1"
        function Get-Place($Text) { @([regex]::Matches($Text, '\{\d\}').Value | Sort-Object -Unique) -join ' ' }
    }
    It 'exist in both languages, with the same values' {
        $fr.Keys | Sort-Object | Should -Be ($en.Keys | Sort-Object)
        foreach ($key in $en.Keys) { Get-Place $fr[$key] | Should -Be (Get-Place $en[$key]) -Because $key }
    }
    It 'are really translated' {
        $en.Keys | Where-Object { $en[$_] -eq $fr[$_] -and $en[$_] -match '[a-z]{4}' } | Should -BeNullOrEmpty
    }
    It 'cover every rule, kind, change and reason' {
        foreach ($name in $rules.Raise.Name + $rules.Lower.Name) { $en.Keys | Should -Contain "Rule.$name" }
        foreach ($name in $rules.Severity.Keys) { $en.Keys | Should -Contain "Rule.Severity.$name"; $en.Keys | Should -Contain "Severity.$name" }
        foreach ($kind in @($rules.Categories.Values) + @($rules.Products.Values.Kind) + 'Other' | Sort-Object -Unique) {
            foreach ($part in 'Title', 'Summary', 'Check', 'Action', 'IfActing', 'IfIgnoring') { $en.Keys | Should -Contain "Kind.$kind.$part" }
        }
        foreach ($kind in $rules.Changes.Kind) { $en.Keys | Should -Contain "ChangeKind.$kind" }
        foreach ($reason in (Get-Command Stop-Check).Parameters.Reason.Attributes.ValidValues + 'Unknown') { $en.Keys | Should -Contain "Reason.$reason"; $en.Keys | Should -Contain "Fix.$reason" }
    }
}
