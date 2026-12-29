BeforeDiscovery {
    $checkNames = Get-ChildItem "$PSScriptRoot/../checks/*.ps1" | ForEach-Object BaseName
}

BeforeAll {
    Import-Module "$PSScriptRoot/../../shared/Shared.psd1"
    $checks = "$PSScriptRoot/../checks"
    $original = Get-Content "$PSScriptRoot/../settings.psd1" -Raw

    function Test-Change($From, $To, [switch] $NoExample) {
        # Changes one value of the real file, so that a renamed setting is noticed.
        $From | Should -BeIn @($original | Select-String -Pattern $From -SimpleMatch | ForEach-Object { $From })
        Set-Content "$TestDrive/settings.psd1" $original.Replace($From, $To)
        try { $null = Import-Setting -Path "$TestDrive/settings.psd1" -ChecksFolder $checks -AllowExample:(-not $NoExample); 'valid' }
        catch { $_.Exception.Message }
    }
}

Describe 'Settings' {
    It 'the file is valid' { Test-Change 'x' 'x' | Should -Be 'valid' }
    It 'the example subscription is refused for a real run' {
        Test-Change 'x' 'x' -NoExample | Should -Match 'SubscriptionId still has the example value'
    }
    It 'refuses <Case>' -ForEach @(
        @{ Case = 'an unknown language'; From = "= 'en'"; To = "= 'de'"; Message = 'Language' }
        @{ Case = 'an unknown time zone'; From = 'America/Toronto'''; To = 'America/Nowhere'''; Message = 'TimeZone' }
        @{ Case = 'a missing part'; From = 'Regions        ='; To = 'Region         ='; Message = 'Regions is missing' }
        @{ Case = 'a limit that is not a number'; From = 'AppMaxSeconds          = 3 '; To = "AppMaxSeconds          = 'x' "; Message = 'AppMaxSeconds' }
        @{ Case = 'an address with a key'; From = "'https://www.example.com/'"; To = "'https://www.example.com/?code=abc'"; Message = 'can hide a secret' }
        @{ Case = 'an address with a password'; From = "'https://www.example.com/'"; To = "'https://user:abc@www.example.com/'"; Message = 'can hide a secret' }
        @{ Case = 'an address that is not complete'; From = "'https://www.example.com/'"; To = "'www.example.com'"; Message = 'full Address' }
        @{ Case = 'a check that is forgotten'; From = "@{ Name = 'Backups'; Enabled = `$true }"; To = ''; Message = 'Backups is not in the settings' }
        @{ Case = 'a check that does not exist'; From = "Name = 'Backups'"; To = "Name = 'Backup'"; Message = 'Backup has no file' }
        @{ Case = 'two apps with one name'; From = "        # @{ Name = 'Example API'"; To = "        @{ Name = 'Example site'"; Message = 'Example site is used twice' }
        @{ Case = 'all checks off'; From = 'Enabled = $true'; To = 'Enabled = $false'; Message = 'All checks are off' }
    ) {
        Test-Change $From $To | Should -Match $Message
    }
    It 'holds no person and no secret' {
        $original | Should -Not -Match '[\w.]+@[\w-]+\.\w+'
        $original | Should -Not -Match '(?i)(password|clientsecret|accesstoken)\s*='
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
        # The same word in both languages, or a text made of values only.
        $same | Sort-Object | Should -Be @('Kind.Secret', 'Level.Attention', 'Level.Information')
    }
    It 'name the check <_>' -ForEach $checkNames { $en.Keys | Should -Contain "Check.$_" }
    It 'explain every reason for a check that cannot run' {
        $reasons = (Get-Command Stop-Check).Parameters.Reason.Attributes.ValidValues + 'Unknown'
        foreach ($reason in $reasons) { $en.Keys | Should -Contain "Reason.$reason"; $en.Keys | Should -Contain "Fix.$reason" }
    }
}

Describe 'AI summary' {
    BeforeAll {
        . "$PSScriptRoot/../../shared/tests/helpers/New-TestContext.ps1"
        $script = "$PSScriptRoot/../summary/Add-AiSummary.ps1"
    }
    It 'is off by default and returns nothing' {
        $original | Should -Match 'AiSummary\s+= \$false'
        & $script -Context (New-TestContext) -Results @(1) | Should -BeNullOrEmpty
    }
    It 'only says that nothing is connected when it is on' {
        & $script -Context (New-TestContext -Settings @{ AiSummary = $true }) -Results @(1) 6>$null | Should -Match 'no service is connected'
    }
}
