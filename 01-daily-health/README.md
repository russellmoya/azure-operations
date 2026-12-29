# Daily health report

Every weekday morning, this task checks Azure, Azure DevOps and Microsoft 365, and writes
one short report. The first line gives the conclusion: "Everything is fine" or
"3 items need attention". It is read-only: it cannot create, change or delete anything.

- [Try it now](#try-it-now)
- [What it checks](#what-it-checks)
- [How it works](#how-it-works)
- [Use it with your own Azure](#use-it-with-your-own-azure)
- [Minimum permissions](#minimum-permissions)
- [Schedule, clock changes and email](#schedule-clock-changes-and-email)
- [Add a check](#add-a-check)
- [Interview demo, 2 minutes](#interview-demo-2-minutes)
- [Limits](#limits)

## Try it now

You need PowerShell 7.4 or later. No Azure account, no sign-in, no network.

```powershell
./01-daily-health/Start-DailyHealth.ps1 -Demo AllFine
./01-daily-health/Start-DailyHealth.ps1 -Demo Problems
./01-daily-health/Start-DailyHealth.ps1 -Demo CheckCannotRun
```

Add `-Language fr` for French. You can also read the reports here:
[all fine](demo/all-fine/expected.en.md), [problems](demo/problems/expected.en.md),
[a check that cannot run](demo/check-cannot-run/expected.en.md).

## What it checks

| Check | Critical | Attention | Information |
|---|---|---|---|
| Resource health | Not available | Reduced quality, or stopped by someone | State unknown, no health signal |
| App addresses | No answer or an error, twice | Slow, or unexpected answer, twice | Was sleeping, then answered |
| Azure Monitor alerts | Severity 0 or 1 | Severity 2 | Severity 3 or 4 |
| Azure service health | Active problem in your regions | Advice from Microsoft | Planned maintenance |
| Backups | Last backup failed | Last backup has a warning | Failed, then succeeded |
| Key Vault expiry dates | Expired, or 7 days left | 30 days left | No date, or expired long ago |
| Entra app credentials | Expired, or 7 days left | 30 days left | Expired, but replaced or old |
| Azure DevOps pipelines | | Last run failed | Failed, then succeeded |
| Microsoft 365 health | Interruption | Problem | Advice, or recovering |

A check that cannot run is **critical**, never green. The other checks continue.

## How it works

1. `Start-DailyHealth.ps1` reads [settings.psd1](settings.psd1) and gets the access tokens.
2. It runs each file of [checks/](checks/), one after the other. If one fails, it becomes a
   critical item.
3. It compares with the previous report: new, still open, solved. If a check could not run,
   its earlier items are "not verified", never "solved".
4. It writes two files in `output/`: `daily-health.md`, the report, and `state.json`, used
   for the next comparison.

Every network request goes through [one function](../shared/Private/Invoke-HttpGet.ps1)
that can only read (GET). A [test](tests/ReadOnly.Tests.ps1) reads all the code and fails if
any other command appears.

"Failed in the last 24 hours" goes back further if the check last ran earlier, so Monday
covers the weekend, and a day when the check could not run is not lost. A failure that is still open stays in the report until something
succeeds.

The report shows names of resources, apps and pipelines. It never shows who started a run,
who owns an app, or a branch name. Email addresses are hidden.

## Use it with your own Azure

1. Complete [settings.psd1](settings.psd1). It explains each value. While a value is empty, the
   checks that need it are critical.
2. Give the permissions below to your account or to the pipeline.
3. On your computer: sign in with `az login`, then run `./01-daily-health/Start-DailyHealth.ps1`.
4. In Azure DevOps: follow [the setup guide](../docs/setup-azure-devops.md).

To turn a check off, set `Enabled = $false` in the settings. The report then says so.

## Minimum permissions

| Check | Permission | Where |
|---|---|---|
| Resource health | Reader | Each chosen resource group |
| App addresses | None | |
| Azure Monitor alerts | `Microsoft.AlertsManagement/alerts/read` | Subscription, custom role |
| Azure service health | `Microsoft.ResourceHealth/events/read` | Subscription, custom role |
| Backups | Reader | Each chosen resource group |
| Key Vault expiry dates | Reader, and Key Vault Reader | Resource group, and each vault |
| Entra app credentials | Microsoft Graph `Application.Read.All` | Whole organisation, admin consent |
| Azure DevOps pipelines | View builds | The project. The token of the job is enough |
| Microsoft 365 health | Microsoft Graph `ServiceHealth.Read.All` | Whole organisation, admin consent |

- **Key Vault Reader** shows names and dates, not values. An older vault that uses "access
  policies" needs only the *List* permission for secrets and for certificates.
- **`Application.Read.All`** lets the report read every app registration. If that is too wide
  for you, turn off `EntraCredentials`.

## Schedule, clock changes and email

[pipeline.yml](pipeline.yml) runs every weekday at 10:10 UTC, and by hand.

| Period | Montreal | Time of the report |
|---|---|---|
| Winter | UTC-5 | 5:10 |
| Summer | UTC-4 | 6:10 |

Azure DevOps schedules use UTC and ignore clock changes. In March, the report starts to
arrive one hour later on your clock. In November, it goes back. It is always before 7:00,
so there is nothing to edit.

If there is a critical item, the run fails and Azure DevOps sends you an email. The report is
still on the page of the run, in the **Extensions** tab.

**No report does not mean that all is fine.** If Azure DevOps is down, there is no email.

## Add a check

1. Create `checks/MyCheck.ps1`. It returns one item per problem, or nothing if all is well:

   ```powershell
   [CmdletBinding()]
   param([Parameter(Mandatory)] [object] $Context)

   Assert-Setting -Context $Context -Name SubscriptionId
   $uri = "https://management.azure.com/subscriptions/$($Context.Settings.SubscriptionId)/resourceGroups?api-version=2021-04-01"
   foreach ($group in Invoke-ReadOnlyRequest -Context $Context -Service Azure -Uri $uri -All) {
       if ((Get-Field $group 'properties.provisioningState' -Required) -eq 'Succeeded') { continue }
       $item = @{ Level = 'Attention'; Id = "mycheck:$($group.name)"; Text = 'MyCheck.Problem'; Values = $group.name }
       New-ReportItem -Context $Context -Check 'MyCheck' -Link (Get-PortalLink $group.id) @item
   }
   ```

   Do not catch errors to hide them: an error becomes a critical item by itself.
2. Add four texts to `text/en.psd1` and `text/fr.psd1`: `Check.MyCheck`, `MyCheck.Problem.What`,
   `MyCheck.Problem.Impact` and `MyCheck.Problem.Action`. `{0}` is replaced by the first value.
3. Add `@{ Name = 'MyCheck'; Enabled = $true }` to `settings.psd1` and to `demo/settings.psd1`.
4. Add a sample answer to `demo/common.json`, then run `./01-daily-health/tests/Update-ExpectedReport.ps1`.
5. Add tests to `tests/Checks.Tests.ps1`: all fine, a problem, access refused.
6. Add its minimum permission to the table above.

The tests tell you if you forget a text or a setting.

## Interview demo, 2 minutes

Open a terminal in this repository. Everything works without a network.

| Time | Do | Say |
|---|---|---|
| 0:00 | `./01-daily-health/Start-DailyHealth.ps1 -Demo AllFine` | "Each morning before 7:00, I read one line. Today, everything is fine, and yesterday's failed pipeline is solved." |
| 0:20 | `./01-daily-health/Start-DailyHealth.ps1 -Demo Problems` | "Critical items come first. Each one says what, since when, the impact and what to do. New problems and known ones are separate. The booking app was only sleeping, so it is not an alarm." |
| 0:55 | `./01-daily-health/Start-DailyHealth.ps1 -Demo CheckCannotRun` | "The important case: a firewall blocks one check. The report does not say that all is fine. It says that it does not know, and yesterday's item is not called solved." |
| 1:20 | Add the line `Remove-AzResource` to `checks/Backups.ps1`, then run `Invoke-Pester ./01-daily-health/tests/ReadOnly.Tests.ps1` | "It is read-only, and a test proves it. With this line, the pull request turns red." |
| 1:45 | `git restore 01-daily-health/checks/Backups.ps1`, then show `pipeline.yml` | "It runs in Azure DevOps without any password, and with read permissions only. GitHub tests every change without access to Azure." |

## AI summary

Off by default, and connected to nothing. [summary/Add-AiSummary.ps1](summary/Add-AiSummary.ps1)
keeps the place and explains the rules to follow before connecting a service.

## Limits

- Names are shown as they are. Avoid a person's name in the name of a resource, app or pipeline.
- Names of alerts, and incidents announced by Microsoft, stay in their original language.
- Azure returns alerts of the last 30 days only. Close old ones by hand.
- Pipelines of one Azure DevOps project only: by default, the one where this report runs.
- "Backup failed" covers Azure Backup vaults. The automatic backups of Azure SQL or App
  Service do not appear there.
- More in [docs/decisions.md](../docs/decisions.md).
