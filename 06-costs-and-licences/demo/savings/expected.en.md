**Problems: 2. Recommendations: 8. Questions: 1. Possible saving: at least 562.40 CAD per month**

Sample data: every name and every amount is invented.

Report of 2027-01-18 04:20 (America/Toronto).
Compared with 2027-01-11 04:20: 7 new, 3 still open, 1 no longer found.

## Azure costs

2027-01, first 15 days: **654.15 CAD**. Forecast for the month: **1,403.11 CAD**. Budget: 1,500.00 CAD.
2026-12: 1,284.71 CAD.

| Project | This month | Forecast | Budget | Per day, before | Per day, now |
|---|---:|---:|---:|---:|---:|
| shop | 390.00 | 806.00 | 850.00 | 26.00 | 26.00 |
| booking | 87.00 | 231.00 | 120.00 | 3.00 | 5.80 |
| files | 92.25 | 190.65 | 210.00 | 7.46 | 6.15 |
| (no project) | 84.90 | 175.46 | none | 5.66 | 5.66 |

| Service | This month | Forecast | Per day, before | Per day, now |
|---|---:|---:|---:|---:|
| Azure App Service | 351.00 | 725.40 | 23.40 | 23.40 |
| SQL Database | 111.00 | 229.40 | 7.40 | 7.40 |
| Log Analytics | 58.50 | 172.10 | 1.10 | 3.90 |
| Virtual Machines | 76.50 | 158.10 | 5.10 | 5.10 |
| Storage | 52.50 | 108.50 | 4.81 | 3.50 |
| Virtual Network | 4.65 | 9.61 | 0.31 | 0.31 |

Per day: 2027-01-01 to 2027-01-15, compared with 2026-12-01 to 2026-12-15. Amounts in CAD, estimated by Azure before taxes and credits.

## Problems (2)

### Forecast above the budget: booking, 2027-01 (231.00 CAD for a budget of 120.00 CAD)

