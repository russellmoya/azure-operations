# The only settings file of the costs and licences report. No secret and no person goes here.
#
# Complete SubscriptionId first. Without a budget or a price, the report still runs and says what it does not know.
@{
    # Language of the report: 'en' or 'fr'
    Language       = 'en'

    # Time zone of the dates in the report. Montreal uses America/Toronto.
    TimeZone       = 'America/Toronto'

    # Example: '11111111-2222-3333-4444-555555555555'
    SubscriptionId = ''

    # Azure tag that holds the name of the project, on the resource or on its resource group
    ProjectTag     = 'project'

    Azure          = @{
        # Currency of your Azure bill, such as 'CAD'. Needed with a budget or a price.
        Currency       = ''

        # Budgets per month. 0 = no budget. One line per project, such as: shop = 450
        Budget         = 0
        ProjectBudgets = @{}

        # Price per month of a smaller App Service plan, to know the saving of a plan with one instance. Example:
        # @{ Size = 'P0v3'; System = 'Linux'; Region = 'canadacentral'; Price = 93.00; Date = '2027-01-05' }
        PlanPrices     = @()
    }

    Microsoft365   = @{
        # Currency of the prices below, such as 'CAD'
        Currency         = ''

        # Object ID of one Entra group. Its members are left out of the licence checks: shared accounts, people on
        # leave. Give the group a neutral name: it must not say why a person is in it. Empty = no exception.
        ExceptionGroupId = ''

        # One line per product, with the price of one licence per month and the date of this price. 0 = free, left out.
        # Spare = licences that you keep for new people. Example:
        # @{ Sku = 'SPE_E3'; Name = 'Microsoft 365 E3'; Price = 50.10; Date = '2026-11-02'; Spare = 2 }
        Licences         = @()
    }

    Limits         = @{
        CostDelayDays    = 3     # Azure costs arrive up to 72 hours late
        IncreasePercent  = 30    # unusual increase: 7 days cost this much more than usual,
        IncreaseAmount   = 25    # and at least this amount more
        PlanPeakPercent  = 40    # a plan is too large if its busiest hour stays under this
        DetachedDays     = 14    # a disk detached more recently is left alone
        InactiveDays     = 60
        LongInactiveDays = 90
        PriceMaxAgeDays  = 365   # the report asks to check an older price
    }

    # Turn a check off with $false. The report then says so.
    Checks         = @(
        @{ Name = 'AzureCosts'; Enabled = $true }
        @{ Name = 'AppServicePlans'; Enabled = $true }
        @{ Name = 'UnattachedResources'; Enabled = $true }
        @{ Name = 'MissingTags'; Enabled = $true }
        @{ Name = 'Licences'; Enabled = $true }
        # Needs Microsoft Entra ID P1 or P2. Without it, turn this check off.
        @{ Name = 'InactiveAccounts'; Enabled = $true }
    )
}
