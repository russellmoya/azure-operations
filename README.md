# azure-operations

Azure and Microsoft 365 automations, one folder per task.

| Folder | Task | State |
|---|---|---|
| [01-daily-health](01-daily-health/) | Morning health report, read-only | Ready |
| [02-employee-lifecycle](02-employee-lifecycle/) | Arrivals and departures | Planned |
| [03-restore-tests](03-restore-tests/) | Prove that backups can be restored | Planned |
| [04-security-alerts](04-security-alerts/) | Sort and follow security alerts | Planned |
| [05-configuration-drift](05-configuration-drift/) | Find changes made outside the code | Planned |
| [06-costs-and-licences](06-costs-and-licences/) | Costs and unused licences | Planned |

Shared functions are in [shared](shared/). Setup and design notes are in [docs](docs/).

## Try it in one minute

You need PowerShell 7.4 or later. No Azure account, no sign-in.

```powershell
./01-daily-health/Start-DailyHealth.ps1 -Demo Problems
```

## Run the tests

```powershell
Install-PSResource Pester, PSScriptAnalyzer -Scope CurrentUser
Import-Module Pester -MinimumVersion 5.0
Invoke-Pester ./shared/tests, ./01-daily-health/tests
Invoke-ScriptAnalyzer . -Recurse -Settings ./PSScriptAnalyzerSettings.psd1
```

Every pull request runs the tests, the style check and a secret search on GitHub.
These never connect to Azure.