- Level: attention, first seen 2027-01-18
- Impact: At the pace of the last 7 days, the budget is not enough for the month.
- Suggested action: Look for what increased, then act now or change the budget.
- [Open](https://portal.azure.com/#view/Microsoft_Azure_CostManagement/Menu/~/costanalysis)

### Unusual increase: booking, Log Analytics (49.70 CAD in 7 days, usual: 7.70 CAD)

- Level: attention, first seen 2027-01-18
- Impact: Mostly caused by log-demo-booking. If it continues, about 180.00 CAD more per month.
- Suggested action: Open the cost analysis, then this resource. If this is the new normal, copy its line at the end of the report into follow-up.psd1.
- [Open](https://portal.azure.com/#view/Microsoft_Azure_CostManagement/Menu/~/costanalysis)

## Recommendations (8)

Order: the saving, divided by the risk and by the effort (low 1, medium 2, high 3). In the total, each resource and each licence counts once.

| # | Recommendation | Saving per month | Risk | Effort |
|---:|---|---|---|---|
| 1 | Licences not assigned: 2 of Microsoft 365 E3 | 100.20 CAD | low | low |
| 2 | App Service plan without an app: asp-demo-old (S1) | 87.00 CAD | low | low |
| 3 | App Service plan larger than its load: asp-demo-shop (P1v3, instances: 3) | 186.00 CAD | medium | medium |
| 4 | Disk without a machine: disk-demo-old (512 GB, Premium_LRS) | 78.00 CAD | high | low |
| 5 | Licences on blocked accounts: 2 of Microsoft 365 E3 | 100.20 CAD | high | medium |
| 6 | Licences already included in another one: 2 of Exchange Online Plan 1 | 11.00 CAD | medium | medium |
| 7 | Licences not assigned: 2 of VISIOCLIENT | not known: no price in the settings for VISIOCLIENT | low | low |
| 8 | Resources without a project: 3, in rg-demo-old | none directly | low | low |

### 1. Licences not assigned: 2 of Microsoft 365 E3

- Saving per month: 100.20 CAD
- Risk: low. Nobody uses them.
- Effort: low
- Proof: Bought: 13. Assigned: 9. Kept in reserve: 2. Price of one: 50.10 CAD (2026-11-02).
- State: proposed, first seen 2027-01-18
- By hand: buy fewer licences.
  1. Microsoft 365 admin centre: **Billing > Your products**, then the product.
  2. **Remove licenses**, give the new number, then **Save**.
  3. With a yearly commitment, the number can only go down at the renewal (2027-03-14) or in the 7 days after it.
- [Open](https://admin.microsoft.com/#/subscriptions)

### 2. App Service plan without an app: asp-demo-old (S1)

- Saving per month: 87.00 CAD
- Risk: low. Nothing runs on it.
- Effort: low
- Proof: Azure counts no app in it, and the list of its apps is empty. Cost per day: 2.90 CAD.
- State: accepted on 2027-01-11, first seen 2027-01-04
- By hand: delete the plan.
  1. Open the plan, then **Apps**: the list must still be empty.
  2. Check that no deployment code creates this plan again.
  3. **Delete**, then confirm with the name of the plan.
- [Open](https://portal.azure.com/#resource/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-demo-old/providers/Microsoft.Web/serverfarms/asp-demo-old)

### 3. App Service plan larger than its load: asp-demo-shop (P1v3, instances: 3)

- Saving per month: 186.00 CAD
- Risk: medium. The app can be slower at a busy moment that these 30 days did not show. You can go back in a few minutes.
- Effort: medium
- Proof: Busiest hour of 30 days, on one instance: 31 % of processor and 36 % of memory. Busiest minute: 58 % and 41 %.
- State: proposed, first seen 2027-01-18
- By hand: test a smaller plan (instances: 2).
  1. Open the plan, then **Scale-out**. If a rule sets the number of instances, change its minimum instead.
  2. At a quiet time, make the change (instances: 2) in **Scale up** or **Scale-out**, then save.
  3. Watch the response time for one week. If it gets worse, go back.
- [Open](https://portal.azure.com/#resource/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-demo-shop/providers/Microsoft.Web/serverfarms/asp-demo-shop)

### 4. Disk without a machine: disk-demo-old (512 GB, Premium_LRS)

- Saving per month: 78.00 CAD
- Risk: high. It may hold the only copy of some data, and a deleted disk is lost for good.
- Effort: low
- Proof: Azure shows it as "Unattached" since 2026-10-02. Cost per day: 2.60 CAD.
- State: proposed, first seen 2026-12-21
- By hand: check what it holds, then delete it.
  1. Ask the owner what this disk holds. Its name, tags and creation date can help.
  2. If in doubt, **Create snapshot** first. It usually costs less than the disk.
  3. **Delete**. This cannot be undone.
- [Open](https://portal.azure.com/#resource/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-demo-old/providers/Microsoft.Compute/disks/disk-demo-old)

### 5. Licences on blocked accounts: 2 of Microsoft 365 E3

- Saving per month: 100.20 CAD
- Risk: high. Without a licence, the mailbox is deleted for good after 30 days. The OneDrive files follow later.
- Effort: medium
- Proof: Sign-in is blocked on these accounts. After the reserve, licences that can be given back: 2. Price of one: 50.10 CAD (2026-11-02).
- State: proposed, first seen 2027-01-11
- By hand: save what is needed, remove the licences, then buy fewer.
  1. Find the accounts: **Users > Active users > Filter set > New filter**, with **Sign-in status** and **Assigned product license**.
  2. A shared mailbox must stay blocked. It needs a licence only above 50 GB, with an archive or with a legal hold. In that case, add the account to the exceptions.
  3. Someone left: convert the mailbox to a shared mailbox and save the OneDrive files **before** removing the licence.
  4. Remove the licence in **Licenses and Apps**. If it comes from a group, take the account out of the group.
  5. Reduce the number: **Billing > Your products > Remove licenses** (renewal: 2027-03-14).
- [Open](https://admin.microsoft.com/#/users)

### 6. Licences already included in another one: 2 of Exchange Online Plan 1

- Saving per month: 11.00 CAD
- Risk: medium. The larger licence should cover everything, but test with one account first.
- Effort: medium
- Proof: These accounts also have a product that includes it (list of 2026-12-29). After the reserve, licences that can be given back: 2. Price of one: 5.50 CAD (2026-11-02).
- State: proposed, first seen 2027-01-18
- By hand: remove the smaller licence, then buy fewer.
  1. Find the accounts: **Users > Active users > Filter set > New filter**, with this product in **Assigned product license**.
  2. Check that the larger licence is there, with all its apps turned on. Then remove the smaller one in **Licenses and Apps**.
  3. Test with one account for one day before the others.
  4. Reduce the number: **Billing > Your products > Remove licenses** (renewal: 2027-06-30).
- [Open](https://admin.microsoft.com/#/users)

### 7. Licences not assigned: 2 of VISIOCLIENT

- Saving per month: not known: no price in the settings for VISIOCLIENT
- Risk: low. Nobody uses them.
- Effort: low
- Proof: Bought: 3. Assigned: 1. Kept in reserve: 0. Price of one: not known.
- State: proposed, first seen 2027-01-18
- By hand: buy fewer licences.
  1. Microsoft 365 admin centre: **Billing > Your products**, then the product.
  2. **Remove licenses**, give the new number, then **Save**.
  3. With a yearly commitment, the number can only go down at the renewal (2027-05-02) or in the 7 days after it.
- [Open](https://admin.microsoft.com/#/subscriptions)

### 8. Resources without a project: 3, in rg-demo-old

- Saving per month: none directly
- Risk: low. A tag changes nothing in the resource.
- Effort: low
- Proof: Neither these resources nor their group have the tag "project": asp-demo-old, disk-demo-old, pip-demo-old.
- State: proposed, first seen 2027-01-18
- By hand: put the tag "project" on the resource group.
  1. Open the resource group. In the overview, next to **Tags**, choose **Add tags**.
  2. Name: project. Value: the project. Then **Save**.
- [Open](https://portal.azure.com/#resource/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-demo-old)

## Questions to ask (1)

No recent activity is not proof that something is unused. Ask first.

### 1. Is this licence still needed? Microsoft 365 E3, accounts without a recent sign-in: 2

- Possible saving per month, not in the total: 100.20 CAD
- Risk: medium. The person can be on leave, or use an account without signing in.
- Effort: medium
- Proof: No successful sign-in for 60 to 89 days: 1. For 90 days or more, or never: 1.
- State: proposed, first seen 2027-01-18
- By hand: ask the manager of each person before any change.
  1. Find the accounts: Entra admin centre, **Users > Add filter > Last interactive sign-in time**, before 2026-11-19.
  2. Ask the manager. On leave or shared: add the account to the exceptions group.
  3. Not needed: save the mailbox and the files first, as for a blocked account. Then remove the licence.
- [Open](https://entra.microsoft.com/#view/Microsoft_AAD_UsersAndTenants/UserManagementMenuBlade)

## Follow-up

| Recommendation | State | Expected | Measured per month |
|---|---|---:|---|
| licence-unassigned:exchangestandard | saving confirmed on 2026-11-23 | 11.00 CAD | 11.00 CAD |
| disk:rg-demo-files/disk-demo-archive | done on 2026-12-14 | 42.00 CAD | 42.00 CAD |
| plan-empty:rg-demo-old/asp-demo-old | accepted on 2027-01-11 | 87.00 CAD | - |
| address:rg-demo-old/pip-demo-old | no action until 2027-07-10 | - | - |

Savings confirmed so far: **11.00 CAD** per month.

To record a decision, copy its line into `follow-up.psd1`, then open a pull request:

```powershell
@{ Id = 'disk:rg-demo-files/disk-demo-archive'; State = 'Confirmed'; Date = '2027-01-18'; Real = 42.00 }
@{ Id = 'cost-increase:booking/log analytics'; State = 'NoAction'; Date = '2027-01-18'; Quantity = 49.70; ReviewAfter = '2027-07-17' }
@{ Id = 'plan-size:rg-demo-shop/asp-demo-shop'; State = 'Accepted'; Date = '2027-01-18'; Quantity = 1; Before = 558.00; Saving = 186.00 }
@{ Id = 'disk:rg-demo-old/disk-demo-old'; State = 'Accepted'; Date = '2027-01-18'; Quantity = 1; Before = 78.00; Saving = 78.00 }
@{ Id = 'tags:rg-demo-old'; State = 'Accepted'; Date = '2027-01-18'; Quantity = 3; Saving = 0 }
@{ Id = 'licence-duplicate:exchangestandard'; State = 'Accepted'; Date = '2027-01-18'; Quantity = 2; Before = 4; Saving = 11.00; Fewer = 2 }
@{ Id = 'licence-unassigned:spe_e3'; State = 'Accepted'; Date = '2027-01-18'; Quantity = 2; Before = 13; Saving = 100.20; Fewer = 2 }
@{ Id = 'licence-blocked:spe_e3'; State = 'Accepted'; Date = '2027-01-18'; Quantity = 2; Before = 13; Saving = 100.20; Fewer = 2 }
@{ Id = 'licence-unassigned:visioclient'; State = 'Accepted'; Date = '2027-01-18'; Quantity = 2; Before = 3; Fewer = 2 }
```

## Good to know

- Duplicate licences are searched in a list of known products only (list of 2026-12-29).
- Accounts left out because they are in the exceptions group: 2.
- No price in the settings for: VISIOCLIENT. Write 0 for a free licence.
- This report sees sign-ins, not the use of each product. A person who signs in every day may never open Visio.

## No longer found (1)

- Resources without a project: 3, in rg-demo-files

## Checks

| Check | Result |
|---|---|
| Azure costs | To look at: 2 |
| App Service plans | To look at: 2 |
| Unattached disks and IP addresses | To look at: 1 |
| Project tags | To look at: 1 |
| Microsoft 365 licences | To look at: 4 |
| Accounts without a recent sign-in | To look at: 1 |
