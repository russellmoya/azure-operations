**Problems: 1. Recommendations: 1. Questions: 0**

Sample data: every name and every amount is invented.

Report of 2027-01-18 04:20 (America/Toronto).
Compared with 2027-01-11 04:20: 1 new, 1 still open, 0 no longer found.

## Problems (1)

### Check not completed: Azure costs

- Level: critical, first seen 2027-01-18
- Impact: The state of this area is unknown. A cost or a waste may exist without being shown here.
- Suggested action: Access was refused (HTTP 403, management.azure.com). Check the permissions in the README.
- [Open](https://azure.status.microsoft/)

## Recommendations (1)

Order: the saving, divided by the risk and by the effort (low 1, medium 2, high 3). In the total, each resource and each licence counts once.

| # | Recommendation | Saving per month | Risk | Effort |
|---:|---|---|---|---|
| 1 | App Service plan without an app: asp-demo-old (S1) | not known: the costs could not be read | low | low |

### 1. App Service plan without an app: asp-demo-old (S1)

- Saving per month: not known: the costs could not be read
- Risk: low. Nothing runs on it.
- Effort: low
- Proof: Azure counts no app in it, and the list of its apps is empty. Cost per day: not known.
- State: proposed, first seen 2027-01-04
- By hand: delete the plan.
  1. Open the plan, then **Apps**: the list must still be empty.
  2. Check that no deployment code creates this plan again.
  3. **Delete**, then confirm with the name of the plan.
- [Open](https://portal.azure.com/#resource/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-demo-old/providers/Microsoft.Web/serverfarms/asp-demo-old)

## Follow-up

| Recommendation | State | Expected | Measured per month |
|---|---|---:|---|
| disk:rg-demo-files/disk-demo-archive | done on 2026-12-14 | 42.00 CAD | not known |

To record a decision, copy its line into `follow-up.psd1`, then open a pull request:

```powershell
@{ Id = 'plan-empty:rg-demo-old/asp-demo-old'; State = 'Accepted'; Date = '2027-01-18'; Quantity = 1 }
```

## Good to know

- Duplicate licences are searched in a list of known products only (list of 2026-12-29).
- No price in the settings for: VISIOCLIENT. Write 0 for a free licence.
- This report sees sign-ins, not the use of each product. A person who signs in every day may never open Visio.

## Not verified this time (1)

- Unusual increase: booking, Log Analytics (66.50 CAD in 7 days, usual: 7.70 CAD)

## Checks

| Check | Result |
|---|---|
| Azure costs | Could not run completely |
| App Service plans | To look at: 1 |
| Unattached disks and IP addresses | Fine |
| Project tags | Fine |
| Microsoft 365 licences | Fine |
| Accounts without a recent sign-in | Fine |
