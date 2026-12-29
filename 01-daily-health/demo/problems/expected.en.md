**9 items need attention**

Report of 2027-01-12 05:10 (America/Toronto).
Compared with 2027-01-11 05:10: 4 new, 5 still open, 1 solved.

## Critical (3)

### Shop answers with an error (HTTP 503)

- State: new
- Since: first seen 2027-01-12 05:10
- Impact: Users probably see an error page. Two tries failed.
- Suggested action: Look at the logs of the app and at its last deployment.
- [Open](https://shop.example.com/)

### Backup failed: vm-demo-files, in rsv-demo

- State: still open
- Since: 2027-01-10 22:00
- Impact: Recent data could be lost if you had to restore now.
- Suggested action: Open the job to read the error, correct it, then start a backup by hand.
- [Open](https://portal.azure.com/#resource/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-demo-data/providers/Microsoft.RecoveryServices/vaults/rsv-demo)

### A secret expires soon: payment-api, in kv-demo-web (on 2027-01-16, days left: 4)

- State: still open
- Since: 2026-12-17 12:00
- Impact: The apps that use it will stop working on that date.
- Suggested action: Create a new version before this date, then update the apps.
- [Open](https://portal.azure.com/#resource/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-demo-web/providers/Microsoft.KeyVault/vaults/kv-demo-web)

## Attention (6)

### vm-demo-files was stopped by a person or an automation

- State: new
- Since: 2027-01-11 17:30
- Impact: None if this was planned. Otherwise the service is stopped.
- Suggested action: Confirm that it was planned. If not, start the resource again.
- [Open](https://portal.azure.com/#resource/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-demo-data/providers/Microsoft.Compute/virtualMachines/vm-demo-files)

### Active alert: Orders database - storage above 80 percent, on orders (severity 2)

- State: still open
- Since: 2027-01-09 09:25
- Impact: A limit that you chose has been passed and is not back to normal.
- Suggested action: Open the alert, correct the cause, then close it if it does not close by itself.
- [Open](https://portal.azure.com/#view/Microsoft_Azure_Monitoring/AzureMonitoringBrowseBlade/~/alertsV2)

### A secret expires soon: booking-db, in kv-demo-web (on 2027-01-30, days left: 18)

- State: still open
- Since: 2026-12-31 12:00
- Impact: The apps that use it will stop working on that date.
- Suggested action: Create a new version before this date, then update the apps.
- [Open](https://portal.azure.com/#resource/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-demo-web/providers/Microsoft.KeyVault/vaults/kv-demo-web)

### A secret of the Entra app demo-shop expires soon (on 2027-02-05, days left: 24)

- State: still open
- Since: 2027-01-06 12:00
- Impact: The app will no longer be able to sign in with it after that date.
- Suggested action: Create a new credential before this date, or move to sign-in without a password.
- [Open](https://entra.microsoft.com/#view/Microsoft_AAD_RegisteredApps/ApplicationMenuBlade/~/Credentials/appId/11111111-1111-1111-1111-111111111111)

### Pipeline failed: Shop - deploy (main branch)

- State: new
- Since: 2027-01-11 16:40
- Impact: The latest change may not be tested or deployed.
- Suggested action: Open the run, read the first error, correct it, then run it again.
- [Open](https://dev.azure.com/demo/demo/_build/results?buildId=815)

### Microsoft 365 problem: Exchange Online. Some users receive their email late

- State: new
- Since: 2027-01-12 02:30
- Impact: Some users may see errors or delays.
- Suggested action: Read the details to know whether your users are affected.
- [Open](https://admin.microsoft.com/#/servicehealth)

## Information (4)

### Booking API was slow to start, then answered in 0.6 s

- Since: first seen 2027-01-12 05:10
- Impact: The first visitor of the day waits a little.
- Suggested action: Nothing to do. The "Always On" option avoids it, but can cost more.
- [Open](https://booking.example.com/health)

### Azure maintenance: Network maintenance in Canada Central

- Planned for: 2027-01-16 00:00
- Impact: A short interruption is possible during the maintenance.
- Suggested action: Check the date and warn the users if needed.
- [Open](https://portal.azure.com/#view/Microsoft_Azure_Health/AzureHealthBrowseBlade/~/serviceIssues)

### Backup failed, then succeeded: orders, in rsv-demo

- Since: 2027-01-11 23:00
- Impact: None now: a more recent backup exists.
- Suggested action: Nothing to do, unless it happens often.
- [Open](https://portal.azure.com/#resource/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-demo-data/providers/Microsoft.RecoveryServices/vaults/rsv-demo)

### Secrets and certificates without an expiry date in kv-demo-web: 1

- Since: first seen 2027-01-12 05:10
- Impact: This check cannot warn you about them.
- Suggested action: Add an expiry date to those that must be renewed.
- [Open](https://portal.azure.com/#resource/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-demo-web/providers/Microsoft.KeyVault/vaults/kv-demo-web)

## Solved since the previous report (1)

- A certificate expires soon: shop-example-com, in kv-demo-web (on 2027-01-29, days left: 18)

## Checks

| Check | Result |
|---|---|
| Resource health | To look at: 1 |
| App addresses | To look at: 1 |
| Azure Monitor alerts | To look at: 1 |
| Azure service health | Fine |
| Backups | To look at: 1 |
| Key Vault expiry dates | To look at: 2 |
| Entra app credentials | To look at: 1 |
| Azure DevOps pipelines | To look at: 1 |
| Microsoft 365 health | To look at: 1 |
