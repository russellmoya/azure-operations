# Settings of the demo mode only. Everything here is invented.
@{
    Language      = 'en'
    TimeZone      = 'America/Toronto'
    Domain        = 'demo.example'
    UsageLocation = 'CA'
    Subscriptions = @('00000000-0000-0000-0000-000000000000')
    PassVault     = 'kv-demo-passes'
    PassStart     = '08:00'
    PassMinutes   = 480
    Departments   = @{
        'Sales'   = @{ Group = 'lab-sales'; Licence = 'lab-licence-standard'; Access = @('lab-app-crm') }
        'Finance' = @{ Group = 'lab-finance'; Licence = 'lab-licence-standard'; Access = @('lab-app-accounting') }
        'Support' = @{ Group = 'lab-support'; Licence = 'lab-licence-standard'; Access = @('lab-app-crm', 'lab-app-tickets') }
        'IT'      = @{ Group = 'lab-it'; Licence = 'lab-licence-premium'; Access = @('lab-app-tickets') }
    }
}
