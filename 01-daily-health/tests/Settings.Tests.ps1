BeforeDiscovery {
    $checkNames = Get-ChildItem "$PSScriptRoot/../checks/*.ps1" | ForEach-Object BaseName
}

BeforeAll {
    Import-Module "$PSScriptRoot/../../shared/Shared.psd1"
    # A person changes the values of settings.psd1, so no test may depend on them.
    # Everything that needs known values uses the settings of the demo.
    $real = "$PSScriptRoot/../settings.psd1"
    $demo = Get-Content "$PSScriptRoot/../demo/settings.psd1" -Raw

    function Test-Setting($Path) {
        try { $null = Import-Setting -Path $Path -ChecksFolder "$PSScriptRoot/../checks"; 'valid' }
        catch { $_.Exception.Message }
    }
    function Test-Change($From, $To) {
        $demo.Contains($From) | Should -BeTrue -Because "the demo settings must hold: $From"
        Set-Content "$TestDrive/settings.psd1" $demo.Replace($From, $To)
        Test-Setting "$TestDrive/settings.psd1"
    }
}

Describe 'settings.psd1' {
    It 'is valid' { Test-Setting $real | Should -Be 'valid' }
    It 'holds no person and no secret' {
        $text = Get-Content $real -Raw
        $text | Should -Not -Match '[\w.]+@[\w-]+\.\w+'
        $text | Should -Not -Match '(?i)(password|clientsecret|accesstoken)\s*='
    }
}

Describe 'Import-Setting' {
    It 'accepts an empty <Case>: only the checks that need it will stop' -ForEach @(
        @{ Case = 'subscription'; From = "'00000000-0000-0000-0000-000000000000'"; To = "''" }
        @{ Case = 'list of groups'; From = "@('rg-demo-web', 'rg-demo-data')"; To = '@()' }
        @{ Case = 'Azure DevOps project'; From = "OrganizationUrl = 'https://dev.azure.com/demo'; Project = 'demo'"; To = "OrganizationUrl = ''; Project = ''" }
    ) {
        Test-Change $From $To | Should -Be 'valid'
    }
    It 'refuses <Case>' -ForEach @(
        @{ Case = 'an unknown language'; From = "= 'en'"; To = "= 'de'"; Message = 'Language' }
        @{ Case = 'an unknown time zone'; From = 'America/Toronto'''; To = 'America/Nowhere'''; Message = 'TimeZone' }
        @{ Case = 'a missing part'; From = 'Regions        ='; To = 'Region         ='; Message = 'Regions is missing' }
        @{ Case = 'a subscription that is not a number'; From = "'00000000-0000-0000-0000-000000000000'"; To = "'my-subscription'"; Message = 'SubscriptionId is not valid' }
        @{ Case = 'an organisation without its full address'; From = "'https://dev.azure.com/demo'"; To = "'demo'"; Message = 'OrganizationUrl must be a full address' }
        @{ Case = 'a limit that is not a number'; From = 'AppMaxSeconds          = 3'; To = "AppMaxSeconds          = 'x'"; Message = 'AppMaxSeconds' }
        @{ Case = 'an address with a key'; From = "'https://shop.example.com/'"; To = "'https://shop.example.com/?code=abc'"; Message = 'can hide a secret' }
        @{ Case = 'an address with a password'; From = "'https://shop.example.com/'"; To = "'https://user:abc@shop.example.com/'"; Message = 'can hide a secret' }
        @{ Case = 'an address that is not complete'; From = "'https://shop.example.com/'"; To = "'shop.example.com'"; Message = 'full Address' }
        @{ Case = 'a check that is forgotten'; From = "@{ Name = 'Backups'; Enabled = `$true }"; To = ''; Message = 'Backups is not in the settings' }
        @{ Case = 'a check that does not exist'; From = "Name = 'Backups'"; To = "Name = 'Backup'"; Message = 'Backup has no file' }
        @{ Case = 'two apps with one name'; From = "Name = 'Booking API'"; To = "Name = 'Shop'"; Message = 'Shop is used twice' }
        @{ Case = 'all checks off'; From = 'Enabled = $true'; To = 'Enabled = $false'; Message = 'All checks are off' }
    ) {
        Test-Change $From $To | Should -Match $Message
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
    It 'returns nothing when it is off' {
        & $script -Context (New-TestContext) -Results @(1) | Should -BeNullOrEmpty
    }
    It 'only says that nothing is connected when it is on' {
        & $script -Context (New-TestContext -Settings @{ AiSummary = $true }) -Results @(1) 6>$null | Should -Match 'no service is connected'
    }
}
