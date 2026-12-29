# Settings of the demo mode only. Everything here is invented.
@{
    Language       = 'en'
    TimeZone       = 'America/Toronto'
    SubscriptionId = '00000000-0000-0000-0000-000000000000'
    ProjectTag     = 'project'
    Azure          = @{
        Currency       = 'CAD'
        Budget         = 1500
        ProjectBudgets = @{ shop = 850; booking = 120; files = 210 }
        PlanPrices     = @(
            @{ Size = 'B1'; System = 'Linux'; Region = 'canadacentral'; Price = 28.50; Date = '2027-01-05' }
        )
    }
    Microsoft365   = @{
        Currency         = 'CAD'
        ExceptionGroupId = 'cccccccc-0000-0000-0000-000000000001'
        Licences         = @(
            @{ Sku = 'SPE_E3'; Name = 'Microsoft 365 E3'; Price = 50.10; Date = '2026-11-02'; Spare = 2 }
            @{ Sku = 'EXCHANGESTANDARD'; Name = 'Exchange Online Plan 1'; Price = 5.50; Date = '2026-11-02' }
            @{ Sku = 'FLOW_FREE'; Name = 'Power Automate Free'; Price = 0; Date = '2026-11-02' }
        )
    }
    Limits         = @{
        CostDelayDays    = 3
        IncreasePercent  = 30
        IncreaseAmount   = 25
        PlanPeakPercent  = 40
        DetachedDays     = 14
        InactiveDays     = 60
        LongInactiveDays = 90
        PriceMaxAgeDays  = 365
    }
    Checks         = @(
        @{ Name = 'AzureCosts'; Enabled = $true }
        @{ Name = 'AppServicePlans'; Enabled = $true }
        @{ Name = 'UnattachedResources'; Enabled = $true }
        @{ Name = 'MissingTags'; Enabled = $true }
        @{ Name = 'Licences'; Enabled = $true }
        @{ Name = 'InactiveAccounts'; Enabled = $true }
    )
}
